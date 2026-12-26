import '../../models/lyrics.dart';
import 'formatters.dart';

/// Full-featured pure-Dart LRC synced lyrics parser and serializer.
///
/// Supports:
///  - `[mm:ss.xx]`, `[mm:ss.xxx]`, and `[mm:ss]` timestamps
///  - Multiple timestamps on a single line (e.g. `[00:12.00][01:02.00]Chorus`)
///  - Global `[offset:+/-ms]` tag
///  - Metadata tags (`[ti:]`, `[ar:]`, `[al:]`, `[by:]`)
///  - Plain unsynced lyrics fallback
class LrcParser {
  LrcParser._();

  static final RegExp _timestampRegex = RegExp(r'\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]');
  static final RegExp _metaRegex = RegExp(r'^\[(ar|ti|al|by|offset|re|ve|length):([^\]]*)\]$', caseSensitive: false);

  static bool isSyncedContent(String raw) {
    return _timestampRegex.hasMatch(raw);
  }

  static LyricsDocument parse(
    String raw, {
    required int trackId,
    required LyricsSource source,
    String? sourcePath,
    int extraOffsetMs = 0,
  }) {
    final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final rawLines = normalized.split('\n');

    final List<LyricLine> syncedLines = [];
    final List<LyricLine> plainLines = [];
    int embeddedOffsetMs = 0;
    String? titleMeta;
    String? artistMeta;

    for (final rawLine in rawLines) {
      final line = rawLine.trim();
      if (line.isEmpty) {
        if (!isSyncedContent(normalized)) {
          plainLines.add(const LyricLine(timestamp: null, text: ''));
        }
        continue;
      }

      final metaMatch = _metaRegex.firstMatch(line);
      if (metaMatch != null && _timestampRegex.firstMatch(line) == null) {
        final key = metaMatch.group(1)!.toLowerCase();
        final value = metaMatch.group(2)!.trim();
        if (key == 'offset') {
          embeddedOffsetMs = int.tryParse(value) ?? 0;
        } else if (key == 'ti') {
          titleMeta = value;
        } else if (key == 'ar') {
          artistMeta = value;
        }
        continue;
      }

      final matches = _timestampRegex.allMatches(line).toList();
      if (matches.isNotEmpty) {
        final text = line.replaceAll(_timestampRegex, '').trim();
        for (final match in matches) {
          final minutes = int.parse(match.group(1)!);
          final seconds = int.parse(match.group(2)!);
          final fracStr = match.group(3);
          int ms = 0;
          if (fracStr != null) {
            if (fracStr.length == 1) {
              ms = int.parse(fracStr) * 100;
            } else if (fracStr.length == 2) {
              ms = int.parse(fracStr) * 10;
            } else {
              ms = int.parse(fracStr.substring(0, 3));
            }
          }
          final duration = Duration(
            minutes: minutes,
            seconds: seconds,
            milliseconds: ms,
          );
          syncedLines.add(LyricLine(timestamp: duration, text: text));
        }
      } else {
        plainLines.add(LyricLine(timestamp: null, text: line));
      }
    }

    if (syncedLines.isNotEmpty) {
      syncedLines.sort((a, b) => (a.timestamp ?? Duration.zero).compareTo(b.timestamp ?? Duration.zero));
      return LyricsDocument(
        trackId: trackId,
        lines: syncedLines,
        isSynced: true,
        source: source,
        sourcePath: sourcePath,
        rawText: raw,
        offsetMs: embeddedOffsetMs + extraOffsetMs,
        titleMeta: titleMeta,
        artistMeta: artistMeta,
      );
    }

    // Remove leading/trailing empty lines for plain lyrics
    while (plainLines.isNotEmpty && plainLines.first.text.isEmpty) {
      plainLines.removeAt(0);
    }
    while (plainLines.isNotEmpty && plainLines.last.text.isEmpty) {
      plainLines.removeLast();
    }

    return LyricsDocument(
      trackId: trackId,
      lines: plainLines,
      isSynced: false,
      source: source,
      sourcePath: sourcePath,
      rawText: raw,
      offsetMs: extraOffsetMs,
    );
  }

  /// Finds the active synced lyric line index for [position] given [offsetMs].
  /// Returns -1 if playback is before the first timestamped line.
  static int activeLineIndex(LyricsDocument doc, Duration position) {
    if (!doc.isSynced || doc.lines.isEmpty) return -1;
    final adjustedMs = position.inMilliseconds - doc.offsetMs;
    int low = 0;
    int high = doc.lines.length - 1;
    int result = -1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      final ts = doc.lines[mid].timestamp?.inMilliseconds ?? 0;
      if (ts <= adjustedMs) {
        result = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return result;
  }

  /// Serializes a list of [LyricLine] objects back to LRC or plain text.
  static String serialize(List<LyricLine> lines, {String? title, String? artist, int offsetMs = 0}) {
    final buffer = StringBuffer();
    final hasTimestamps = lines.any((l) => l.timestamp != null);
    if (hasTimestamps) {
      if (title != null && title.isNotEmpty) buffer.writeln('[ti:$title]');
      if (artist != null && artist.isNotEmpty) buffer.writeln('[ar:$artist]');
      if (offsetMs != 0) buffer.writeln('[offset:$offsetMs]');
    }
    for (final line in lines) {
      if (line.timestamp != null) {
        buffer.writeln('${Formatters.lrcTimestamp(line.timestamp!)}${line.text}');
      } else {
        buffer.writeln(line.text);
      }
    }
    return buffer.toString().trimRight();
  }
}
