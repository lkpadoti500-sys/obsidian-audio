enum TrackSortField {
  title,
  artist,
  album,
  duration,
  dateAdded,
  year,
  playCount,
  fileSize,
}

extension TrackSortLabel on TrackSortField {
  String get label {
    switch (this) {
      case TrackSortField.title:
        return 'Title';
      case TrackSortField.artist:
        return 'Artist';
      case TrackSortField.album:
        return 'Album';
      case TrackSortField.duration:
        return 'Duration';
      case TrackSortField.dateAdded:
        return 'Date Added';
      case TrackSortField.year:
        return 'Year';
      case TrackSortField.playCount:
        return 'Play Count';
      case TrackSortField.fileSize:
        return 'File Size';
    }
  }
}

enum AudioFocusBehavior { pause, duck, ignore }

extension AudioFocusBehaviorLabel on AudioFocusBehavior {
  String get label {
    switch (this) {
      case AudioFocusBehavior.pause:
        return 'Pause during other audio';
      case AudioFocusBehavior.duck:
        return 'Lower volume briefly (duck)';
      case AudioFocusBehavior.ignore:
        return 'Continue playing';
    }
  }
}

/// Stylish album-art visualizer modes.
enum VisualizerStyle {
  frame,        // Bars hugging all 4 sides of the rounded-square album cover
  radial,       // 360° radiating halo spectrum bars around circular/rounded art
  circularWave, // Smooth fluid neon bezier orbit wave ring around cover
  particles,    // Glowing radial dots + expanding bass pulse rings
  mirror,       // Dual mirrored vertical equalizer wings on left & right sides
  waveBottom,   // Classic glossy spectrum bars + peak caps + reflection below
  oscilloscope, // Flowing live neon waveform ribbon across & beside cover
  off,          // Minimal cover with no visualizer
}

extension VisualizerStyleMeta on VisualizerStyle {
  String get label {
    switch (this) {
      case VisualizerStyle.frame:
        return '4-Side Frame';
      case VisualizerStyle.radial:
        return 'Radial Halo';
      case VisualizerStyle.circularWave:
        return 'Orbit Wave';
      case VisualizerStyle.particles:
        return 'Pulse Sparks';
      case VisualizerStyle.mirror:
        return 'Side Wings';
      case VisualizerStyle.waveBottom:
        return 'Classic Bars';
      case VisualizerStyle.oscilloscope:
        return 'Live Wave';
      case VisualizerStyle.off:
        return 'Off';
    }
  }

  String get subtitle {
    switch (this) {
      case VisualizerStyle.frame:
        return 'Bars hug every side of album art';
      case VisualizerStyle.radial:
        return '360° glowing halo around cover';
      case VisualizerStyle.circularWave:
        return 'Fluid neon ring reacting to sound';
      case VisualizerStyle.particles:
        return 'Orbiting spark dots & bass rings';
      case VisualizerStyle.mirror:
        return 'Mirrored bars on left & right sides';
      case VisualizerStyle.waveBottom:
        return 'Peak caps & mirror reflection';
      case VisualizerStyle.oscilloscope:
        return 'Continuous glowing audio ribbon';
      case VisualizerStyle.off:
        return 'Clean minimal album cover';
    }
  }

  bool get isCircularArtwork =>
      this == VisualizerStyle.radial ||
      this == VisualizerStyle.circularWave ||
      this == VisualizerStyle.particles;
}

/// Color gradient themes for all visualizers.
enum VisualizerColorTheme {
  accent,
  neonCyber,
  sunsetFire,
  aurora,
  ice,
  rainbow,
}

extension VisualizerColorThemeMeta on VisualizerColorTheme {
  String get label {
    switch (this) {
      case VisualizerColorTheme.accent:
        return 'App Accent';
      case VisualizerColorTheme.neonCyber:
        return 'Neon Cyber';
      case VisualizerColorTheme.sunsetFire:
        return 'Sunset Fire';
      case VisualizerColorTheme.aurora:
        return 'Aurora';
      case VisualizerColorTheme.ice:
        return 'Arctic Ice';
      case VisualizerColorTheme.rainbow:
        return 'Rainbow';
    }
  }
}

class AppSettings {
  // Appearance
  final String accentPresetId;
  final bool dynamicArtworkAccent;
  final bool showRemainingTime;
  final bool compactTrackRows;
  final bool showQualityBadges;
  final double lyricsFontSize;

  // Audio & Playback
  final AudioFocusBehavior audioFocusBehavior;
  final bool pauseOnHeadsetDisconnect;
  final bool resumeOnStartup;
  final bool gaplessPlayback;
  final bool skipSilence;
  final bool smoothFadePlayPause;
  final bool sleepTimerFadeOut;
  final int sleepTimerFadeSeconds;

  // Library & Scanner
  final int minTrackDurationSec;
  final int minTrackSizeKb;
  final List<String> excludedFolders;
  final TrackSortField trackSortField;
  final bool trackSortAscending;

  // Visualizer
  final bool liveFftVisualizerEnabled;
  final VisualizerStyle visualizerStyle;
  final VisualizerColorTheme visualizerColorTheme;
  final double visualizerSensitivity; // 0.5 .. 2.0
  final bool visualizerGlow;
  final bool rotateAlbumArt;

  // Lyrics
  final int defaultLyricsOffsetMs;

  const AppSettings({
    this.accentPresetId = 'cyan',
    this.dynamicArtworkAccent = true,
    this.showRemainingTime = false,
    this.compactTrackRows = false,
    this.showQualityBadges = true,
    this.lyricsFontSize = 20.0,
    this.audioFocusBehavior = AudioFocusBehavior.pause,
    this.pauseOnHeadsetDisconnect = true,
    this.resumeOnStartup = false,
    this.gaplessPlayback = true,
    this.skipSilence = false,
    this.smoothFadePlayPause = true,
    this.sleepTimerFadeOut = true,
    this.sleepTimerFadeSeconds = 15,
    this.minTrackDurationSec = 15,
    this.minTrackSizeKb = 0,
    this.excludedFolders = const [],
    this.trackSortField = TrackSortField.title,
    this.trackSortAscending = true,
    this.liveFftVisualizerEnabled = true,
    this.visualizerStyle = VisualizerStyle.frame,
    this.visualizerColorTheme = VisualizerColorTheme.neonCyber,
    this.visualizerSensitivity = 1.25,
    this.visualizerGlow = true,
    this.rotateAlbumArt = true,
    this.defaultLyricsOffsetMs = 0,
  });

  AppSettings copyWith({
    String? accentPresetId,
    bool? dynamicArtworkAccent,
    bool? showRemainingTime,
    bool? compactTrackRows,
    bool? showQualityBadges,
    double? lyricsFontSize,
    AudioFocusBehavior? audioFocusBehavior,
    bool? pauseOnHeadsetDisconnect,
    bool? resumeOnStartup,
    bool? gaplessPlayback,
    bool? skipSilence,
    bool? smoothFadePlayPause,
    bool? sleepTimerFadeOut,
    int? sleepTimerFadeSeconds,
    int? minTrackDurationSec,
    int? minTrackSizeKb,
    List<String>? excludedFolders,
    TrackSortField? trackSortField,
    bool? trackSortAscending,
    bool? liveFftVisualizerEnabled,
    VisualizerStyle? visualizerStyle,
    VisualizerColorTheme? visualizerColorTheme,
    double? visualizerSensitivity,
    bool? visualizerGlow,
    bool? rotateAlbumArt,
    int? defaultLyricsOffsetMs,
  }) {
    return AppSettings(
      accentPresetId: accentPresetId ?? this.accentPresetId,
      dynamicArtworkAccent: dynamicArtworkAccent ?? this.dynamicArtworkAccent,
      showRemainingTime: showRemainingTime ?? this.showRemainingTime,
      compactTrackRows: compactTrackRows ?? this.compactTrackRows,
      showQualityBadges: showQualityBadges ?? this.showQualityBadges,
      lyricsFontSize: lyricsFontSize ?? this.lyricsFontSize,
      audioFocusBehavior: audioFocusBehavior ?? this.audioFocusBehavior,
      pauseOnHeadsetDisconnect:
          pauseOnHeadsetDisconnect ?? this.pauseOnHeadsetDisconnect,
      resumeOnStartup: resumeOnStartup ?? this.resumeOnStartup,
      gaplessPlayback: gaplessPlayback ?? this.gaplessPlayback,
      skipSilence: skipSilence ?? this.skipSilence,
      smoothFadePlayPause: smoothFadePlayPause ?? this.smoothFadePlayPause,
      sleepTimerFadeOut: sleepTimerFadeOut ?? this.sleepTimerFadeOut,
      sleepTimerFadeSeconds: sleepTimerFadeSeconds ?? this.sleepTimerFadeSeconds,
      minTrackDurationSec: minTrackDurationSec ?? this.minTrackDurationSec,
      minTrackSizeKb: minTrackSizeKb ?? this.minTrackSizeKb,
      excludedFolders: excludedFolders ?? this.excludedFolders,
      trackSortField: trackSortField ?? this.trackSortField,
      trackSortAscending: trackSortAscending ?? this.trackSortAscending,
      liveFftVisualizerEnabled:
          liveFftVisualizerEnabled ?? this.liveFftVisualizerEnabled,
      visualizerStyle: visualizerStyle ?? this.visualizerStyle,
      visualizerColorTheme: visualizerColorTheme ?? this.visualizerColorTheme,
      visualizerSensitivity: visualizerSensitivity ?? this.visualizerSensitivity,
      visualizerGlow: visualizerGlow ?? this.visualizerGlow,
      rotateAlbumArt: rotateAlbumArt ?? this.rotateAlbumArt,
      defaultLyricsOffsetMs: defaultLyricsOffsetMs ?? this.defaultLyricsOffsetMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'accentPresetId': accentPresetId,
        'dynamicArtworkAccent': dynamicArtworkAccent,
        'showRemainingTime': showRemainingTime,
        'compactTrackRows': compactTrackRows,
        'showQualityBadges': showQualityBadges,
        'lyricsFontSize': lyricsFontSize,
        'audioFocusBehavior': audioFocusBehavior.index,
        'pauseOnHeadsetDisconnect': pauseOnHeadsetDisconnect,
        'resumeOnStartup': resumeOnStartup,
        'gaplessPlayback': gaplessPlayback,
        'skipSilence': skipSilence,
        'smoothFadePlayPause': smoothFadePlayPause,
        'sleepTimerFadeOut': sleepTimerFadeOut,
        'sleepTimerFadeSeconds': sleepTimerFadeSeconds,
        'minTrackDurationSec': minTrackDurationSec,
        'minTrackSizeKb': minTrackSizeKb,
        'excludedFolders': excludedFolders,
        'trackSortField': trackSortField.index,
        'trackSortAscending': trackSortAscending,
        'liveFftVisualizerEnabled': liveFftVisualizerEnabled,
        'visualizerStyle': visualizerStyle.index,
        'visualizerColorTheme': visualizerColorTheme.index,
        'visualizerSensitivity': visualizerSensitivity,
        'visualizerGlow': visualizerGlow,
        'rotateAlbumArt': rotateAlbumArt,
        'defaultLyricsOffsetMs': defaultLyricsOffsetMs,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final focusIdx = (json['audioFocusBehavior'] as int?) ?? 0;
    final sortIdx = (json['trackSortField'] as int?) ?? 0;
    final vizStyleIdx = (json['visualizerStyle'] as int?) ?? 0;
    final vizColorIdx = (json['visualizerColorTheme'] as int?) ?? 1;
    return AppSettings(
      accentPresetId: json['accentPresetId'] as String? ?? 'cyan',
      dynamicArtworkAccent: json['dynamicArtworkAccent'] as bool? ?? true,
      showRemainingTime: json['showRemainingTime'] as bool? ?? false,
      compactTrackRows: json['compactTrackRows'] as bool? ?? false,
      showQualityBadges: json['showQualityBadges'] as bool? ?? true,
      lyricsFontSize: (json['lyricsFontSize'] as num?)?.toDouble() ?? 20.0,
      audioFocusBehavior: AudioFocusBehavior
          .values[focusIdx.clamp(0, AudioFocusBehavior.values.length - 1)],
      pauseOnHeadsetDisconnect: json['pauseOnHeadsetDisconnect'] as bool? ?? true,
      resumeOnStartup: json['resumeOnStartup'] as bool? ?? false,
      gaplessPlayback: json['gaplessPlayback'] as bool? ?? true,
      skipSilence: json['skipSilence'] as bool? ?? false,
      smoothFadePlayPause: json['smoothFadePlayPause'] as bool? ?? true,
      sleepTimerFadeOut: json['sleepTimerFadeOut'] as bool? ?? true,
      sleepTimerFadeSeconds: (json['sleepTimerFadeSeconds'] as int?) ?? 15,
      minTrackDurationSec: (json['minTrackDurationSec'] as int?) ?? 15,
      minTrackSizeKb: (json['minTrackSizeKb'] as int?) ?? 0,
      excludedFolders: (json['excludedFolders'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      trackSortField:
          TrackSortField.values[sortIdx.clamp(0, TrackSortField.values.length - 1)],
      trackSortAscending: json['trackSortAscending'] as bool? ?? true,
      liveFftVisualizerEnabled: json['liveFftVisualizerEnabled'] as bool? ?? true,
      visualizerStyle: VisualizerStyle
          .values[vizStyleIdx.clamp(0, VisualizerStyle.values.length - 1)],
      visualizerColorTheme: VisualizerColorTheme
          .values[vizColorIdx.clamp(0, VisualizerColorTheme.values.length - 1)],
      visualizerSensitivity:
          ((json['visualizerSensitivity'] as num?)?.toDouble() ?? 1.25).clamp(0.5, 2.0),
      visualizerGlow: json['visualizerGlow'] as bool? ?? true,
      rotateAlbumArt: json['rotateAlbumArt'] as bool? ?? true,
      defaultLyricsOffsetMs: (json['defaultLyricsOffsetMs'] as int?) ?? 0,
    );
  }
}
