import 'package:flutter_test/flutter_test.dart';
import 'package:obsidian_audio/core/utils/lrc_parser.dart';
import 'package:obsidian_audio/models/lyrics.dart';

void main() {
  group('LrcParser', () {
    test('parses synced LRC with metadata, multi-timestamps, and offset', () {
      const raw = '''
[ti:Night Drive]
[ar:Obsidian]
[offset:250]
[00:05.50]First line
[00:12.00][00:45.25]Chorus line
[00:20.125]Millis line
''';
      final doc = LrcParser.parse(raw, trackId: 1, source: LyricsSource.sidecarLrc);
      expect(doc.isSynced, isTrue);
      expect(doc.titleMeta, 'Night Drive');
      expect(doc.artistMeta, 'Obsidian');
      expect(doc.offsetMs, 250);
      expect(doc.lines.length, 4);
      expect(doc.lines[0].text, 'First line');
      expect(doc.lines[0].timestamp, const Duration(seconds: 5, milliseconds: 500));
      expect(doc.lines[1].text, 'Chorus line');
      expect(doc.lines[2].text, 'Millis line');
      expect(doc.lines[2].timestamp, const Duration(seconds: 20, milliseconds: 125));
      expect(doc.lines[3].text, 'Chorus line');
      expect(doc.lines[3].timestamp, const Duration(seconds: 45, milliseconds: 250));
    });

    test('computes active line index accurately using offset', () {
      const raw = '''
[00:05.00]Line A
[00:10.00]Line B
[00:15.00]Line C
''';
      final doc = LrcParser.parse(
        raw,
        trackId: 2,
        source: LyricsSource.sidecarLrc,
        extraOffsetMs: 500,
      );
      expect(LrcParser.activeLineIndex(doc, const Duration(seconds: 4)), -1);
      expect(LrcParser.activeLineIndex(doc, const Duration(milliseconds: 5499)), -1);
      expect(LrcParser.activeLineIndex(doc, const Duration(milliseconds: 5600)), 0);
      expect(LrcParser.activeLineIndex(doc, const Duration(seconds: 12)), 1);
      expect(LrcParser.activeLineIndex(doc, const Duration(seconds: 25)), 2);
    });

    test('parses plain unsynced lyrics and round-trips serializer', () {
      const raw = 'Verse one\nVerse two\n\nChorus';
      final doc = LrcParser.parse(raw, trackId: 3, source: LyricsSource.sidecarTxt);
      expect(doc.isSynced, isFalse);
      expect(doc.lines.length, 4);

      final serialized = LrcParser.serialize(
        const [
          LyricLine(timestamp: Duration(seconds: 1, milliseconds: 200), text: 'Hello'),
          LyricLine(timestamp: Duration(seconds: 4, milliseconds: 50), text: 'World'),
        ],
        title: 'Test',
        artist: 'Artist',
        offsetMs: -100,
      );
      expect(serialized, contains('[ti:Test]'));
      expect(serialized, contains('[ar:Artist]'));
      expect(serialized, contains('[offset:-100]'));
      expect(serialized, contains('[00:01.20]Hello'));
      expect(serialized, contains('[00:04.05]World'));
    });
  });
}
