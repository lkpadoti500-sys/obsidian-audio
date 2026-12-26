class EqBand {
  final int index;
  final int centerFreqHz;
  final int levelMb; // millibels (-1500 to +1500 typically)

  const EqBand({
    required this.index,
    required this.centerFreqHz,
    required this.levelMb,
  });

  double get levelDb => levelMb / 100.0;

  EqBand copyWith({int? levelMb}) => EqBand(
        index: index,
        centerFreqHz: centerFreqHz,
        levelMb: levelMb ?? this.levelMb,
      );
}

class CustomEqPreset {
  final String id;
  final String name;
  final List<int> bandLevelsMb;

  const CustomEqPreset({
    required this.id,
    required this.name,
    required this.bandLevelsMb,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'bandLevelsMb': bandLevelsMb,
      };

  factory CustomEqPreset.fromJson(Map<String, dynamic> json) => CustomEqPreset(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? 'Custom',
        bandLevelsMb: (json['bandLevelsMb'] as List<dynamic>? ?? [])
            .map((e) => (e as num).toInt())
            .toList(),
      );
}

class ReverbPresetOption {
  final int id;
  final String label;

  const ReverbPresetOption(this.id, this.label);

  static const List<ReverbPresetOption> options = [
    ReverbPresetOption(0, 'Off'),
    ReverbPresetOption(1, 'Small Room'),
    ReverbPresetOption(2, 'Medium Room'),
    ReverbPresetOption(3, 'Large Room'),
    ReverbPresetOption(4, 'Medium Hall'),
    ReverbPresetOption(5, 'Large Hall'),
    ReverbPresetOption(6, 'Plate'),
  ];
}

class AudioEffectsState {
  final int audioSessionId;
  final bool eqSupported;
  final bool eqEnabled;
  final int minLevelMb;
  final int maxLevelMb;
  final List<EqBand> bands;
  final List<String> devicePresets;
  final String? activePresetName;
  final bool bassSupported;
  final bool bassEnabled;
  final int bassStrength; // 0..1000
  final bool virtualizerSupported;
  final bool virtualizerEnabled;
  final int virtualizerStrength; // 0..1000
  final bool reverbSupported;
  final int reverbPreset; // 0..6
  final bool loudnessSupported;
  final bool loudnessEnabled;
  final int loudnessGainMb; // 0..1500

  const AudioEffectsState({
    this.audioSessionId = 0,
    this.eqSupported = false,
    this.eqEnabled = false,
    this.minLevelMb = -1500,
    this.maxLevelMb = 1500,
    this.bands = const [],
    this.devicePresets = const [],
    this.activePresetName,
    this.bassSupported = false,
    this.bassEnabled = false,
    this.bassStrength = 0,
    this.virtualizerSupported = false,
    this.virtualizerEnabled = false,
    this.virtualizerStrength = 0,
    this.reverbSupported = false,
    this.reverbPreset = 0,
    this.loudnessSupported = false,
    this.loudnessEnabled = false,
    this.loudnessGainMb = 0,
  });

  factory AudioEffectsState.fromNativeMap(
    Map<dynamic, dynamic> map, {
    String? activePresetName,
  }) {
    final rawBands = (map['bands'] as List<dynamic>? ?? [])
        .map((e) => e as Map<dynamic, dynamic>)
        .map((b) => EqBand(
              index: (b['index'] as num?)?.toInt() ?? 0,
              centerFreqHz: (b['centerFreqHz'] as num?)?.toInt() ?? 0,
              levelMb: (b['levelMb'] as num?)?.toInt() ?? 0,
            ))
        .toList();
    final presets = (map['presets'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList();
    return AudioEffectsState(
      audioSessionId: (map['audioSessionId'] as num?)?.toInt() ?? 0,
      eqSupported: map['eqSupported'] as bool? ?? false,
      eqEnabled: map['eqEnabled'] as bool? ?? false,
      minLevelMb: (map['minLevelMb'] as num?)?.toInt() ?? -1500,
      maxLevelMb: (map['maxLevelMb'] as num?)?.toInt() ?? 1500,
      bands: rawBands,
      devicePresets: presets,
      activePresetName: activePresetName,
      bassSupported: map['bassSupported'] as bool? ?? false,
      bassEnabled: map['bassEnabled'] as bool? ?? false,
      bassStrength: (map['bassStrength'] as num?)?.toInt() ?? 0,
      virtualizerSupported: map['virtualizerSupported'] as bool? ?? false,
      virtualizerEnabled: map['virtualizerEnabled'] as bool? ?? false,
      virtualizerStrength: (map['virtualizerStrength'] as num?)?.toInt() ?? 0,
      reverbSupported: map['reverbSupported'] as bool? ?? false,
      reverbPreset: (map['reverbPreset'] as num?)?.toInt() ?? 0,
      loudnessSupported: map['loudnessSupported'] as bool? ?? false,
      loudnessEnabled: map['loudnessEnabled'] as bool? ?? false,
      loudnessGainMb: (map['loudnessGainMb'] as num?)?.toInt() ?? 0,
    );
  }

  AudioEffectsState copyWith({
    bool? eqEnabled,
    List<EqBand>? bands,
    String? activePresetName,
    bool clearPreset = false,
    bool? bassEnabled,
    int? bassStrength,
    bool? virtualizerEnabled,
    int? virtualizerStrength,
    int? reverbPreset,
    bool? loudnessEnabled,
    int? loudnessGainMb,
  }) {
    return AudioEffectsState(
      audioSessionId: audioSessionId,
      eqSupported: eqSupported,
      eqEnabled: eqEnabled ?? this.eqEnabled,
      minLevelMb: minLevelMb,
      maxLevelMb: maxLevelMb,
      bands: bands ?? this.bands,
      devicePresets: devicePresets,
      activePresetName: clearPreset ? null : (activePresetName ?? this.activePresetName),
      bassSupported: bassSupported,
      bassEnabled: bassEnabled ?? this.bassEnabled,
      bassStrength: bassStrength ?? this.bassStrength,
      virtualizerSupported: virtualizerSupported,
      virtualizerEnabled: virtualizerEnabled ?? this.virtualizerEnabled,
      virtualizerStrength: virtualizerStrength ?? this.virtualizerStrength,
      reverbSupported: reverbSupported,
      reverbPreset: reverbPreset ?? this.reverbPreset,
      loudnessSupported: loudnessSupported,
      loudnessEnabled: loudnessEnabled ?? this.loudnessEnabled,
      loudnessGainMb: loudnessGainMb ?? this.loudnessGainMb,
    );
  }
}
