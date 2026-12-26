import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:obsidian_audio/core/theme/amoled_theme.dart';
import 'package:obsidian_audio/models/audio_effects_state.dart';
import 'package:obsidian_audio/models/track.dart';
import 'package:obsidian_audio/widgets/eq_curve_painter.dart';
import 'package:obsidian_audio/widgets/track_tile.dart';

void main() {
  testWidgets('TrackTile renders title, artist, lossless badge, and triggers tap', (tester) async {
    bool tapped = false;
    const track = Track(
      id: 1,
      title: 'Obsidian Resonance',
      artist: 'Nocturne',
      albumArtist: 'Nocturne',
      album: 'Black Glass',
      albumId: 9,
      artistId: 4,
      genre: 'Ambient',
      durationMs: 215000,
      sizeBytes: 18000000,
      filePath: '/storage/emulated/0/Music/obsidian.flac',
      folderPath: '/storage/emulated/0/Music',
      contentUri: 'content://media/external/audio/media/1',
      mimeType: 'audio/flac',
      year: 2026,
      trackNumber: 1,
      discNumber: 1,
      dateAdded: 1,
      dateModified: 1,
      composer: '',
      bitrateKbps: 1000,
      displayName: 'obsidian.flac',
      isFavorite: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AmoledTheme.build(const Color(0xFF00E5FF)),
        home: Scaffold(
          body: TrackTile(
            track: track,
            isCurrentTrack: true,
            isPlaying: true,
            onTap: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('Obsidian Resonance'), findsOneWidget);
    expect(find.textContaining('Nocturne'), findsOneWidget);
    expect(find.text('FLAC'), findsOneWidget);
    expect(find.text('3:35'), findsOneWidget);

    await tester.tap(find.text('Obsidian Resonance'));
    expect(tapped, isTrue);
  });

  testWidgets('EqCurvePainter renders real band response curve cleanly', (tester) async {
    const bands = [
      EqBand(index: 0, centerFreqHz: 60, levelMb: 400),
      EqBand(index: 1, centerFreqHz: 230, levelMb: 200),
      EqBand(index: 2, centerFreqHz: 910, levelMb: 0),
      EqBand(index: 3, centerFreqHz: 3600, levelMb: -200),
      EqBand(index: 4, centerFreqHz: 14000, levelMb: 300),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AmoledTheme.build(const Color(0xFF00E5FF)),
        home: const Scaffold(
          body: SizedBox(
            width: 320,
            height: 120,
            child: CustomPaint(
              painter: EqCurvePainter(
                bands: bands,
                minLevelMb: -1500,
                maxLevelMb: 1500,
                accent: Color(0xFF00E5FF),
                enabled: true,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.byType(CustomPaint), findsWidgets);
  });
}
