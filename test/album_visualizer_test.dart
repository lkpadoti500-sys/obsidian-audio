import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:obsidian_audio/core/theme/amoled_theme.dart';
import 'package:obsidian_audio/models/app_settings.dart';
import 'package:obsidian_audio/services/visualizer_service.dart';
import 'package:obsidian_audio/widgets/album_visualizer.dart';

void main() {
  test('AppSettings persists all visualizer preferences accurately', () {
    const original = AppSettings(
      visualizerStyle: VisualizerStyle.radial,
      visualizerColorTheme: VisualizerColorTheme.aurora,
      visualizerSensitivity: 1.65,
      visualizerGlow: false,
      rotateAlbumArt: false,
      liveFftVisualizerEnabled: true,
    );
    final restored = AppSettings.fromJson(original.toJson());
    expect(restored.visualizerStyle, VisualizerStyle.radial);
    expect(restored.visualizerColorTheme, VisualizerColorTheme.aurora);
    expect(restored.visualizerSensitivity, closeTo(1.65, 0.001));
    expect(restored.visualizerGlow, isFalse);
    expect(restored.rotateAlbumArt, isFalse);
    expect(restored.liveFftVisualizerEnabled, isTrue);
  });

  testWidgets('AlbumVisualizerPainter renders every visualizer style and color theme cleanly',
      (tester) async {
    final frame = VisualizerFrame(
      bins: List<double>.generate(48, (i) => ((i % 7) + 1) / 8.0),
      wave: List<double>.generate(64, (i) => i.isEven ? 0.6 : -0.5),
      bass: 0.72,
    );
    final peaks = List<double>.filled(48, 0.85);

    for (final style in VisualizerStyle.values) {
      final theme = VisualizerColorTheme.values[style.index % VisualizerColorTheme.values.length];
      final palette = VisualizerPalette.colorsFor(theme, const Color(0xFF00E5FF));
      await tester.pumpWidget(
        MaterialApp(
          theme: AmoledTheme.build(const Color(0xFF00E5FF)),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 280,
                height: 280,
                child: CustomPaint(
                  painter: AlbumVisualizerPainter(
                    style: style,
                    frame: frame,
                    peaks: peaks,
                    artworkSize: 210,
                    colors: palette,
                    sensitivity: 1.3,
                    glowEnabled: true,
                    phase: 1.25,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(CustomPaint), findsWidgets);
    }
  });
}
