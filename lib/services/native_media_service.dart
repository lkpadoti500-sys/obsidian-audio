import 'package:flutter/services.dart';

import '../core/constants/app_constants.dart';
import '../models/track.dart';

class NativeMediaService {
  static const MethodChannel _channel = MethodChannel(AppConstants.mediaStoreChannel);

  Future<List<Track>> scanAudioFiles({
    int minDurationMs = 0,
    int minSizeBytes = 0,
    List<String> excludedFolders = const [],
    bool extractArtwork = true,
  }) async {
    final raw = await _channel.invokeMethod<List<dynamic>>('scanAudioFiles', {
      'minDurationMs': minDurationMs,
      'minSizeBytes': minSizeBytes,
      'excludedFolders': excludedFolders,
      'extractArtwork': extractArtwork,
    });
    if (raw == null) return [];
    return raw
        .whereType<Map<dynamic, dynamic>>()
        .map(Track.fromMediaStoreMap)
        .toList();
  }

  Future<String?> extractArtwork({
    required int trackId,
    required int albumId,
    required String filePath,
    int size = 512,
  }) async {
    try {
      return await _channel.invokeMethod<String>('extractArtwork', {
        'trackId': trackId,
        'albumId': albumId,
        'filePath': filePath,
        'size': size,
      });
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<String?> getArtworkContentUri(String? filePath) async {
    if (filePath == null || filePath.isEmpty) return null;
    try {
      return await _channel.invokeMethod<String>('getArtworkContentUri', {
        'filePath': filePath,
      });
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> getTrackDetails({
    required String filePath,
    required String contentUri,
  }) async {
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>('getTrackDetails', {
        'filePath': filePath,
        'contentUri': contentUri,
      });
      if (res == null) return {};
      return res.map((k, v) => MapEntry(k.toString(), v));
    } catch (_) {
      return {};
    }
  }

  Future<({String content, String path, String type})?> findSidecarLyrics(String audioPath) async {
    if (audioPath.isEmpty) return null;
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>('findSidecarLyrics', {
        'audioPath': audioPath,
      });
      if (res == null) return null;
      final content = res['content'] as String?;
      final path = res['path'] as String?;
      final type = res['type'] as String? ?? 'lrc';
      if (content == null || content.trim().isEmpty || path == null) return null;
      return (content: content, path: path, type: type);
    } catch (_) {
      return null;
    }
  }

  Future<int> getArtworkCacheSize() async {
    try {
      return (await _channel.invokeMethod<int>('getArtworkCacheSize')) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<int> clearArtworkCache() async {
    try {
      return (await _channel.invokeMethod<int>('clearArtworkCache')) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<({bool deleted, bool pendingIntent, String? reason})> deleteTrack({
    required int trackId,
    required String filePath,
  }) async {
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>('deleteTrack', {
        'trackId': trackId,
        'filePath': filePath,
      });
      return (
        deleted: res?['deleted'] as bool? ?? false,
        pendingIntent: res?['pendingIntent'] as bool? ?? false,
        reason: res?['reason'] as String?,
      );
    } catch (e) {
      return (deleted: false, pendingIntent: false, reason: e.toString());
    }
  }

  Future<({bool ok, bool needsPermission})> setAsRingtone(int trackId) async {
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>('setAsRingtone', {
        'trackId': trackId,
      });
      return (
        ok: res?['ok'] as bool? ?? false,
        needsPermission: res?['needsPermission'] as bool? ?? false,
      );
    } catch (_) {
      return (ok: false, needsPermission: false);
    }
  }

  Future<bool> openSystemEqualizer(int? audioSessionId) async {
    try {
      return (await _channel.invokeMethod<bool>('openSystemEqualizer', {
            'audioSessionId': audioSessionId ?? 0,
          })) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isIgnoringBatteryOptimizations() async {
    try {
      return (await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations')) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestIgnoreBatteryOptimizations() async {
    try {
      return (await _channel.invokeMethod<bool>('requestIgnoreBatteryOptimizations')) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> triggerMediaScan(List<String> paths) async {
    try {
      return (await _channel.invokeMethod<bool>('triggerMediaScan', {'paths': paths})) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<int> getAndroidSdkVersion() async {
    try {
      return (await _channel.invokeMethod<int>('getAndroidSdkVersion')) ?? 30;
    } catch (_) {
      return 30;
    }
  }
}
