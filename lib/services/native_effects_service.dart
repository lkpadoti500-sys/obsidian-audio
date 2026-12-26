import 'package:flutter/services.dart';

import '../core/constants/app_constants.dart';
import '../models/audio_effects_state.dart';

class NativeEffectsService {
  static const MethodChannel _channel = MethodChannel(AppConstants.audioEffectsChannel);

  Future<AudioEffectsState?> attachSession(int audioSessionId) async {
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>('attachSession', {
        'audioSessionId': audioSessionId,
      });
      if (res == null) return null;
      return AudioEffectsState.fromNativeMap(res);
    } catch (_) {
      return null;
    }
  }

  Future<AudioEffectsState?> getState() async {
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>('getState');
      if (res == null) return null;
      return AudioEffectsState.fromNativeMap(res);
    } catch (_) {
      return null;
    }
  }

  Future<AudioEffectsState?> setEqualizerEnabled(bool enabled) async {
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>('setEqualizerEnabled', {
        'enabled': enabled,
      });
      if (res == null) return null;
      return AudioEffectsState.fromNativeMap(res);
    } catch (_) {
      return null;
    }
  }

  Future<void> setBandLevel(int band, int levelMb) async {
    try {
      await _channel.invokeMethod('setBandLevel', {
        'band': band,
        'levelMb': levelMb,
      });
    } catch (_) {}
  }

  Future<void> setAllBandLevels(List<int> levelsMb) async {
    try {
      await _channel.invokeMethod('setAllBandLevels', {
        'levelsMb': levelsMb,
      });
    } catch (_) {}
  }

  Future<AudioEffectsState?> usePreset(int presetIndex) async {
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>('usePreset', {
        'presetIndex': presetIndex,
      });
      if (res == null) return null;
      return AudioEffectsState.fromNativeMap(res);
    } catch (_) {
      return null;
    }
  }

  Future<void> setBassBoost({required bool enabled, required int strength}) async {
    try {
      await _channel.invokeMethod('setBassBoost', {
        'enabled': enabled,
        'strength': strength,
      });
    } catch (_) {}
  }

  Future<void> setVirtualizer({required bool enabled, required int strength}) async {
    try {
      await _channel.invokeMethod('setVirtualizer', {
        'enabled': enabled,
        'strength': strength,
      });
    } catch (_) {}
  }

  Future<void> setReverb(int preset) async {
    try {
      await _channel.invokeMethod('setReverb', {'preset': preset});
    } catch (_) {}
  }

  Future<void> setLoudnessEnhancer({required bool enabled, required int gainMb}) async {
    try {
      await _channel.invokeMethod('setLoudnessEnhancer', {
        'enabled': enabled,
        'gainMb': gainMb,
      });
    } catch (_) {}
  }

  Future<AudioEffectsState?> resetAll() async {
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>('resetAll');
      if (res == null) return null;
      return AudioEffectsState.fromNativeMap(res);
    } catch (_) {
      return null;
    }
  }
}
