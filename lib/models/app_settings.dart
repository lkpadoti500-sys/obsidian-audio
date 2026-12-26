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
    this.liveFftVisualizerEnabled = false,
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
        'defaultLyricsOffsetMs': defaultLyricsOffsetMs,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final focusIdx = (json['audioFocusBehavior'] as int?) ?? 0;
    final sortIdx = (json['trackSortField'] as int?) ?? 0;
    return AppSettings(
      accentPresetId: json['accentPresetId'] as String? ?? 'cyan',
      dynamicArtworkAccent: json['dynamicArtworkAccent'] as bool? ?? true,
      showRemainingTime: json['showRemainingTime'] as bool? ?? false,
      compactTrackRows: json['compactTrackRows'] as bool? ?? false,
      showQualityBadges: json['showQualityBadges'] as bool? ?? true,
      lyricsFontSize: (json['lyricsFontSize'] as num?)?.toDouble() ?? 20.0,
      audioFocusBehavior:
          AudioFocusBehavior.values[focusIdx.clamp(0, AudioFocusBehavior.values.length - 1)],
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
      liveFftVisualizerEnabled: json['liveFftVisualizerEnabled'] as bool? ?? false,
      defaultLyricsOffsetMs: (json['defaultLyricsOffsetMs'] as int?) ?? 0,
    );
  }
}
