import '../core/utils/embedded_lyrics_reader.dart';
import '../core/utils/lrc_parser.dart';
import '../models/lyrics.dart';
import '../models/track.dart';
import 'database_service.dart';
import 'native_media_service.dart';

/// Resolves offline lyrics in priority order:
///  1. User-saved / edited lyrics in SQLite
///  2. Local sidecar `.lrc` file (same folder or `Lyrics/` subfolder)
///  3. Embedded audio tags (ID3v2 `USLT`, FLAC Vorbis `LYRICS`, MP4 `©lyr`)
///  4. Local sidecar `.txt` file
class LyricsService {
  final DatabaseService _db;
  final NativeMediaService _media;

  LyricsService(this._db, this._media);

  Future<LyricsDocument?> loadForTrack(Track track, {int defaultOffsetMs = 0}) async {
    final userOffset = await _db.loadLyricsOffset(track.id);

    // 1. User-saved lyrics
    final saved = await _db.loadSavedLyrics(track.id);
    if (saved != null && saved.rawText.trim().isNotEmpty) {
      return LrcParser.parse(
        saved.rawText,
        trackId: track.id,
        source: LyricsSource.userCustom,
        extraOffsetMs: userOffset != 0 ? userOffset : saved.offsetMs,
      );
    }

    // 2. Sidecar .lrc file
    final sidecar = await _media.findSidecarLyrics(track.filePath);
    if (sidecar != null && sidecar.type == 'lrc') {
      return LrcParser.parse(
        sidecar.content,
        trackId: track.id,
        source: LyricsSource.sidecarLrc,
        sourcePath: sidecar.path,
        extraOffsetMs: userOffset + defaultOffsetMs,
      );
    }

    // 3. Embedded audio tag
    if (track.filePath.isNotEmpty) {
      final embedded = await EmbeddedLyricsReader.readFromFile(track.filePath);
      if (embedded != null && embedded.trim().isNotEmpty) {
        return LrcParser.parse(
          embedded,
          trackId: track.id,
          source: LyricsSource.embeddedTag,
          sourcePath: track.filePath,
          extraOffsetMs: userOffset + defaultOffsetMs,
        );
      }
    }

    // 4. Sidecar .txt file
    if (sidecar != null && sidecar.type == 'txt') {
      return LrcParser.parse(
        sidecar.content,
        trackId: track.id,
        source: LyricsSource.sidecarTxt,
        sourcePath: sidecar.path,
        extraOffsetMs: userOffset + defaultOffsetMs,
      );
    }

    return null;
  }

  Future<LyricsDocument> saveCustomLyrics(Track track, String rawText, {int offsetMs = 0}) async {
    await _db.saveLyrics(track.id, rawText, offsetMs: offsetMs);
    await _db.saveLyricsOffset(track.id, offsetMs);
    return LrcParser.parse(
      rawText,
      trackId: track.id,
      source: LyricsSource.userCustom,
      extraOffsetMs: offsetMs,
    );
  }

  Future<void> saveOffset(int trackId, int offsetMs) async {
    await _db.saveLyricsOffset(trackId, offsetMs);
  }

  Future<void> deleteCustomLyrics(int trackId) async {
    await _db.deleteSavedLyrics(trackId);
  }
}
