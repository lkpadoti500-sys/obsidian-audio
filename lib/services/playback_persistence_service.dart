import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';

class SavedPlaybackState {
  final List<int> queueTrackIds;
  final List<int> originalOrderTrackIds;
  final int currentIndex;
  final int positionMs;
  final bool shuffleEnabled;
  final int repeatModeIndex; // 0=off, 1=all, 2=one
  final double speed;
  final double pitch;

  const SavedPlaybackState({
    required this.queueTrackIds,
    required this.originalOrderTrackIds,
    required this.currentIndex,
    required this.positionMs,
    required this.shuffleEnabled,
    required this.repeatModeIndex,
    required this.speed,
    required this.pitch,
  });

  Map<String, dynamic> toJson() => {
        'queueTrackIds': queueTrackIds,
        'originalOrderTrackIds': originalOrderTrackIds,
        'currentIndex': currentIndex,
        'positionMs': positionMs,
        'shuffleEnabled': shuffleEnabled,
        'repeatModeIndex': repeatModeIndex,
        'speed': speed,
        'pitch': pitch,
      };

  factory SavedPlaybackState.fromJson(Map<String, dynamic> json) {
    return SavedPlaybackState(
      queueTrackIds: (json['queueTrackIds'] as List<dynamic>? ?? [])
          .map((e) => (e as num).toInt())
          .toList(),
      originalOrderTrackIds: (json['originalOrderTrackIds'] as List<dynamic>? ?? [])
          .map((e) => (e as num).toInt())
          .toList(),
      currentIndex: (json['currentIndex'] as num?)?.toInt() ?? 0,
      positionMs: (json['positionMs'] as num?)?.toInt() ?? 0,
      shuffleEnabled: json['shuffleEnabled'] as bool? ?? false,
      repeatModeIndex: (json['repeatModeIndex'] as num?)?.toInt() ?? 0,
      speed: (json['speed'] as num?)?.toDouble() ?? 1.0,
      pitch: (json['pitch'] as num?)?.toDouble() ?? 1.0,
    );
  }
}

class PlaybackPersistenceService {
  Future<void> save(SavedPlaybackState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      AppConstants.prefPlaybackStateKey,
      jsonEncode(state.toJson()),
    );
  }

  Future<SavedPlaybackState?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(AppConstants.prefPlaybackStateKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return SavedPlaybackState.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.prefPlaybackStateKey);
  }
}
