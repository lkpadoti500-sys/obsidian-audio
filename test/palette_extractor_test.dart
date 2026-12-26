import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:obsidian_audio/core/theme/palette_extractor.dart';

void main() {
  test('PaletteExtractor detects vibrant dominant hue from image bytes', () {
    final image = img.Image(width: 32, height: 32);
    // Fill predominantly with cyan-blue tone
    for (int y = 0; y < 32; y++) {
      for (int x = 0; x < 32; x++) {
        image.setPixelRgba(x, y, 0, 200, 240, 255);
      }
    }
    final pngBytes = Uint8List.fromList(img.encodePng(image));
    final accent = PaletteExtractor.extractAccentFromBytes(
      pngBytes,
      fallback: const Color(0xFFFFFFFF),
    );
    final hsl = HSLColor.fromColor(accent);
    expect(hsl.hue, inInclusiveRange(170, 210));
    expect(hsl.saturation, greaterThan(0.5));
  });
}
