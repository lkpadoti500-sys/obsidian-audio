import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/app_settings.dart';
import '../models/library_collections.dart';
import '../models/track.dart';
import '../services/database_service.dart';
import '../services/native_media_service.dart';

enum AudioPermissionStatus { unknown, granted, denied, permanentlyDenied }

class LibraryProvider extends ChangeNotifier {
  final DatabaseService _db;
  final NativeMediaService _media;

  LibraryProvider(this._db, this._media);

  List<Track> _tracks = [];
  List<AlbumItem> _albums = [];
  List<ArtistItem> _artists = [];
  List<GenreItem> _genres = [];
  List<FolderInfo> _folders = [];
  List<String> _searchHistory = [];

  AudioPermissionStatus _permissionStatus = AudioPermissionStatus.unknown;
  bool _notificationGranted = false;
  bool _batteryOptIgnored = false;
  bool _isScanning = false;
  bool _initialLoadComplete = false;
  String _scanStatusMessage = '';
  int _artworkCacheBytes = 0;
  int _androidSdk = 30;
  String? _lastError;
  final Set<int> _pendingArtExtractions = {};

  List<Track> get tracks => _tracks;
  List<AlbumItem> get albums => _albums;
  List<ArtistItem> get artists => _artists;
  List<GenreItem> get genres => _genres;
  List<FolderInfo> get folders => _folders;
  List<String> get searchHistory => _searchHistory;

  AudioPermissionStatus get permissionStatus => _permissionStatus;
  bool get hasPermission => _permissionStatus == AudioPermissionStatus.granted;
  bool get notificationGranted => _notificationGranted;
  bool get batteryOptIgnored => _batteryOptIgnored;
  bool get isScanning => _isScanning;
  bool get initialLoadComplete => _initialLoadComplete;
  String get scanStatusMessage => _scanStatusMessage;
  int get artworkCacheBytes => _artworkCacheBytes;
  int get androidSdk => _androidSdk;
  String? get lastError => _lastError;

  Duration get totalLibraryDuration =>
      Duration(milliseconds: _tracks.fold<int>(0, (sum, t) => sum + t.durationMs));

  int get totalLibraryBytes =>
      _tracks.fold<int>(0, (sum, t) => sum + t.sizeBytes);

  List<Track> get favoriteTracks =>
      _tracks.where((t) => t.isFavorite).toList();

  List<Track> get recentlyPlayedTracks {
    final list = _tracks.where((t) => t.lastPlayedAt > 0).toList()
      ..sort((a, b) => b.lastPlayedAt.compareTo(a.lastPlayedAt));
    return list;
  }

  List<Track> get mostPlayedTracks {
    final list = _tracks.where((t) => t.playCount > 0).toList()
      ..sort((a, b) => b.playCount.compareTo(a.playCount));
    return list;
  }

  List<Track> get recentlyAddedTracks {
    final list = List<Track>.from(_tracks)
      ..sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
    return list;
  }

  Track? findById(int id) {
    for (final t in _tracks) {
      if (t.id == id) return t;
    }
    return null;
  }

  Future<void> initialize(AppSettings settings) async {
    _androidSdk = await _media.getAndroidSdkVersion();
    _searchHistory = await _db.loadSearchHistory();
    _artworkCacheBytes = await _media.getArtworkCacheSize();
    _batteryOptIgnored = await _media.isIgnoringBatteryOptimizations();

    await checkPermissions(requestIfNeeded: false);

    // Load cached library from SQLite immediately for instant startup
    final cached = await _db.loadTracksWithStats();
    if (cached.isNotEmpty) {
      _tracks = cached;
      _sortTracksInternal(settings.trackSortField, settings.trackSortAscending);
      _rebuildCollections();
    }

    _initialLoadComplete = true;
    notifyListeners();

    if (hasPermission) {
      unawaited(scanLibrary(settings));
    }
  }

  Future<void> checkPermissions({bool requestIfNeeded = false}) async {
    try {
      final Permission audioPerm =
          _androidSdk >= 33 ? Permission.audio : Permission.storage;

      var status = await audioPerm.status;
      if (!status.isGranted && requestIfNeeded) {
        status = await audioPerm.request();
      }

      if (status.isGranted || status.isLimited) {
        _permissionStatus = AudioPermissionStatus.granted;
      } else if (status.isPermanentlyDenied) {
        _permissionStatus = AudioPermissionStatus.permanentlyDenied;
      } else {
        _permissionStatus = AudioPermissionStatus.denied;
      }

      if (_androidSdk >= 33) {
        var notifStatus = await Permission.notification.status;
        if (!notifStatus.isGranted && requestIfNeeded) {
          notifStatus = await Permission.notification.request();
        }
        _notificationGranted = notifStatus.isGranted;
      } else {
        _notificationGranted = true;
      }
      _batteryOptIgnored = await _media.isIgnoringBatteryOptimizations();
    } catch (_) {
      _permissionStatus = AudioPermissionStatus.denied;
    }
    notifyListeners();
  }

  Future<bool> requestNotificationPermission() async {
    if (_androidSdk < 33) {
      _notificationGranted = true;
      notifyListeners();
      return true;
    }
    final status = await Permission.notification.request();
    _notificationGranted = status.isGranted;
    notifyListeners();
    return _notificationGranted;
  }

  Future<void> requestBatteryOptimizationExemption() async {
    await _media.requestIgnoreBatteryOptimizations();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    _batteryOptIgnored = await _media.isIgnoringBatteryOptimizations();
    notifyListeners();
  }

  Future<void> scanLibrary(AppSettings settings) async {
    if (_isScanning) return;
    _isScanning = true;
    _lastError = null;
    _scanStatusMessage = 'Scanning local audio storage…';
    notifyListeners();

    try {
      final scanned = await _media.scanAudioFiles(
        minDurationMs: settings.minTrackDurationSec * 1000,
        minSizeBytes: settings.minTrackSizeKb * 1024,
        excludedFolders: settings.excludedFolders,
        extractArtwork: true,
      );

      final stats = await _db.loadAllTrackStats();
      final merged = scanned.map((t) {
        final st = stats[t.id];
        if (st == null) return t;
        return t.copyWith(
          isFavorite: (st['isFavorite'] ?? 0) == 1,
          playCount: st['playCount'] ?? 0,
          lastPlayedAt: st['lastPlayedAt'] ?? 0,
        );
      }).toList();

      await _db.upsertScannedTracks(merged);
      _tracks = merged;
      _sortTracksInternal(settings.trackSortField, settings.trackSortAscending);
      _rebuildCollections();
      _scanStatusMessage = 'Found ${_tracks.length} tracks';
      _artworkCacheBytes = await _media.getArtworkCacheSize();
      notifyListeners();

      // Warm album artwork cache in the background without blocking UI
      unawaited(_warmArtworkCache());
    } catch (e) {
      _lastError = e.toString();
      _scanStatusMessage = 'Scan failed';
    } finally {
      _isScanning = false;
      notifyListeners();
    }
  }

  Future<void> _warmArtworkCache() async {
    final seenAlbums = <int>{};
    for (final track in _tracks) {
      if (track.artworkPath != null && track.artworkPath!.isNotEmpty) continue;
      if (track.albumId > 0 && !seenAlbums.add(track.albumId)) continue;
      await ensureArtworkForTrack(track);
      await Future<void>.delayed(const Duration(milliseconds: 12));
    }
    _artworkCacheBytes = await _media.getArtworkCacheSize();
    notifyListeners();
  }

  Future<String?> ensureArtworkForTrack(Track track) async {
    if (track.artworkPath != null && track.artworkPath!.isNotEmpty) {
      return track.artworkPath;
    }
    if (!_pendingArtExtractions.add(track.id)) return null;
    try {
      final path = await _media.extractArtwork(
        trackId: track.id,
        albumId: track.albumId,
        filePath: track.filePath,
        size: 512,
      );
      if (path != null && path.isNotEmpty) {
        if (track.albumId > 0) {
          await _db.updateAlbumArtworkPath(track.albumId, path);
          for (int i = 0; i < _tracks.length; i++) {
            if (_tracks[i].albumId == track.albumId) {
              _tracks[i] = _tracks[i].copyWith(artworkPath: path);
            }
          }
        } else {
          await _db.updateTrackArtworkPath(track.id, path);
          final idx = _tracks.indexWhere((t) => t.id == track.id);
          if (idx >= 0) {
            _tracks[idx] = _tracks[idx].copyWith(artworkPath: path);
          }
        }
        _rebuildCollections();
        notifyListeners();
        return path;
      }
      return null;
    } finally {
      _pendingArtExtractions.remove(track.id);
    }
  }

  void applySort(TrackSortField field, bool ascending) {
    _sortTracksInternal(field, ascending);
    notifyListeners();
  }

  void _sortTracksInternal(TrackSortField field, bool ascending) {
    _tracks.sort((a, b) {
      int cmp;
      switch (field) {
        case TrackSortField.title:
          cmp = a.title.toLowerCase().compareTo(b.title.toLowerCase());
          break;
        case TrackSortField.artist:
          cmp = a.artist.toLowerCase().compareTo(b.artist.toLowerCase());
          break;
        case TrackSortField.album:
          cmp = a.album.toLowerCase().compareTo(b.album.toLowerCase());
          break;
        case TrackSortField.duration:
          cmp = a.durationMs.compareTo(b.durationMs);
          break;
        case TrackSortField.dateAdded:
          cmp = a.dateAdded.compareTo(b.dateAdded);
          break;
        case TrackSortField.year:
          cmp = a.year.compareTo(b.year);
          break;
        case TrackSortField.playCount:
          cmp = a.playCount.compareTo(b.playCount);
          break;
        case TrackSortField.fileSize:
          cmp = a.sizeBytes.compareTo(b.sizeBytes);
          break;
      }
      return ascending ? cmp : -cmp;
    });
  }

  void _rebuildCollections() {
    // Albums
    final albumMap = <String, List<Track>>{};
    for (final t in _tracks) {
      final key = '${t.albumId}::${t.album.toLowerCase()}';
      albumMap.putIfAbsent(key, () => []).add(t);
    }
    _albums = albumMap.values.map((list) {
      final sorted = List<Track>.from(list)
        ..sort((a, b) {
          final d = a.discNumber.compareTo(b.discNumber);
          if (d != 0) return d;
          return a.trackNumber.compareTo(b.trackNumber);
        });
      String? art;
      for (final t in sorted) {
        if (t.artworkPath != null && t.artworkPath!.isNotEmpty) {
          art = t.artworkPath;
          break;
        }
      }
      final first = sorted.first;
      return AlbumItem(
        albumId: first.albumId,
        name: first.album,
        artist: first.albumArtist.isNotEmpty ? first.albumArtist : first.artist,
        year: first.year,
        artworkPath: art,
        tracks: sorted,
      );
    }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    // Artists
    final artistMap = <String, List<Track>>{};
    for (final t in _tracks) {
      artistMap.putIfAbsent(t.artist, () => []).add(t);
    }
    _artists = artistMap.entries.map((entry) {
      final albumNames = entry.value.map((e) => e.album.toLowerCase()).toSet();
      String? art;
      for (final t in entry.value) {
        if (t.artworkPath != null && t.artworkPath!.isNotEmpty) {
          art = t.artworkPath;
          break;
        }
      }
      return ArtistItem(
        name: entry.key,
        albumCount: albumNames.length,
        artworkPath: art,
        tracks: entry.value,
      );
    }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    // Genres
    final genreMap = <String, List<Track>>{};
    for (final t in _tracks) {
      genreMap.putIfAbsent(t.genre, () => []).add(t);
    }
    _genres = genreMap.entries
        .map((e) => GenreItem(name: e.key, tracks: e.value))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    // Folders
    final folderMap = <String, List<Track>>{};
    for (final t in _tracks) {
      if (t.folderPath.isNotEmpty) {
        folderMap.putIfAbsent(t.folderPath, () => []).add(t);
      }
    }
    _folders = folderMap.entries
        .map((e) => FolderInfo(path: e.key, tracks: e.value))
        .toList()
      ..sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));
  }

  /// Builds a real hierarchical directory tree derived from scanned local folders.
  FolderTreeNode buildDirectoryTree() {
    final rootMap = <String, _MutableNode>{};
    for (final track in _tracks) {
      final fp = track.folderPath;
      if (fp.isEmpty) continue;
      final parts = fp.split('/').where((p) => p.isNotEmpty).toList();
      if (parts.isEmpty) continue;

      String currentPath = '';
      Map<String, _MutableNode> cursor = rootMap;
      _MutableNode? leaf;
      for (final part in parts) {
        currentPath = '$currentPath/$part';
        leaf = cursor.putIfAbsent(part, () => _MutableNode(part, currentPath));
        cursor = leaf.children;
      }
      leaf?.directTracks.add(track);
    }

    FolderTreeNode freeze(_MutableNode m) {
      final subs = m.children.values.map(freeze).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      final count = m.directTracks.length +
          subs.fold<int>(0, (sum, s) => sum + s.recursiveTrackCount);
      return FolderTreeNode(
        name: m.name,
        path: m.path,
        subfolders: subs,
        directTracks: m.directTracks,
        recursiveTrackCount: count,
      );
    }

    // Collapse single-child root prefix (e.g. /storage/emulated/0) for clean navigation
    var nodes = rootMap.values.map(freeze).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    FolderTreeNode root = FolderTreeNode(
      name: 'Device Storage',
      path: '/',
      subfolders: nodes,
      directTracks: const [],
      recursiveTrackCount: _tracks.length,
    );
    while (root.directTracks.isEmpty && root.subfolders.length == 1) {
      final only = root.subfolders.first;
      if (only.subfolders.isEmpty && only.directTracks.isNotEmpty) break;
      root = only;
    }
    return root;
  }

  Future<Track?> toggleFavorite(int trackId) async {
    final idx = _tracks.indexWhere((t) => t.id == trackId);
    if (idx < 0) return null;
    final nextVal = !_tracks[idx].isFavorite;
    await _db.setFavorite(trackId, nextVal);
    final updated = _tracks[idx].copyWith(isFavorite: nextVal);
    _tracks[idx] = updated;
    _rebuildCollections();
    notifyListeners();
    return updated;
  }

  Future<Track?> recordPlay(int trackId) async {
    final idx = _tracks.indexWhere((t) => t.id == trackId);
    if (idx < 0) return null;
    await _db.recordPlay(trackId);
    final updated = _tracks[idx].copyWith(
      playCount: _tracks[idx].playCount + 1,
      lastPlayedAt: DateTime.now().millisecondsSinceEpoch,
    );
    _tracks[idx] = updated;
    _rebuildCollections();
    notifyListeners();
    return updated;
  }

  Future<void> clearHistoryAndCounts() async {
    await _db.clearPlaybackHistoryAndCounts();
    _tracks = _tracks
        .map((t) => t.copyWith(playCount: 0, lastPlayedAt: 0))
        .toList();
    _rebuildCollections();
    notifyListeners();
  }

  Future<int> clearArtworkCache() async {
    final freed = await _media.clearArtworkCache();
    await _db.clearAllArtworkPaths();
    _tracks = _tracks.map((t) => t.copyWith(clearArtwork: true)).toList();
    _rebuildCollections();
    _artworkCacheBytes = await _media.getArtworkCacheSize();
    notifyListeners();
    unawaited(_warmArtworkCache());
    return freed;
  }

  Future<({bool deleted, bool pendingIntent, String? reason})> deleteTrack(Track track) async {
    final result = await _media.deleteTrack(trackId: track.id, filePath: track.filePath);
    if (result.deleted) {
      await _db.removeTrack(track.id);
      _tracks.removeWhere((t) => t.id == track.id);
      _rebuildCollections();
      notifyListeners();
    }
    return result;
  }

  Future<void> addSearchHistory(String query) async {
    await _db.addSearchQuery(query);
    _searchHistory = await _db.loadSearchHistory();
    notifyListeners();
  }

  Future<void> removeSearchHistory(String query) async {
    await _db.removeSearchQuery(query);
    _searchHistory = await _db.loadSearchHistory();
    notifyListeners();
  }

  Future<void> clearSearchHistory() async {
    await _db.clearSearchHistory();
    _searchHistory = [];
    notifyListeners();
  }
}

class _MutableNode {
  final String name;
  final String path;
  final Map<String, _MutableNode> children = {};
  final List<Track> directTracks = [];

  _MutableNode(this.name, this.path);
}
