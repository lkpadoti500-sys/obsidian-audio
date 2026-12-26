import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Pure-Dart offline reader for embedded lyrics in local audio files:
///  - MP3 / ID3v2.3 & ID3v2.4 `USLT` (unsynchronised lyrics) frames
///  - FLAC Vorbis comment `LYRICS` / `UNSYNCEDLYRICS` / `SYNCEDLYRICS` blocks
///  - MP4 / M4A iTunes `©lyr` metadata atom
class EmbeddedLyricsReader {
  EmbeddedLyricsReader._();

  static Future<String?> readFromFile(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) return null;
      final lower = filePath.toLowerCase();
      if (lower.endsWith('.mp3')) {
        return await _readId3v2Lyrics(file);
      } else if (lower.endsWith('.flac')) {
        return await _readFlacLyrics(file);
      } else if (lower.endsWith('.m4a') || lower.endsWith('.mp4') || lower.endsWith('.alac')) {
        return await _readMp4Lyrics(file);
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  /// Exposed for unit testing against raw in-memory audio headers.
  static String? readId3v2FromBytes(Uint8List bytes) {
    if (bytes.length < 10) return null;
    if (bytes[0] != 0x49 || bytes[1] != 0x44 || bytes[2] != 0x33) {
      return null; // Not "ID3"
    }
    final versionMajor = bytes[3];
    if (versionMajor != 3 && versionMajor != 4 && versionMajor != 2) return null;
    final tagSize = _readSynchsafeInt(bytes, 6);
    final end = (10 + tagSize).clamp(0, bytes.length);
    int offset = 10;

    // Skip extended header if present
    final flags = bytes[5];
    if ((flags & 0x40) != 0 && offset + 4 <= end) {
      final extSize = versionMajor == 4
          ? _readSynchsafeInt(bytes, offset)
          : _readUint32BE(bytes, offset);
      offset += versionMajor == 4 ? extSize : (extSize + 4);
    }

    while (offset + (versionMajor == 2 ? 6 : 10) <= end) {
      if (bytes[offset] == 0) break; // Padding
      if (versionMajor == 2) {
        final frameId = ascii.decode(bytes.sublist(offset, offset + 3), allowInvalid: true);
        final frameSize = (bytes[offset + 3] << 16) | (bytes[offset + 4] << 8) | bytes[offset + 5];
        offset += 6;
        if (frameSize <= 0 || offset + frameSize > end) break;
        if (frameId == 'ULT') {
          return _parseUsltPayload(bytes.sublist(offset, offset + frameSize));
        }
        offset += frameSize;
      } else {
        final frameId = ascii.decode(bytes.sublist(offset, offset + 4), allowInvalid: true);
        final frameSize = versionMajor == 4
            ? _readSynchsafeInt(bytes, offset + 4)
            : _readUint32BE(bytes, offset + 4);
        offset += 10;
        if (frameSize <= 0 || offset + frameSize > end) break;
        if (frameId == 'USLT') {
          return _parseUsltPayload(bytes.sublist(offset, offset + frameSize));
        }
        offset += frameSize;
      }
    }
    return null;
  }

  /// Exposed for unit testing against raw in-memory FLAC headers.
  static String? readFlacFromBytes(Uint8List bytes) {
    if (bytes.length < 8) return null;
    if (bytes[0] != 0x66 || bytes[1] != 0x4C || bytes[2] != 0x61 || bytes[3] != 0x43) {
      return null; // Not "fLaC"
    }
    int offset = 4;
    bool isLast = false;
    while (!isLast && offset + 4 <= bytes.length) {
      final header = bytes[offset];
      isLast = (header & 0x80) != 0;
      final blockType = header & 0x7F;
      final blockLen = (bytes[offset + 1] << 16) | (bytes[offset + 2] << 8) | bytes[offset + 3];
      offset += 4;
      if (offset + blockLen > bytes.length) break;

      if (blockType == 4) {
        // VORBIS_COMMENT block
        return _parseVorbisComments(bytes.sublist(offset, offset + blockLen));
      }
      offset += blockLen;
    }
    return null;
  }

  static Future<String?> _readId3v2Lyrics(File file) async {
    final raf = await file.open();
    try {
      final header = await raf.read(10);
      if (header.length < 10) return null;
      if (header[0] != 0x49 || header[1] != 0x44 || header[2] != 0x33) return null;
      final tagSize = _readSynchsafeInt(header, 6);
      // Cap read at 4 MB to avoid excessive memory on huge embedded art
      final readSize = (tagSize + 10).clamp(10, 4 * 1024 * 1024);
      await raf.setPosition(0);
      final data = await raf.read(readSize);
      return readId3v2FromBytes(data);
    } finally {
      await raf.close();
    }
  }

  static Future<String?> _readFlacLyrics(File file) async {
    final raf = await file.open();
    try {
      final len = await raf.length();
      final readSize = len.clamp(0, 2 * 1024 * 1024);
      final data = await raf.read(readSize);
      return readFlacFromBytes(data);
    } finally {
      await raf.close();
    }
  }

  static Future<String?> _readMp4Lyrics(File file) async {
    final raf = await file.open();
    try {
      final totalLen = await raf.length();
      final searchLimit = totalLen.clamp(0, 4 * 1024 * 1024);
      final bytes = await raf.read(searchLimit);
      return _findMp4LyricsAtom(bytes);
    } finally {
      await raf.close();
    }
  }

  static String? _findMp4LyricsAtom(Uint8List bytes) {
    // Search for "©lyr" atom (0xA9, 'l', 'y', 'r') followed by a "data" sub-atom
    for (int i = 4; i + 16 < bytes.length; i++) {
      if (bytes[i] == 0xA9 &&
          bytes[i + 1] == 0x6C &&
          bytes[i + 2] == 0x79 &&
          bytes[i + 3] == 0x72) {
        final atomSize = _readUint32BE(bytes, i - 4);
        if (atomSize < 24 || i - 4 + atomSize > bytes.length) continue;
        final dataAtomStart = i + 4;
        if (dataAtomStart + 16 <= bytes.length &&
            bytes[dataAtomStart + 4] == 0x64 && // 'd'
            bytes[dataAtomStart + 5] == 0x61 && // 'a'
            bytes[dataAtomStart + 6] == 0x74 && // 't'
            bytes[dataAtomStart + 7] == 0x61) { // 'a'
          final dataSize = _readUint32BE(bytes, dataAtomStart);
          if (dataSize > 16 && dataAtomStart + dataSize <= bytes.length) {
            final textBytes = bytes.sublist(dataAtomStart + 16, dataAtomStart + dataSize);
            final text = utf8.decode(textBytes, allowMalformed: true).trim();
            if (text.isNotEmpty) return text;
          }
        }
      }
    }
    return null;
  }

  static String? _parseUsltPayload(Uint8List payload) {
    if (payload.length < 5) return null;
    final encoding = payload[0]; // 0=Latin1, 1=UTF-16 w/BOM, 2=UTF-16BE, 3=UTF-8
    int pos = 4; // skip encoding (1) + language (3)
    if (encoding == 1 || encoding == 2) {
      // Skip UTF-16 null-terminated content descriptor (0x00 0x00)
      while (pos + 1 < payload.length) {
        if (payload[pos] == 0 && payload[pos + 1] == 0) {
          pos += 2;
          break;
        }
        pos += 2;
      }
      if (pos >= payload.length) return null;
      final text = _decodeUtf16(payload.sublist(pos), bigEndian: encoding == 2).trim();
      return text.isEmpty ? null : text;
    } else {
      // Skip single-byte null-terminated descriptor
      while (pos < payload.length && payload[pos] != 0) {
        pos++;
      }
      pos++; // skip null
      if (pos >= payload.length) return null;
      final slice = payload.sublist(pos);
      final text = encoding == 3
          ? utf8.decode(slice, allowMalformed: true).trim()
          : latin1.decode(slice, allowInvalid: true).trim();
      return text.isEmpty ? null : text;
    }
  }

  static String? _parseVorbisComments(Uint8List data) {
    if (data.length < 8) return null;
    int offset = 0;
    final vendorLen = _readUint32LE(data, offset);
    offset += 4 + vendorLen;
    if (offset + 4 > data.length) return null;
    final commentCount = _readUint32LE(data, offset);
    offset += 4;
    String? fallback;
    for (int i = 0; i < commentCount && offset + 4 <= data.length; i++) {
      final len = _readUint32LE(data, offset);
      offset += 4;
      if (len < 0 || offset + len > data.length) break;
      final entry = utf8.decode(data.sublist(offset, offset + len), allowMalformed: true);
      offset += len;
      final eq = entry.indexOf('=');
      if (eq <= 0) continue;
      final key = entry.substring(0, eq).toUpperCase();
      final val = entry.substring(eq + 1).trim();
      if (val.isEmpty) continue;
      if (key == 'SYNCEDLYRICS') return val;
      if (key == 'LYRICS' || key == 'UNSYNCEDLYRICS') fallback ??= val;
    }
    return fallback;
  }

  static String _decodeUtf16(Uint8List bytes, {required bool bigEndian}) {
    int start = 0;
    bool be = bigEndian;
    if (bytes.length >= 2) {
      if (bytes[0] == 0xFF && bytes[1] == 0xFE) {
        be = false;
        start = 2;
      } else if (bytes[0] == 0xFE && bytes[1] == 0xFF) {
        be = true;
        start = 2;
      }
    }
    final units = <int>[];
    for (int i = start; i + 1 < bytes.length; i += 2) {
      final code = be ? ((bytes[i] << 8) | bytes[i + 1]) : ((bytes[i + 1] << 8) | bytes[i]);
      if (code == 0) break;
      units.add(code);
    }
    return String.fromCharCodes(units);
  }

  static int _readSynchsafeInt(Uint8List b, int o) =>
      ((b[o] & 0x7F) << 21) |
      ((b[o + 1] & 0x7F) << 14) |
      ((b[o + 2] & 0x7F) << 7) |
      (b[o + 3] & 0x7F);

  static int _readUint32BE(Uint8List b, int o) =>
      (b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3];

  static int _readUint32LE(Uint8List b, int o) =>
      b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24);
}
