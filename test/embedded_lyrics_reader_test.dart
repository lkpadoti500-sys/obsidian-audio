import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:obsidian_audio/core/utils/embedded_lyrics_reader.dart';

void main() {
  test('reads embedded UTF-8 USLT frame from ID3v2.3 header bytes', () {
    final lyricsText = utf8.encode('[00:01.00]Echo in the dark\n[00:05.00]Pure black screen');
    final payload = BytesBuilder()
      ..addByte(3) // UTF-8
      ..add(ascii.encode('eng'))
      ..addByte(0) // empty descriptor null terminator
      ..add(lyricsText);
    final payloadBytes = payload.toBytes();

    final frame = BytesBuilder()
      ..add(ascii.encode('USLT'))
      ..add(_uint32BE(payloadBytes.length))
      ..add([0, 0]) // flags
      ..add(payloadBytes);
    final frameBytes = frame.toBytes();

    final tag = BytesBuilder()
      ..add(ascii.encode('ID3'))
      ..add([3, 0, 0]) // v2.3.0, flags 0
      ..add(_synchsafe(frameBytes.length))
      ..add(frameBytes);

    final result = EmbeddedLyricsReader.readId3v2FromBytes(tag.toBytes());
    expect(result, '[00:01.00]Echo in the dark\n[00:05.00]Pure black screen');
  });

  test('reads embedded LYRICS Vorbis comment from FLAC bytes', () {
    final vendor = utf8.encode('obsidian');
    final c1 = utf8.encode('ARTIST=Test');
    final c2 = utf8.encode('LYRICS=Line one\nLine two');
    final block = BytesBuilder()
      ..add(_uint32LE(vendor.length))
      ..add(vendor)
      ..add(_uint32LE(2))
      ..add(_uint32LE(c1.length))
      ..add(c1)
      ..add(_uint32LE(c2.length))
      ..add(c2);
    final blockBytes = block.toBytes();

    final flac = BytesBuilder()
      ..add(ascii.encode('fLaC'))
      ..addByte(0x84) // last block + type 4 (VORBIS_COMMENT)
      ..add([
        (blockBytes.length >> 16) & 0xFF,
        (blockBytes.length >> 8) & 0xFF,
        blockBytes.length & 0xFF,
      ])
      ..add(blockBytes);

    final result = EmbeddedLyricsReader.readFlacFromBytes(flac.toBytes());
    expect(result, 'Line one\nLine two');
  });
}

List<int> _uint32BE(int v) => [
      (v >> 24) & 0xFF,
      (v >> 16) & 0xFF,
      (v >> 8) & 0xFF,
      v & 0xFF,
    ];

List<int> _uint32LE(int v) => [
      v & 0xFF,
      (v >> 8) & 0xFF,
      (v >> 16) & 0xFF,
      (v >> 24) & 0xFF,
    ];

List<int> _synchsafe(int v) => [
      (v >> 21) & 0x7F,
      (v >> 14) & 0x7F,
      (v >> 7) & 0x7F,
      v & 0x7F,
    ];
