import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/theme/amoled_theme.dart';
import '../core/theme/palette_extractor.dart';
import '../models/app_settings.dart';
import '../models/track.dart';
import '../services/obsidian_audio_handler.dart';
import '../services/playback_persistence_service.dart';
import 'library_provider.dart';

class PlayerProvider extends ChangeNotifier {
  final ObsidianAudioHandler handler;
  final PlaybackPersistenceService _persistence;
  final LibraryProvider _library;

  PlayerProvider(this.handler, this._persistence, this._library);

  Track? _currentTrack;
  List<Track> _queue = [];
  bool _isPlaying = false;
  bool _shuffleEnabled = false;
  RepeatModeState _repeatMode = RepeatModeState.off;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _speed = 1.0;
  double _pitch = 1.0;
  Color? _dynamicArtworkAccent;

  // Sleep timer state
  Timer? _sleepTimer;
  Duration? _sleepRemaining;
  bool _sleepEndOfTrack = false;
  bool _sleepFadeEnabled = true;
  int _sleepFadeSeconds = 15;
  String? _lastPlaybackError;
  String? get lastPlaybackError => _lastPlaybackError;
  void clearPlaybackError() {
    _lastPlaybackError = null;
    notifyListeners();
  }

  // Play count tracking
  int? _lastCountedTrackId;
  int _activeTrackListenedMs = 0;
  DateTime? _lastTickTime;

  // Persistence debounce
  Timer? _persistTimer;
  int _lastPersistedSec = -1;

  StreamSubscription<Track?>? _trackSub;
  StreamSubscription<List<Track>>? _queueSub;
  StreamSubscription<bool>? _shuffleSub;
  StreamSubscription<RepeatModeState>? _repeatSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration?>? _durSub;
  StreamSubscription<bool>? _playingSub;

  Track? get currentTrack => _currentTrack;
  List<Track> get queue => _queue;
  bool get isPlaying => _isPlaying;
  bool get shuffleEnabled => _shuffleEnabled;
  RepeatModeState get repeatMode => _repeatMode;
  Duration get position => _position;
  Duration get duration => _duration.inMilliseconds > 0
      ? _duration
      : (_currentTrack?.duration ?? Duration.zero);
  double get speed => _speed;
  double get pitch => _pitch;
  Color? get dynamicArtworkAccent => _dynamicArtworkAccent;

  Duration? get sleepRemaining => _sleepRemaining;
  bool get sleepEndOfTrack => _sleepEndOfTrack;
  bool get isSleepTimerActive => _sleepRemaining != null || _sleepEndOfTrack;
  int? get audioSessionId => handler.audioSessionId;

  Color effectiveAccent(AppSettings settings) {
    final base = AmoledTheme.accentById(settings.accentPresetId);
    if (settings.dynamicArtworkAccent && _dynamicArtworkAccent != null) {
      return _dynamicArtworkAccent!;
    }
    return base;
  }

  void attachSettings(AppSettings settings) {
    handler.audioFocusBehavior = settings.audioFocusBehavior;
    handler.pauseOnHeadsetDisconnect = settings.pauseOnHeadsetDisconnect;
    handler.smoothFadePlayPause = settings.smoothFadePlayPause;
    handler.setSkipSilence(settings.skipSilence);
    _sleepFadeEnabled = settings.sleepTimerFadeOut;
    _sleepFadeSeconds = settings.sleepTimerFadeSeconds;
    notifyListeners();
  }

  void initialize() {
    handler.onQueueOrStateChanged = _schedulePersist;
    handler.onPlaybackError = (msg) {
      _lastPlaybackError = msg;
      notifyListeners();
    };
    handler.onEndOfTrackSleepTriggered = () {
      _sleepEndOfTrack = false;
      _sleepRemaining = null;
      notifyListeners();
    };
    handler.onToggleFavoriteRequested = (trackId) async {
      final updated = await _library.toggleFavorite(trackId);
      if (updated != null) {
        handler.updateTrackMetadataInQueue(updated);
      }
    };

    _trackSub = handler.currentTrackStream.listen((track) {
      final changed = _currentTrack?.id != track?.id;
      _currentTrack = track;
      if (changed) {
        _activeTrackListenedMs = 0;
        _lastTickTime = DateTime.now();
        if (track != null) {
          _extractAccentForTrack(track);
          if (track.artworkPath == null || track.artworkPath!.isEmpty) {
            _library.ensureArtworkForTrack(track).then((artPath) {
              if (artPath != null && _currentTrack?.id == track.id) {
                final updated = _currentTrack!.copyWith(artworkPath: artPath);
                _currentTrack = updated;
                handler.updateTrackMetadataInQueue(updated);
                _extractAccentForTrack(updated);
                notifyListeners();
              }
            });
          }
        } else {
          _dynamicArtworkAccent = null;
        }
      }
      notifyListeners();
    });

    _queueSub = handler.queueTracksStream.listen((list) {
      _queue = list;
      notifyListeners();
    });

    _shuffleSub = handler.shuffleStream.listen((val) {
      _shuffleEnabled = val;
      notifyListeners();
    });

    _repeatSub = handler.repeatStream.listen((val) {
      _repeatMode = val;
      notifyListeners();
    });

    _playingSub = handler.player.playingStream.listen((playing) {
      _isPlaying = playing;
      _lastTickTime = DateTime.now();
      if (!playing) {
        _persistNow();
      }
      notifyListeners();
    });

    _durSub = handler.player.durationStream.listen((dur) {
      if (dur != null) {
        _duration = dur;
        notifyListeners();
      }
    });

    _posSub = handler.player.positionStream.listen((pos) {
      _position = pos;
      _trackListenProgress();
      final sec = pos.inSeconds;
      if (_isPlaying && (sec - _lastPersistedSec).abs() >= 10) {
        _lastPersistedSec = sec;
        _persistNow();
      }
      notifyListeners();
    });
  }

  void _trackListenProgress() {
    final track = _currentTrack;
    if (track == null || !_isPlaying) return;
    final now = DateTime.now();
    if (_lastTickTime != null) {
      final delta = now.difference(_lastTickTime!).inMilliseconds;
      if (delta > 0 && delta < 2500) {
        _activeTrackListenedMs += delta;
      }
    }
    _lastTickTime = now;

    if (_lastCountedTrackId == track.id) return;
    final thresholdMs = (track.durationMs * 0.5).round().clamp(5000, 20000);
    if (_activeTrackListenedMs >= thresholdMs) {
      _lastCountedTrackId = track.id;
      _library.recordPlay(track.id).then((updated) {
        if (updated != null) {
          handler.updateTrackMetadataInQueue(updated);
        }
      });
    }
  }

  Future<void> _extractAccentForTrack(Track track) async {
    final color = await PaletteExtractor.extractAccentFromFile(
      track.artworkPath,
      fallback: AmoledTheme.accentById('cyan'),
    );
    if (color != null && _currentTrack?.id == track.id) {
      _dynamicArtworkAccent = color;
      notifyListeners();
    }
  }

  Future<void> restoreLastSession({required bool autoPlay}) async {
    final saved = await _persistence.load();
    if (saved == null || saved.queueTrackIds.isEmpty) return;

    final byId = {for (final t in _library.tracks) t.id: t};
    final restoredQueue =
        saved.queueTrackIds.map((id) => byId[id]).whereType<Track>().toList();
    if (restoredQueue.isEmpty) return;

    final restoredOriginal = saved.originalOrderTrackIds
        .map((id) => byId[id])
        .whereType<Track>()
        .toList();

    final repeat = RepeatModeState.values[
        saved.repeatModeIndex.clamp(0, RepeatModeState.values.length - 1)];

    _speed = saved.speed.clamp(0.5, 2.0);
    _pitch = saved.pitch.clamp(0.5, 2.0);

    await handler.restoreQueue(
      queueTracks: restoredQueue,
      originalOrderTracks: restoredOriginal,
      currentIndex: saved.currentIndex.clamp(0, restoredQueue.length - 1),
      position: Duration(milliseconds: saved.positionMs.clamp(0, 86400000)),
      shuffleEnabled: saved.shuffleEnabled,
      repeatMode: repeat,
      speed: _speed,
      pitch: _pitch,
      autoPlay: autoPlay,
    );
  }

  void _schedulePersist() {
    _persistTimer?.cancel();
    _persistTimer = Timer(const Duration(milliseconds: 600), _persistNow);
  }

  Future<void> _persistNow() async {
    final q = handler.queueTracks;
    if (q.isEmpty) return;
    await _persistence.save(
      SavedPlaybackState(
        queueTrackIds: q.map((t) => t.id).toList(),
        originalOrderTrackIds: handler.originalOrderTracks.map((t) => t.id).toList(),
        currentIndex: handler.currentIndex,
        positionMs: handler.player.position.inMilliseconds,
        shuffleEnabled: handler.shuffleEnabled,
        repeatModeIndex: handler.repeatMode.index,
        speed: _speed,
        pitch: _pitch,
      ),
    );
  }

  Future<void> playTracks(List<Track> tracks, {int startIndex = 0, bool shuffle = false}) async {
    if (tracks.isEmpty) return;
    _lastCountedTrackId = null;
    if (shuffle) {
      await handler.setQueueAndPlay(
        tracks,
        initialIndex: startIndex,
        autoPlay: false,
      );
      await handler.toggleShuffle();
      await handler.play();
    } else {
      await handler.setQueueAndPlay(tracks, initialIndex: startIndex, autoPlay: true);
    }
  }

  Future<void> playPause() async {
    if (_isPlaying) {
      await handler.pause();
    } else {
      await handler.play();
    }
  }

  Future<void> seek(Duration position) => handler.seek(position);
  Future<void> skipNext() {
    _lastCountedTrackId = null;
    return handler.skipToNext();
  }

  Future<void> skipPrevious() {
    _lastCountedTrackId = null;
    return handler.skipToPrevious();
  }

  Future<void> skipToQueueItem(int index) {
    _lastCountedTrackId = null;
    return handler.skipToQueueItem(index);
  }

  Future<void> playNext(Track track) => handler.playNext(track);
  Future<void> addToQueue(List<Track> tracks) => handler.addToQueue(tracks);
  Future<void> removeQueueItem(int index) => handler.removeQueueItemAtIndex(index);
  Future<void> moveQueueItem(int oldIdx, int newIdx) => handler.moveQueueItem(oldIdx, newIdx);
  Future<void> clearQueue() => handler.clearQueue();
  Future<void> toggleShuffle() => handler.toggleShuffle();
  Future<void> cycleRepeatMode() => handler.cycleRepeatMode();

  Future<void> toggleFavoriteCurrent() async {
    final track = _currentTrack;
    if (track == null) return;
    final updated = await _library.toggleFavorite(track.id);
    if (updated != null) {
      _currentTrack = updated;
      handler.updateTrackMetadataInQueue(updated);
      notifyListeners();
    }
  }

  Future<void> setSpeed(double value) async {
    _speed = value.clamp(0.5, 2.0);
    await handler.setPlaybackSpeed(_speed);
    notifyListeners();
  }

  Future<void> setPitch(double value) async {
    _pitch = value.clamp(0.5, 2.0);
    await handler.setPlaybackPitch(_pitch);
    notifyListeners();
  }

  Future<void> resetSpeedAndPitch() async {
    _speed = 1.0;
    _pitch = 1.0;
    await handler.setPlaybackSpeed(1.0);
    await handler.setPlaybackPitch(1.0);
    notifyListeners();
  }

  // --- Sleep Timer with real gradual audio fade-out ---

  void startSleepTimer(Duration duration, {bool fadeOut = true, int fadeSeconds = 15}) {
    cancelSleepTimer();
    _sleepFadeEnabled = fadeOut;
    _sleepFadeSeconds = fadeSeconds.clamp(3, 60);
    _sleepRemaining = duration;
    _sleepEndOfTrack = false;
    handler.setEndOfTrackSleep(false);
    notifyListeners();

    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      final rem = _sleepRemaining;
      if (rem == null) {
        timer.cancel();
        return;
      }
      final next = rem - const Duration(seconds: 1);
      if (next <= Duration.zero) {
        timer.cancel();
        _sleepRemaining = null;
        await handler.pause();
        await handler.restoreBaseVolume();
        notifyListeners();
        return;
      }
      _sleepRemaining = next;

      // Apply real smooth volume fade-out during the final N seconds
      if (_sleepFadeEnabled && next.inSeconds <= _sleepFadeSeconds && _isPlaying) {
        final vol = (next.inSeconds / _sleepFadeSeconds).clamp(0.05, 1.0);
        await handler.setVolumeDirect(vol);
      }
      notifyListeners();
    });
  }

  void extendSleepTimer(Duration extra) {
    if (_sleepRemaining == null) return;
    _sleepRemaining = _sleepRemaining! + extra;
    handler.restoreBaseVolume();
    notifyListeners();
  }

  void startEndOfTrackSleepTimer() {
    cancelSleepTimer();
    _sleepEndOfTrack = true;
    handler.setEndOfTrackSleep(true);
    notifyListeners();
  }

  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepRemaining = null;
    _sleepEndOfTrack = false;
    handler.setEndOfTrackSleep(false);
    handler.restoreBaseVolume();
    notifyListeners();
  }

  void onAppLifecyclePaused() {
    _persistNow();
  }

  @override
  void dispose() {
    _persistNow();
    _sleepTimer?.cancel();
    _persistTimer?.cancel();
    _trackSub?.cancel();
    _queueSub?.cancel();
    _shuffleSub?.cancel();
    _repeatSub?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    _playingSub?.cancel();
    super.dispose();
  }
}
