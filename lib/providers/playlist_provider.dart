import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/formatters.dart';
import '../core/utils/m3u_codec.dart';
import '../models/playlist.dart';
import '../models/track.dart';
import '../services/database_service.dart';

class PlaylistProvider extends ChangeNotifier {
  final DatabaseService _db;
  static const _uuid = Uuid();

  PlaylistProvider(this._db);

  List<PlaylistModel> _customPlaylists = [];
  List<PlaylistModel> get customPlaylists => _customPlaylists;

  Future<void> load() async {
    _customPlaylists = await _db.loadPlaylists();
    notifyListeners();
  }

  PlaylistModel? findById(String id) {
    for (final p in _customPlaylists) {
      if (p.id == id) return p;
    }
    return null;
  }

  List<Track> resolveTracks(String playlistId, List<Track> library) {
    switch (playlistId) {
      case AppConstants.smartFavoritesId:
        return library.where((t) => t.isFavorite).toList();
      case AppConstants.smartMostPlayedId:
        final list = library.where((t) => t.playCount > 0).toList()
          ..sort((a, b) => b.playCount.compareTo(a.playCount));
        return list;
      case AppConstants.smartRecentlyPlayedId:
        final list = library.where((t) => t.lastPlayedAt > 0).toList()
          ..sort((a, b) => b.lastPlayedAt.compareTo(a.lastPlayedAt));
        return list;
      case AppConstants.smartRecentlyAddedId:
        final list = List<Track>.from(library)
          ..sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
        return list;
      default:
        final pl = findById(playlistId);
        if (pl == null) return const [];
        final byId = {for (final t in library) t.id: t};
        return pl.trackIds.map((id) => byId[id]).whereType<Track>().toList();
    }
  }

  List<PlaylistModel> smartPlaylists(List<Track> library) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return [
      PlaylistModel(
        id: AppConstants.smartFavoritesId,
        name: 'Favorites',
        description: 'Tracks you hearted',
        trackIds: library.where((t) => t.isFavorite).map((t) => t.id).toList(),
        createdAt: now,
        updatedAt: now,
        isSmart: true,
      ),
      PlaylistModel(
        id: AppConstants.smartRecentlyPlayedId,
        name: 'Recently Played',
        description: 'Your latest listening history',
        trackIds: (library.where((t) => t.lastPlayedAt > 0).toList()
              ..sort((a, b) => b.lastPlayedAt.compareTo(a.lastPlayedAt)))
            .map((t) => t.id)
            .toList(),
        createdAt: now,
        updatedAt: now,
        isSmart: true,
      ),
      PlaylistModel(
        id: AppConstants.smartMostPlayedId,
        name: 'Most Played',
        description: 'Top tracks by play count',
        trackIds: (library.where((t) => t.playCount > 0).toList()
              ..sort((a, b) => b.playCount.compareTo(a.playCount)))
            .map((t) => t.id)
            .toList(),
        createdAt: now,
        updatedAt: now,
        isSmart: true,
      ),
      PlaylistModel(
        id: AppConstants.smartRecentlyAddedId,
        name: 'Recently Added',
        description: 'Newest audio files on device',
        trackIds: (List<Track>.from(library)
              ..sort((a, b) => b.dateAdded.compareTo(a.dateAdded)))
            .take(100)
            .map((t) => t.id)
            .toList(),
        createdAt: now,
        updatedAt: now,
        isSmart: true,
      ),
    ];
  }

  List<PlaylistModel> allPlaylistsForAuto(List<Track> library) {
    return [...smartPlaylists(library), ..._customPlaylists];
  }

  Future<PlaylistModel> createPlaylist({
    required String name,
    String description = '',
    List<int> initialTrackIds = const [],
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final pl = PlaylistModel(
      id: _uuid.v4(),
      name: name.trim(),
      description: description.trim(),
      trackIds: List<int>.from(initialTrackIds),
      createdAt: now,
      updatedAt: now,
    );
    await _db.savePlaylist(pl);
    _customPlaylists.insert(0, pl);
    notifyListeners();
    return pl;
  }

  Future<void> renameOrEditPlaylist(String id, {required String name, String? description}) async {
    final idx = _customPlaylists.indexWhere((p) => p.id == id);
    if (idx < 0) return;
    final updated = _customPlaylists[idx].copyWith(
      name: name.trim(),
      description: description?.trim(),
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await _db.savePlaylist(updated);
    _customPlaylists[idx] = updated;
    notifyListeners();
  }

  Future<PlaylistModel?> duplicatePlaylist(String id) async {
    final src = findById(id);
    if (src == null) return null;
    return createPlaylist(
      name: '${src.name} (Copy)',
      description: src.description,
      initialTrackIds: src.trackIds,
    );
  }

  Future<void> deletePlaylist(String id) async {
    await _db.deletePlaylist(id);
    _customPlaylists.removeWhere((p) => p.id == id);
    notifyListeners();
  }

  Future<int> addTracksToPlaylist(String playlistId, List<int> trackIds) async {
    final idx = _customPlaylists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return 0;
    final existing = _customPlaylists[idx].trackIds;
    final next = List<int>.from(existing);
    int added = 0;
    for (final id in trackIds) {
      if (!next.contains(id)) {
        next.add(id);
        added++;
      }
    }
    if (added == 0) return 0;
    final updated = _customPlaylists[idx].copyWith(
      trackIds: next,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await _db.savePlaylist(updated);
    _customPlaylists[idx] = updated;
    notifyListeners();
    return added;
  }

  Future<void> removeTrackAt(String playlistId, int index) async {
    final idx = _customPlaylists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return;
    final next = List<int>.from(_customPlaylists[idx].trackIds);
    if (index < 0 || index >= next.length) return;
    next.removeAt(index);
    final updated = _customPlaylists[idx].copyWith(
      trackIds: next,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await _db.savePlaylist(updated);
    _customPlaylists[idx] = updated;
    notifyListeners();
  }

  Future<void> reorderTracks(
    String playlistId,
    int oldIndex,
    int newIndex, {
    bool alreadyAdjusted = false,
  }) async {
    final idx = _customPlaylists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return;
    final next = List<int>.from(_customPlaylists[idx].trackIds);
    if (!alreadyAdjusted && oldIndex < newIndex) newIndex -= 1;
    if (oldIndex < 0 || oldIndex >= next.length || newIndex < 0 || newIndex >= next.length) return;
    final item = next.removeAt(oldIndex);
    next.insert(newIndex, item);
    final updated = _customPlaylists[idx].copyWith(
      trackIds: next,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await _db.savePlaylist(updated);
    _customPlaylists[idx] = updated;
    notifyListeners();
  }

  Future<Uri?> exportPlaylistM3u({
    required String playlistName,
    required List<Track> tracks,
  }) async {
    final content = M3uCodec.encode(playlistName: playlistName, tracks: tracks);
    final bytes = Uint8List.fromList(utf8.encode(content));
    final fileName = '${Formatters.safeFileName(playlistName)}.m3u8';
    return FilePicker.saveFile(
      fileName: fileName,
      bytes: bytes,
      mimeType: 'audio/x-mpegurl',
      dialogTitle: 'Export Playlist (.m3u8)',
    );
  }

  Future<({PlaylistModel? playlist, int matchedCount, int totalEntries})> importPlaylistM3u(
    List<Track> library,
  ) async {
    final file = await FilePicker.pickFile(
      dialogTitle: 'Import M3U / M3U8 Playlist',
      type: FileType.custom,
      allowedExtensions: const ['m3u', 'm3u8'],
    );
    if (file == null) {
      return (playlist: null, matchedCount: 0, totalEntries: 0);
    }
    final bytes = await file.readAsBytes();
    final content = utf8.decode(bytes, allowMalformed: true);
    final parsed = M3uCodec.parse(content);
    final matched = M3uCodec.matchTracks(parsed.entries, library);
    final fallbackName = file.name.replaceAll(RegExp(r'\.(m3u8?|txt)$', caseSensitive: false), '');
    final plName = (parsed.name != null && parsed.name!.trim().isNotEmpty)
        ? parsed.name!.trim()
        : (fallbackName.isNotEmpty ? fallbackName : 'Imported Playlist');
    final pl = await createPlaylist(
      name: plName,
      description: 'Imported from ${file.name}',
      initialTrackIds: matched.map((t) => t.id).toList(),
    );
    return (
      playlist: pl,
      matchedCount: matched.length,
      totalEntries: parsed.entries.length,
    );
  }
}
