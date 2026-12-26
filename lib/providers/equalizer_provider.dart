import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../models/audio_effects_state.dart';
import '../services/database_service.dart';
import '../services/native_effects_service.dart';

class EqualizerProvider extends ChangeNotifier {
  final NativeEffectsService _effects;
  final DatabaseService _db;
  static const _uuid = Uuid();

  EqualizerProvider(this._effects, this._db);

  AudioEffectsState _state = const AudioEffectsState();
  List<CustomEqPreset> _customPresets = [];
  StreamSubscription<int?>? _sessionSub;
  int _lastSessionId = 0;

  AudioEffectsState get state => _state;
  List<CustomEqPreset> get customPresets => _customPresets;

  void initialize(Stream<int?> audioSessionIdStream) {
    _loadSaved();
    _sessionSub = audioSessionIdStream.listen((sessionId) {
      if (sessionId != null && sessionId > 0 && sessionId != _lastSessionId) {
        _lastSessionId = sessionId;
        _attachAndReapply(sessionId);
      }
    });
  }

  Future<void> _loadSaved() async {
    _customPresets = await _db.loadCustomEqPresets();
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(AppConstants.prefEffectsStateKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final json = jsonDecode(raw) as Map<String, dynamic>;
        final levels = (json['bandLevelsMb'] as List<dynamic>? ?? [])
            .map((e) => (e as num).toInt())
            .toList();
        _state = _state.copyWith(
          eqEnabled: json['eqEnabled'] as bool? ?? false,
          activePresetName: json['activePresetName'] as String?,
          bassEnabled: json['bassEnabled'] as bool? ?? false,
          bassStrength: json['bassStrength'] as int? ?? 0,
          virtualizerEnabled: json['virtualizerEnabled'] as bool? ?? false,
          virtualizerStrength: json['virtualizerStrength'] as int? ?? 0,
          reverbPreset: json['reverbPreset'] as int? ?? 0,
          loudnessEnabled: json['loudnessEnabled'] as bool? ?? false,
          loudnessGainMb: json['loudnessGainMb'] as int? ?? 0,
          bands: levels.isEmpty
              ? const []
              : List.generate(
                  levels.length,
                  (i) => EqBand(index: i, centerFreqHz: 0, levelMb: levels[i]),
                ),
        );
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      AppConstants.prefEffectsStateKey,
      jsonEncode({
        'eqEnabled': _state.eqEnabled,
        'activePresetName': _state.activePresetName,
        'bandLevelsMb': _state.bands.map((b) => b.levelMb).toList(),
        'bassEnabled': _state.bassEnabled,
        'bassStrength': _state.bassStrength,
        'virtualizerEnabled': _state.virtualizerEnabled,
        'virtualizerStrength': _state.virtualizerStrength,
        'reverbPreset': _state.reverbPreset,
        'loudnessEnabled': _state.loudnessEnabled,
        'loudnessGainMb': _state.loudnessGainMb,
      }),
    );
  }

  Future<void> _attachAndReapply(int sessionId) async {
    final prev = _state;
    final nativeState = await _effects.attachSession(sessionId);
    if (nativeState == null) return;

    _state = nativeState.copyWith(activePresetName: prev.activePresetName);

    // Reapply persisted settings onto the fresh native audio session
    await _effects.setEqualizerEnabled(prev.eqEnabled);
    if (prev.bands.isNotEmpty && prev.bands.length == nativeState.bands.length) {
      await _effects.setAllBandLevels(prev.bands.map((b) => b.levelMb).toList());
    }
    await _effects.setBassBoost(enabled: prev.bassEnabled, strength: prev.bassStrength);
    await _effects.setVirtualizer(
      enabled: prev.virtualizerEnabled,
      strength: prev.virtualizerStrength,
    );
    await _effects.setReverb(prev.reverbPreset);
    await _effects.setLoudnessEnhancer(
      enabled: prev.loudnessEnabled,
      gainMb: prev.loudnessGainMb,
    );

    final synced = await _effects.getState();
    if (synced != null) {
      _state = synced.copyWith(activePresetName: prev.activePresetName);
    }
    notifyListeners();
  }

  Future<void> refresh(int? sessionId) async {
    if (sessionId != null && sessionId > 0) {
      _lastSessionId = sessionId;
      await _attachAndReapply(sessionId);
    } else {
      final st = await _effects.getState();
      if (st != null) {
        _state = st.copyWith(activePresetName: _state.activePresetName);
        notifyListeners();
      }
    }
  }

  Future<void> setEqEnabled(bool enabled) async {
    _state = _state.copyWith(eqEnabled: enabled);
    notifyListeners();
    await _effects.setEqualizerEnabled(enabled);
    await _persist();
  }

  Future<void> setBandLevel(int index, int levelMb) async {
    final clamped = levelMb.clamp(_state.minLevelMb, _state.maxLevelMb);
    final updatedBands = List<EqBand>.from(_state.bands);
    if (index >= 0 && index < updatedBands.length) {
      updatedBands[index] = updatedBands[index].copyWith(levelMb: clamped);
    }
    _state = _state.copyWith(bands: updatedBands, clearPreset: true);
    notifyListeners();
    await _effects.setBandLevel(index, clamped);
    await _persist();
  }

  Future<void> useDevicePreset(int presetIndex) async {
    final name = (presetIndex >= 0 && presetIndex < _state.devicePresets.length)
        ? _state.devicePresets[presetIndex]
        : null;
    final updated = await _effects.usePreset(presetIndex);
    if (updated != null) {
      _state = updated.copyWith(
        eqEnabled: true,
        activePresetName: name,
      );
      await _effects.setEqualizerEnabled(true);
      notifyListeners();
      await _persist();
    }
  }

  Future<void> useCustomPreset(CustomEqPreset preset) async {
    final updatedBands = <EqBand>[];
    for (int i = 0; i < _state.bands.length; i++) {
      final lvl = i < preset.bandLevelsMb.length ? preset.bandLevelsMb[i] : 0;
      updatedBands.add(_state.bands[i].copyWith(
        levelMb: lvl.clamp(_state.minLevelMb, _state.maxLevelMb),
      ));
    }
    _state = _state.copyWith(
      eqEnabled: true,
      bands: updatedBands,
      activePresetName: preset.name,
    );
    notifyListeners();
    await _effects.setEqualizerEnabled(true);
    await _effects.setAllBandLevels(updatedBands.map((b) => b.levelMb).toList());
    await _persist();
  }

  Future<CustomEqPreset> saveCurrentAsCustomPreset(String name) async {
    final preset = CustomEqPreset(
      id: _uuid.v4(),
      name: name.trim(),
      bandLevelsMb: _state.bands.map((b) => b.levelMb).toList(),
    );
    await _db.saveCustomEqPreset(preset);
    _customPresets = await _db.loadCustomEqPresets();
    _state = _state.copyWith(activePresetName: preset.name);
    notifyListeners();
    await _persist();
    return preset;
  }

  Future<void> deleteCustomPreset(String id) async {
    final removed = _customPresets.where((p) => p.id == id).firstOrNull;
    await _db.deleteCustomEqPreset(id);
    _customPresets = await _db.loadCustomEqPresets();
    if (removed != null && _state.activePresetName == removed.name) {
      _state = _state.copyWith(clearPreset: true);
    }
    notifyListeners();
    await _persist();
  }

  Future<void> setBassBoost({bool? enabled, int? strength}) async {
    final nextEnabled = enabled ?? _state.bassEnabled;
    final nextStrength = (strength ?? _state.bassStrength).clamp(0, 1000);
    _state = _state.copyWith(bassEnabled: nextEnabled, bassStrength: nextStrength);
    notifyListeners();
    await _effects.setBassBoost(enabled: nextEnabled, strength: nextStrength);
    await _persist();
  }

  Future<void> setVirtualizer({bool? enabled, int? strength}) async {
    final nextEnabled = enabled ?? _state.virtualizerEnabled;
    final nextStrength = (strength ?? _state.virtualizerStrength).clamp(0, 1000);
    _state = _state.copyWith(
      virtualizerEnabled: nextEnabled,
      virtualizerStrength: nextStrength,
    );
    notifyListeners();
    await _effects.setVirtualizer(enabled: nextEnabled, strength: nextStrength);
    await _persist();
  }

  Future<void> setReverbPreset(int preset) async {
    final clamped = preset.clamp(0, 6);
    _state = _state.copyWith(reverbPreset: clamped);
    notifyListeners();
    await _effects.setReverb(clamped);
    await _persist();
  }

  Future<void> setLoudness({bool? enabled, int? gainMb}) async {
    final nextEnabled = enabled ?? _state.loudnessEnabled;
    final nextGain = (gainMb ?? _state.loudnessGainMb).clamp(0, 1500);
    _state = _state.copyWith(loudnessEnabled: nextEnabled, loudnessGainMb: nextGain);
    notifyListeners();
    await _effects.setLoudnessEnhancer(enabled: nextEnabled, gainMb: nextGain);
    await _persist();
  }

  Future<void> resetAll() async {
    final reset = await _effects.resetAll();
    if (reset != null) {
      _state = reset.copyWith(clearPreset: true);
    } else {
      _state = _state.copyWith(
        eqEnabled: false,
        bands: _state.bands.map((b) => b.copyWith(levelMb: 0)).toList(),
        bassEnabled: false,
        bassStrength: 0,
        virtualizerEnabled: false,
        virtualizerStrength: 0,
        reverbPreset: 0,
        loudnessEnabled: false,
        loudnessGainMb: 0,
        clearPreset: true,
      );
    }
    notifyListeners();
    await _persist();
  }

  @override
  void dispose() {
    _sessionSub?.cancel();
    super.dispose();
  }
}
