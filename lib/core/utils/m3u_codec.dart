import '../../models/track.dart';

/// Encodes and decodes M3U / M3U8 playlists completely offline.
class M3uCodec {
  M3uCodec._();

  static String encode({
    required String playlistName,
    required List<Track> tracks,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('#EXTM3U');
    buffer.writeln('#PLAYLIST:$playlistName');
    for (final track in tracks) {
      final seconds = track.duration.inSeconds;
      buffer.writeln('#EXTINF:$seconds,${track.artist} - ${track.title}');
      buffer.writeln(track.filePath.isNotEmpty ? track.filePath : track.contentUri);
    }
    return buffer.toString();
  }

  /// Parses an M3U/M3U8 string and returns playlist name (if present) and raw entries.
  static M3uParseResult parse(String content) {
    final lines = content.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
    String? name;
    final entries = <String>[];
    for (final raw in lines) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('#PLAYLIST:')) {
        final parsed = line.substring('#PLAYLIST:'.length).trim();
        if (parsed.isNotEmpty) name = parsed;
        continue;
      }
      if (line.startsWith('#')) continue;
      entries.add(line);
    }
    return M3uParseResult(name: name, entries: entries);
  }

  /// Matches M3U entries against the local scanned library by full path,
  /// case-insensitive path, or basename fallback.
  static List<Track> matchTracks(List<String> entries, List<Track> library) {
    final byPath = <String, Track>{};
    final byName = <String, Track>{};
    for (final track in library) {
      if (track.filePath.isNotEmpty) {
        final norm = track.filePath.replaceAll('\\', '/').toLowerCase();
        byPath[norm] = track;
        final slash = norm.lastIndexOf('/');
        final base = slash >= 0 ? norm.substring(slash + 1) : norm;
        byName.putIfAbsent(base, () => track);
      }
      byPath[track.contentUri.toLowerCase()] = track;
    }

    final matched = <Track>[];
    final seenIds = <int>{};
    for (final entry in entries) {
      final norm = entry.replaceAll('\\', '/').toLowerCase();
      Track? hit = byPath[norm];
      if (hit == null) {
        final slash = norm.lastIndexOf('/');
        final base = slash >= 0 ? norm.substring(slash + 1) : norm;
        hit = byName[base];
      }
      if (hit != null && seenIds.add(hit.id)) {
        matched.add(hit);
      }
    }
    return matched;
  }
}

class M3uParseResult {
  final String? name;
  final List<String> entries;

  const M3uParseResult({this.name, required this.entries});
}
