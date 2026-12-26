enum LyricsSource {
  none,
  userCustom,
  sidecarLrc,
  embeddedTag,
  sidecarTxt,
}

extension LyricsSourceLabel on LyricsSource {
  String get displayLabel {
    switch (this) {
      case LyricsSource.userCustom:
        return 'Saved Lyrics';
      case LyricsSource.sidecarLrc:
        return 'Local .LRC File';
      case LyricsSource.embeddedTag:
        return 'Embedded Audio Tag';
      case LyricsSource.sidecarTxt:
        return 'Local .TXT File';
      case LyricsSource.none:
        return 'None';
    }
  }
}

class LyricLine {
  final Duration? timestamp;
  final String text;

  const LyricLine({required this.timestamp, required this.text});
}

class LyricsDocument {
  final int trackId;
  final List<LyricLine> lines;
  final bool isSynced;
  final LyricsSource source;
  final String? sourcePath;
  final String rawText;
  final int offsetMs;
  final String? titleMeta;
  final String? artistMeta;

  const LyricsDocument({
    required this.trackId,
    required this.lines,
    required this.isSynced,
    required this.source,
    this.sourcePath,
    required this.rawText,
    this.offsetMs = 0,
    this.titleMeta,
    this.artistMeta,
  });

  bool get isEmpty => lines.isEmpty;

  LyricsDocument copyWith({int? offsetMs}) {
    return LyricsDocument(
      trackId: trackId,
      lines: lines,
      isSynced: isSynced,
      source: source,
      sourcePath: sourcePath,
      rawText: rawText,
      offsetMs: offsetMs ?? this.offsetMs,
      titleMeta: titleMeta,
      artistMeta: artistMeta,
    );
  }
}
