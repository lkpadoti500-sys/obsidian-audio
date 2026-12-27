import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:obsidian_audio/core/theme/palette_extractor.dart';

void main() {
  test('PaletteExtractor detects vibrant dominant hue from RGBA pixels', () {
    // 16x16 cyan-blue solid buffer (RGBA8888)
    final rgba = Uint8List(16 * 16 * 4);
    for (int i = 0; i < rgba.length; i += 4) {
      rgba[i] = 0;
      rgba[i + 1] = 200;
      rgba[i + 2] = 240;
      rgba[i + 3] = 255;
    }
    final accent = PaletteExtractor.extractAccentFromRgba(
      rgba,
      fallback: const Color(0xFFFFFFFF),
    );
    final hsl = HSLColor.fromColor(accent);
    expect(hsl.hue, inInclusiveRange(170, 210));
    expect(hsl.saturation, greaterThan(0.5));
  });
}
