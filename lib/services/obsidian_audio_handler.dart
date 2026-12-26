import 'dart:async';
import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

import '../core/constants/app_constants.dart';
import '../models/app_settings.dart';
import '../models/playlist.dart';
import '../models/track.dart';
import 'native_media_service.dart';

enum RepeatModeState { off, all, one }

/// Real background AudioHandler backed by ExoPlayer (`just_audio`),
/// `audio_session` focus management, Android media notifications,
/// lock screen controls, headset/Bluetooth buttons, and Android Auto
/// `MediaBrowserServiceCompat` offline browsing tree.
class ObsidianAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  final AudioPlayer player = AudioPlayer(
    handleInterruptions: false, // Managed manually for user-configurable audio focus
  );
  final NativeMediaService _nativeMedia = NativeMediaService();

  final List<Track> _queueTracks = [];
  List<Track> _originalOrderTracks = [];
  final Map<int, Uri> _artUriCache = {};
  int _currentIndex = 0;
  bool _shuffleEnabled = false;
  RepeatModeState _repeatMode = RepeatModeState.off;
  final double _baseVolume = 1.0;
  int _fadeGeneration = 0;
  bool _endOfTrackSleepArmed = false;

  // Callbacks to keep providers synced with Android Auto / notification controls
  List<Track> Function()? libraryProvider;
  List<PlaylistModel> Function()? playlistsProvider;
  Future<void> Function(int trackId)? onToggleFavoriteRequested;
  void Function()? onQueueOrStateChanged;
  void Function()? onEndOfTrackSleepTriggered;
  void Function(String message)? onPlaybackError;

  // Audio focus settings
  AudioFocusBehavior audioFocusBehavior = AudioFocusBehavior.pause;
  bool pauseOnHeadsetDisconnect = true;
  bool smoothFadePlayPause = true;

  bool _interruptedForFocus = false;
  AudioSession? _audioSession;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  StreamSubscription<void>? _noisySub;
  StreamSubscription<PlaybackEvent>? _playbackEventSub;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<int?>? _currentIndexSub;

  final _queueTracksController = StreamController<List<Track>>.broadcast();
  final _currentTrackController = StreamController<Track?>.broadcast();
  final _shuffleController = StreamController<bool>.broadcast();
  final _repeatController = StreamController<RepeatModeState>.broadcast();

  Stream<List<Track>> get queueTracksStream => _queueTracksController.stream;
  Stream<Track?> get currentTrackStream => _currentTrackController.stream;
  Stream<bool> get shuffleStream => _shuffleController.stream;
  Stream<RepeatModeState> get repeatStream => _repeatController.stream;
  Stream<int?> get androidAudioSessionIdStream => player.androidAudioSessionIdStream;

  List<Track> get queueTracks => List.unmodifiable(_queueTracks);
  List<Track> get originalOrderTracks => List.unmodifiable(_originalOrderTracks);
  int get currentIndex => _currentIndex;
  Track? get currentTrack =>
      (_currentIndex >= 0 && _currentIndex < _queueTracks.length)
          ? _queueTracks[_currentIndex]
          : null;
  bool get shuffleEnabled => _shuffleEnabled;
  RepeatModeState get repeatMode => _repeatMode;
  int? get audioSessionId => player.androidAudioSessionId;
  bool get endOfTrackSleepArmed => _endOfTrackSleepArmed;

  void setEndOfTrackSleep(bool armed) {
    _endOfTrackSleepArmed = armed;
  }

  Future<void> initialize() async {
    _audioSession = await AudioSession.instance;
    await _audioSession!.configure(const AudioSessionConfiguration.music());

    _interruptionSub = _audioSession!.interruptionEventStream.listen(_handleInterruption);
    _noisySub = _audioSession!.becomingNoisyEventStream.listen((_) {
      if (pauseOnHeadsetDisconnect && player.playing) {
        pause();
      }
    });

    _playbackEventSub = player.playbackEventStream.listen(
      (event) {
        _broadcastPlaybackState();
      },
      onError: (Object e, StackTrace st) {
        onPlaybackError?.call('Playback error: $e');
        _broadcastPlaybackState();
      },
    );

    _playerStateSub = player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        if (_endOfTrackSleepArmed) {
          _endOfTrackSleepArmed = false;
          onEndOfTrackSleepTriggered?.call();
          pause();
          return;
        }
        _handleTrackCompleted();
      }
      _broadcastPlaybackState();
    });

    _currentIndexSub = player.currentIndexStream.listen((idx) {
      if (idx != null && idx >= 0 && idx < _queueTracks.length) {
        if (_currentIndex != idx) {
          if (_endOfTrackSleepArmed) {
            _endOfTrackSleepArmed = false;
            onEndOfTrackSleepTriggered?.call();
            pause();
          }
          _currentIndex = idx;
          _emitCurrentTrack();
          _broadcastPlaybackState();
          onQueueOrStateChanged?.call();
        }
      }
    });
  }

  void _handleInterruption(AudioInterruptionEvent event) {
    if (audioFocusBehavior == AudioFocusBehavior.ignore) return;

    if (event.begin) {
      switch (event.type) {
        case AudioInterruptionType.duck:
          if (audioFocusBehavior == AudioFocusBehavior.duck ||
              audioFocusBehavior == AudioFocusBehavior.pause) {
            player.setVolume((_baseVolume * 0.25).clamp(0.0, 1.0));
          }
          break;
        case AudioInterruptionType.pause:
        case AudioInterruptionType.unknown:
          if (player.playing) {
            _interruptedForFocus = true;
            unawaited(player.pause());
          }
          break;
      }
    } else {
      switch (event.type) {
        case AudioInterruptionType.duck:
          player.setVolume(_baseVolume);
          break;
        case AudioInterruptionType.pause:
          if (_interruptedForFocus) {
            _interruptedForFocus = false;
            unawaited(player.setVolume(_baseVolume));
            unawaited(player.play());
          }
          break;
        case AudioInterruptionType.unknown:
          _interruptedForFocus = false;
          break;
      }
    }
  }

  Future<void> _handleTrackCompleted() async {
    if (_repeatMode == RepeatModeState.one) {
      await player.seek(Duration.zero);
      await player.setVolume(_baseVolume);
      unawaited(player.play());
      return;
    }
    if (_currentIndex < _queueTracks.length - 1) {
      await skipToNext();
    } else if (_repeatMode == RepeatModeState.all && _queueTracks.isNotEmpty) {
      await skipToQueueItem(0);
    } else {
      await player.pause();
      await player.seek(Duration.zero);
    }
  }

  /// Replaces the queue with [tracks] and starts playing at [initialIndex].
  Future<void> setQueueAndPlay(
    List<Track> tracks, {
    int initialIndex = 0,
    Duration initialPosition = Duration.zero,
    bool autoPlay = true,
    bool preserveShuffle = false,
  }) async {
    if (tracks.isEmpty) return;

    final safeIdx = initialIndex.clamp(0, tracks.length - 1);
    _originalOrderTracks = List<Track>.from(tracks);

    if (preserveShuffle && _shuffleEnabled && tracks.length > 1) {
      final anchor = tracks[safeIdx];
      final rest = List<Track>.from(tracks)..removeAt(safeIdx);
      rest.shuffle(Random());
      _queueTracks
        ..clear()
        ..add(anchor)
        ..addAll(rest);
      _currentIndex = 0;
    } else {
      _shuffleEnabled = false;
      _shuffleController.add(false);
      _queueTracks
        ..clear()
        ..addAll(tracks);
      _currentIndex = safeIdx;
    }

    await _rebuildAudioSource(
      initialIndex: _currentIndex,
      initialPosition: initialPosition,
      autoPlay: autoPlay,
    );
  }

  /// Restores a previously persisted queue without auto-blasting audio.
  Future<void> restoreQueue({
    required List<Track> queueTracks,
    required List<Track> originalOrderTracks,
    required int currentIndex,
    required Duration position,
    required bool shuffleEnabled,
    required RepeatModeState repeatMode,
    required double speed,
    required double pitch,
    required bool autoPlay,
  }) async {
    if (queueTracks.isEmpty) return;
    _queueTracks
      ..clear()
      ..addAll(queueTracks);
    _originalOrderTracks = originalOrderTracks.isNotEmpty
        ? List<Track>.from(originalOrderTracks)
        : List<Track>.from(queueTracks);
    _currentIndex = currentIndex.clamp(0, _queueTracks.length - 1);
    _shuffleEnabled = shuffleEnabled;
    _repeatMode = repeatMode;
    _shuffleController.add(_shuffleEnabled);
    _repeatController.add(_repeatMode);

    await player.setSpeed(speed.clamp(0.5, 2.0));
    await player.setPitch(pitch.clamp(0.5, 2.0));
    await _rebuildAudioSource(
      initialIndex: _currentIndex,
      initialPosition: position,
      autoPlay: autoPlay,
    );
  }

  Future<void> _rebuildAudioSource({
    required int initialIndex,
    Duration initialPosition = Duration.zero,
    required bool autoPlay,
  }) async {
    final safeIdx = initialIndex.clamp(0, _queueTracks.length - 1);
    final sources = _queueTracks.map(_trackToAudioSource).toList();
    // Build queue MediaItems synchronously so large libraries start playing immediately.
    queue.add(_queueTracks.map(_trackToMediaItemSync).toList());
    _queueTracksController.add(List.unmodifiable(_queueTracks));

    try {
      await player.setAudioSources(
        sources,
        initialIndex: safeIdx,
        initialPosition: initialPosition,
        preload: true,
      );
    } catch (e) {
      // Fallback: retry active track using file:// path if content:// failed on an OEM ROM
      final active = _queueTracks[safeIdx];
      try {
        await player.setAudioSource(
          _trackToAudioSource(active, preferFilePath: true),
          initialPosition: initialPosition,
        );
      } catch (e2) {
        onPlaybackError?.call('Could not load "${active.title}": $e2');
        return;
      }
    }

    _currentIndex = safeIdx;
    unawaited(_emitCurrentTrack());
    await _applyLoopMode();
    _broadcastPlaybackState();
    onQueueOrStateChanged?.call();

    if (autoPlay) {
      await play();
    }
  }

  AudioSource _trackToAudioSource(Track track, {bool preferFilePath = false}) {
    final uri = (preferFilePath && track.filePath.isNotEmpty)
        ? Uri.file(track.filePath)
        : (track.contentUri.isNotEmpty
            ? Uri.parse(track.contentUri)
            : Uri.file(track.filePath));
    return AudioSource.uri(uri, tag: track.id);
  }

  MediaItem _trackToMediaItemSync(Track track) {
    final cached = _artUriCache[track.id];
    final Uri? artUri = cached ??
        ((track.artworkPath != null && track.artworkPath!.isNotEmpty)
            ? Uri.file(track.artworkPath!)
            : null);
    return MediaItem(
      id: track.id.toString(),
      title: track.title,
      artist: track.artist,
      album: track.album,
      genre: track.genre,
      duration: track.duration,
      artUri: artUri,
      playable: true,
      extras: {
        'isFavorite': track.isFavorite,
        'codec': track.codec,
        'bitrateKbps': track.bitrateKbps,
      },
    );
  }

  Future<MediaItem> _trackToMediaItem(Track track) async {
    Uri? artUri = _artUriCache[track.id];
    if (artUri == null && track.artworkPath != null && track.artworkPath!.isNotEmpty) {
      final contentUriStr = await _nativeMedia.getArtworkContentUri(track.artworkPath);
      if (contentUriStr != null && contentUriStr.isNotEmpty) {
        artUri = Uri.parse(contentUriStr);
      } else {
        artUri = Uri.file(track.artworkPath!);
      }
      _artUriCache[track.id] = artUri;
    }

    return MediaItem(
      id: track.id.toString(),
      title: track.title,
      artist: track.artist,
      album: track.album,
      genre: track.genre,
      duration: track.duration,
      artUri: artUri,
      playable: true,
      extras: {
        'isFavorite': track.isFavorite,
        'codec': track.codec,
        'bitrateKbps': track.bitrateKbps,
      },
    );
  }

  void updateTrackMetadataInQueue(Track updated) {
    bool changed = false;
    for (int i = 0; i < _queueTracks.length; i++) {
      if (_queueTracks[i].id == updated.id) {
        _queueTracks[i] = updated;
        changed = true;
      }
    }
    for (int i = 0; i < _originalOrderTracks.length; i++) {
      if (_originalOrderTracks[i].id == updated.id) {
        _originalOrderTracks[i] = updated;
      }
    }
    if (updated.artworkPath != null && updated.artworkPath!.isNotEmpty) {
      _artUriCache.remove(updated.id);
    }
    if (changed) {
      _queueTracksController.add(List.unmodifiable(_queueTracks));
      _emitCurrentTrack();
      _broadcastPlaybackState();
    }
  }

  Future<void> _emitCurrentTrack() async {
    final track = currentTrack;
    _currentTrackController.add(track);
    if (track != null) {
      final item = await _trackToMediaItem(track);
      mediaItem.add(item);
    } else {
      mediaItem.add(null);
    }
  }

  Future<void> playNext(Track track) async {
    if (_queueTracks.isEmpty) {
      await setQueueAndPlay([track]);
      return;
    }
    final insertIdx = (_currentIndex + 1).clamp(0, _queueTracks.length);
    _queueTracks.insert(insertIdx, track);
    _originalOrderTracks.add(track);
    await player.insertAudioSource(insertIdx, _trackToAudioSource(track));
    final items = _queueTracks.map(_trackToMediaItemSync).toList();
    queue.add(items);
    _queueTracksController.add(List.unmodifiable(_queueTracks));
    onQueueOrStateChanged?.call();
  }

  Future<void> addToQueue(List<Track> tracks) async {
    if (tracks.isEmpty) return;
    if (_queueTracks.isEmpty) {
      await setQueueAndPlay(tracks);
      return;
    }
    _queueTracks.addAll(tracks);
    _originalOrderTracks.addAll(tracks);
    await player.addAudioSources(tracks.map(_trackToAudioSource).toList());
    final items = _queueTracks.map(_trackToMediaItemSync).toList();
    queue.add(items);
    _queueTracksController.add(List.unmodifiable(_queueTracks));
    onQueueOrStateChanged?.call();
  }

  Future<void> removeQueueItemAtIndex(int index) async {
    if (index < 0 || index >= _queueTracks.length) return;
    final removed = _queueTracks.removeAt(index);
    _originalOrderTracks.removeWhere((t) => t.id == removed.id);
    await player.removeAudioSourceAt(index);
    if (_queueTracks.isEmpty) {
      _currentIndex = 0;
      await stop();
    } else if (index < _currentIndex) {
      _currentIndex--;
    } else if (_currentIndex >= _queueTracks.length) {
      _currentIndex = _queueTracks.length - 1;
    }
    final items = _queueTracks.map(_trackToMediaItemSync).toList();
    queue.add(items);
    _queueTracksController.add(List.unmodifiable(_queueTracks));
    await _emitCurrentTrack();
    onQueueOrStateChanged?.call();
  }

  Future<void> moveQueueItem(int oldIndex, int newIndex) async {
    if (oldIndex == newIndex ||
        oldIndex < 0 ||
        oldIndex >= _queueTracks.length ||
        newIndex < 0 ||
        newIndex >= _queueTracks.length) {
      return;
    }
    final moved = _queueTracks.removeAt(oldIndex);
    _queueTracks.insert(newIndex, moved);
    await player.moveAudioSource(oldIndex, newIndex);
    if (_currentIndex == oldIndex) {
      _currentIndex = newIndex;
    } else if (oldIndex < _currentIndex && newIndex >= _currentIndex) {
      _currentIndex--;
    } else if (oldIndex > _currentIndex && newIndex <= _currentIndex) {
      _currentIndex++;
    }
    final items = _queueTracks.map(_trackToMediaItemSync).toList();
    queue.add(items);
    _queueTracksController.add(List.unmodifiable(_queueTracks));
    onQueueOrStateChanged?.call();
  }

  Future<void> clearQueue() async {
    await stop();
    _queueTracks.clear();
    _originalOrderTracks.clear();
    _currentIndex = 0;
    queue.add(const []);
    _queueTracksController.add(const []);
    _currentTrackController.add(null);
    mediaItem.add(null);
    onQueueOrStateChanged?.call();
  }

  Future<void> toggleShuffle() async {
    if (_queueTracks.isEmpty) {
      _shuffleEnabled = !_shuffleEnabled;
      _shuffleController.add(_shuffleEnabled);
      return;
    }
    final activeTrack = currentTrack;
    final pos = player.position;
    final wasPlaying = player.playing;
    _shuffleEnabled = !_shuffleEnabled;
    _shuffleController.add(_shuffleEnabled);

    if (_shuffleEnabled) {
      final rest = _queueTracks.where((t) => t.id != activeTrack?.id).toList()
        ..shuffle(Random());
      _queueTracks
        ..clear()
        ..addAll([?activeTrack, ...rest]);
      _currentIndex = 0;
    } else {
      _queueTracks
        ..clear()
        ..addAll(_originalOrderTracks);
      _currentIndex = activeTrack != null
          ? max(0, _queueTracks.indexWhere((t) => t.id == activeTrack.id))
          : 0;
    }

    await _rebuildAudioSource(
      initialIndex: _currentIndex,
      initialPosition: pos,
      autoPlay: wasPlaying,
    );
  }

  Future<void> cycleRepeatMode() async {
    switch (_repeatMode) {
      case RepeatModeState.off:
        _repeatMode = RepeatModeState.all;
        break;
      case RepeatModeState.all:
        _repeatMode = RepeatModeState.one;
        break;
      case RepeatModeState.one:
        _repeatMode = RepeatModeState.off;
        break;
    }
    _repeatController.add(_repeatMode);
    await _applyLoopMode();
    _broadcastPlaybackState();
    onQueueOrStateChanged?.call();
  }

  Future<void> _applyLoopMode() async {
    switch (_repeatMode) {
      case RepeatModeState.off:
        await player.setLoopMode(LoopMode.off);
        break;
      case RepeatModeState.all:
        await player.setLoopMode(LoopMode.all);
        break;
      case RepeatModeState.one:
        await player.setLoopMode(LoopMode.one);
        break;
    }
  }

  Future<void> setVolumeDirect(double volume) async {
    await player.setVolume(volume.clamp(0.0, 1.0));
  }

  Future<void> restoreBaseVolume() async {
    await player.setVolume(_baseVolume);
  }

  Future<void> setPlaybackSpeed(double speed) async {
    await player.setSpeed(speed.clamp(0.5, 2.0));
    _broadcastPlaybackState();
    onQueueOrStateChanged?.call();
  }

  Future<void> setPlaybackPitch(double pitch) async {
    await player.setPitch(pitch.clamp(0.5, 2.0));
    onQueueOrStateChanged?.call();
  }

  Future<void> setSkipSilence(bool enabled) async {
    try {
      await player.setSkipSilenceEnabled(enabled);
    } catch (_) {}
  }

  // --- BaseAudioHandler overrides (notification, lock screen, headset, Android Auto) ---

  @override
  Future<void> play() async {
    final gen = ++_fadeGeneration;
    try {
      await _audioSession?.setActive(true);
    } catch (_) {}

    if (smoothFadePlayPause) {
      await player.setVolume(0.0);
      // In just_audio, play() does not complete until paused/stopped/completed!
      // NEVER await player.play() before fading volume back up.
      unawaited(player.play());
      _broadcastPlaybackState();
      onQueueOrStateChanged?.call();

      const steps = 6;
      for (int i = 1; i <= steps; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 22));
        if (_fadeGeneration != gen) return;
        await player.setVolume(_baseVolume * (i / steps));
      }
      if (_fadeGeneration == gen) {
        await player.setVolume(_baseVolume);
      }
    } else {
      await player.setVolume(_baseVolume);
      unawaited(player.play());
      _broadcastPlaybackState();
      onQueueOrStateChanged?.call();
    }
  }

  @override
  Future<void> pause() async {
    final gen = ++_fadeGeneration;
    if (smoothFadePlayPause && player.playing) {
      const steps = 5;
      for (int i = steps - 1; i >= 0; i--) {
        if (_fadeGeneration != gen) return;
        await player.setVolume(_baseVolume * (i / steps));
        await Future<void>.delayed(const Duration(milliseconds: 18));
      }
      if (_fadeGeneration != gen) return;
    }
    await player.pause();
    await player.setVolume(_baseVolume);
    _broadcastPlaybackState();
    onQueueOrStateChanged?.call();
  }

  @override
  Future<void> stop() async {
    _fadeGeneration++;
    await player.stop();
    await player.setVolume(_baseVolume);
    try {
      await _audioSession?.setActive(false);
    } catch (_) {}
    _broadcastPlaybackState();
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) async {
    await player.seek(position);
    _broadcastPlaybackState();
    onQueueOrStateChanged?.call();
  }

  @override
  Future<void> skipToNext() async {
    if (_queueTracks.isEmpty) return;
    if (_currentIndex < _queueTracks.length - 1) {
      await player.seekToNext();
    } else if (_repeatMode == RepeatModeState.all) {
      await player.seek(Duration.zero, index: 0);
    }
    _broadcastPlaybackState();
    onQueueOrStateChanged?.call();
  }

  @override
  Future<void> skipToPrevious() async {
    if (_queueTracks.isEmpty) return;
    if (player.position > const Duration(seconds: 3)) {
      await player.seek(Duration.zero);
    } else if (_currentIndex > 0) {
      await player.seekToPrevious();
    } else if (_repeatMode == RepeatModeState.all) {
      await player.seek(Duration.zero, index: _queueTracks.length - 1);
    } else {
      await player.seek(Duration.zero);
    }
    _broadcastPlaybackState();
    onQueueOrStateChanged?.call();
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= _queueTracks.length) return;
    _currentIndex = index;
    await player.seek(Duration.zero, index: index);
    if (!player.playing) await play();
    await _emitCurrentTrack();
    _broadcastPlaybackState();
    onQueueOrStateChanged?.call();
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    final shouldShuffle = shuffleMode != AudioServiceShuffleMode.none;
    if (shouldShuffle != _shuffleEnabled) {
      await toggleShuffle();
    }
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    switch (repeatMode) {
      case AudioServiceRepeatMode.none:
        _repeatMode = RepeatModeState.off;
        break;
      case AudioServiceRepeatMode.one:
        _repeatMode = RepeatModeState.one;
        break;
      case AudioServiceRepeatMode.all:
      case AudioServiceRepeatMode.group:
        _repeatMode = RepeatModeState.all;
        break;
    }
    _repeatController.add(_repeatMode);
    await _applyLoopMode();
    _broadcastPlaybackState();
  }

  @override
  Future<void> customAction(String name, [Map<String, dynamic>? extras]) async {
    if (name == 'toggle_favorite') {
      final track = currentTrack;
      if (track != null && onToggleFavoriteRequested != null) {
        await onToggleFavoriteRequested!(track.id);
      }
    } else if (name == 'cycle_repeat') {
      await cycleRepeatMode();
    } else if (name == 'toggle_shuffle') {
      await toggleShuffle();
    }
  }

  @override
  Future<void> onTaskRemoved() async {
    if (!player.playing) {
      await stop();
    }
  }

  // --- Android Auto MediaBrowserServiceCompat support ---

  @override
  Future<List<MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async {
    final library = libraryProvider?.call() ?? const <Track>[];
    final playlists = playlistsProvider?.call() ?? const <PlaylistModel>[];

    switch (parentMediaId) {
      case AudioService.browsableRootId:
      case AppConstants.autoRootId:
        return const [
          MediaItem(id: AppConstants.autoRecentId, title: 'Recently Played', playable: false),
          MediaItem(id: AppConstants.autoFavoritesId, title: 'Favorites', playable: false),
          MediaItem(id: AppConstants.autoAllSongsId, title: 'All Songs', playable: false),
          MediaItem(id: AppConstants.autoAlbumsId, title: 'Albums', playable: false),
          MediaItem(id: AppConstants.autoArtistsId, title: 'Artists', playable: false),
          MediaItem(id: AppConstants.autoPlaylistsId, title: 'Playlists', playable: false),
          MediaItem(id: AppConstants.autoFoldersId, title: 'Folders', playable: false),
        ];

      case AppConstants.autoRecentId:
        final recent = library.where((t) => t.lastPlayedAt > 0).toList()
          ..sort((a, b) => b.lastPlayedAt.compareTo(a.lastPlayedAt));
        return Future.wait(recent.take(50).map(_trackToMediaItem));

      case AppConstants.autoFavoritesId:
        final favs = library.where((t) => t.isFavorite).toList();
        return Future.wait(favs.map(_trackToMediaItem));

      case AppConstants.autoAllSongsId:
        return Future.wait(library.take(200).map(_trackToMediaItem));

      case AppConstants.autoAlbumsId:
        final albums = <String, Track>{};
        for (final t in library) {
          albums.putIfAbsent(t.album, () => t);
        }
        return albums.entries
            .map((e) => MediaItem(
                  id: 'album:${e.key}',
                  title: e.key,
                  artist: e.value.artist,
                  playable: false,
                ))
            .toList()
          ..sort((a, b) => a.title.compareTo(b.title));

      case AppConstants.autoArtistsId:
        final artists = library.map((t) => t.artist).toSet().toList()..sort();
        return artists
            .map((name) => MediaItem(
                  id: 'artist:$name',
                  title: name,
                  playable: false,
                ))
            .toList();

      case AppConstants.autoPlaylistsId:
        return playlists
            .map((p) => MediaItem(
                  id: 'playlist:${p.id}',
                  title: p.name,
                  displaySubtitle: '${p.trackCount} tracks',
                  playable: false,
                ))
            .toList();

      case AppConstants.autoFoldersId:
        final folders = library.map((t) => t.folderPath).toSet().toList()..sort();
        return folders
            .map((fp) => MediaItem(
                  id: 'folder:$fp',
                  title: fp.split('/').last,
                  displaySubtitle: fp,
                  playable: false,
                ))
            .toList();
    }

    if (parentMediaId.startsWith('album:')) {
      final name = parentMediaId.substring('album:'.length);
      final tracks = library.where((t) => t.album == name).toList()
        ..sort((a, b) => a.trackNumber.compareTo(b.trackNumber));
      return Future.wait(tracks.map(_trackToMediaItem));
    }
    if (parentMediaId.startsWith('artist:')) {
      final name = parentMediaId.substring('artist:'.length);
      final tracks = library.where((t) => t.artist == name).toList();
      return Future.wait(tracks.map(_trackToMediaItem));
    }
    if (parentMediaId.startsWith('playlist:')) {
      final pid = parentMediaId.substring('playlist:'.length);
      final pl = playlists.where((p) => p.id == pid).firstOrNull;
      if (pl == null) return const [];
      final byId = {for (final t in library) t.id: t};
      final tracks = pl.trackIds.map((id) => byId[id]).whereType<Track>().toList();
      return Future.wait(tracks.map(_trackToMediaItem));
    }
    if (parentMediaId.startsWith('folder:')) {
      final fp = parentMediaId.substring('folder:'.length);
      final tracks = library.where((t) => t.folderPath == fp).toList();
      return Future.wait(tracks.map(_trackToMediaItem));
    }

    return const [];
  }

  @override
  Future<void> playFromMediaId(String mediaId, [Map<String, dynamic>? extras]) async {
    final library = libraryProvider?.call() ?? const <Track>[];
    final trackId = int.tryParse(mediaId);
    if (trackId != null) {
      final idx = library.indexWhere((t) => t.id == trackId);
      if (idx >= 0) {
        await setQueueAndPlay(library, initialIndex: idx, autoPlay: true);
      }
    }
  }

  @override
  Future<List<MediaItem>> search(String query, [Map<String, dynamic>? extras]) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final library = libraryProvider?.call() ?? const <Track>[];
    final matches = library.where((t) =>
        t.title.toLowerCase().contains(q) ||
        t.artist.toLowerCase().contains(q) ||
        t.album.toLowerCase().contains(q));
    return Future.wait(matches.take(30).map(_trackToMediaItem));
  }

  void _broadcastPlaybackState() {
    final playing = player.playing;
    final fav = currentTrack?.isFavorite ?? false;
    final repeatIcon = _repeatMode == RepeatModeState.one
        ? 'drawable/ic_stat_repeat_one'
        : 'drawable/ic_stat_repeat';

    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.custom(
            androidIcon: fav
                ? 'drawable/ic_stat_favorite'
                : 'drawable/ic_stat_favorite_border',
            label: fav ? 'Unfavorite' : 'Favorite',
            name: 'toggle_favorite',
          ),
          MediaControl.skipToPrevious,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.custom(
            androidIcon: repeatIcon,
            label: switch (_repeatMode) {
              RepeatModeState.off => 'Repeat Off',
              RepeatModeState.all => 'Repeat All',
              RepeatModeState.one => 'Repeat One',
            },
            name: 'cycle_repeat',
          ),
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.setShuffleMode,
          MediaAction.setRepeatMode,
          MediaAction.playFromMediaId,
          MediaAction.playFromSearch,
        },
        androidCompactActionIndices: const [1, 2, 3],
        processingState: const {
          ProcessingState.idle: AudioProcessingState.idle,
          ProcessingState.loading: AudioProcessingState.loading,
          ProcessingState.buffering: AudioProcessingState.buffering,
          ProcessingState.ready: AudioProcessingState.ready,
          ProcessingState.completed: AudioProcessingState.completed,
        }[player.processingState]!,
        playing: playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
        queueIndex: _queueTracks.isEmpty ? null : _currentIndex,
        shuffleMode: _shuffleEnabled
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
        repeatMode: switch (_repeatMode) {
          RepeatModeState.off => AudioServiceRepeatMode.none,
          RepeatModeState.all => AudioServiceRepeatMode.all,
          RepeatModeState.one => AudioServiceRepeatMode.one,
        },
      ),
    );
  }

  Future<void> disposeHandler() async {
    await _interruptionSub?.cancel();
    await _noisySub?.cancel();
    await _playbackEventSub?.cancel();
    await _playerStateSub?.cancel();
    await _currentIndexSub?.cancel();
    await _queueTracksController.close();
    await _currentTrackController.close();
    await _shuffleController.close();
    await _repeatController.close();
    await player.dispose();
  }
}
