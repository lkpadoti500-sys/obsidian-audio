import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

/// Pure-Dart offline dominant accent color extractor for dynamic AMOLED theming.
/// Samples a small downscaled grid from cached album art bytes without network calls.
class PaletteExtractor {
  PaletteExtractor._();

  static Future<Color?> extractAccentFromFile(String? filePath, {required Color fallback}) async {
    if (filePath == null || filePath.isEmpty) return null;
    try {
      final file = File(filePath);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      return extractAccentFromBytes(bytes, fallback: fallback);
    } catch (_) {
      return null;
    }
  }

  static Color extractAccentFromBytes(Uint8List bytes, {required Color fallback}) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return fallback;

    final small = img.copyResize(decoded, width: 24, height: 24);
    double bestScore = -1;
    HSLColor? bestHsl;

    // 12 hue buckets (30° each) to favor vibrant dominant hues over neutral grays/blacks
    final bucketWeights = List<double>.filled(12, 0);
    final bucketHueSum = List<double>.filled(12, 0);
    final bucketSatSum = List<double>.filled(12, 0);
    final bucketCount = List<double>.filled(12, 0);

    for (int y = 0; y < small.height; y++) {
      for (int x = 0; x < small.width; x++) {
        final px = small.getPixel(x, y);
        final r = px.rNormalized.clamp(0.0, 1.0);
        final g = px.gNormalized.clamp(0.0, 1.0);
        final b = px.bNormalized.clamp(0.0, 1.0);
        final color = Color.fromARGB(255, (r * 255).round(), (g * 255).round(), (b * 255).round());
        final hsl = HSLColor.fromColor(color);
        if (hsl.saturation < 0.22 || hsl.lightness < 0.14 || hsl.lightness > 0.88) continue;

        final bucket = (hsl.hue / 30).floor().clamp(0, 11);
        final weight = hsl.saturation * (1.0 - (hsl.lightness - 0.52).abs());
        bucketWeights[bucket] += weight;
        bucketHueSum[bucket] += hsl.hue * weight;
        bucketSatSum[bucket] += hsl.saturation * weight;
        bucketCount[bucket] += weight;
      }
    }

    for (int i = 0; i < 12; i++) {
      if (bucketWeights[i] > bestScore && bucketCount[i] > 0) {
        bestScore = bucketWeights[i];
        final avgHue = (bucketHueSum[i] / bucketCount[i]).clamp(0.0, 360.0);
        final avgSat = (bucketSatSum[i] / bucketCount[i]).clamp(0.55, 0.92);
        // Keep lightness luminous enough to pop crisply on pitch-black AMOLED
        bestHsl = HSLColor.fromAHSL(1.0, avgHue, avgSat, 0.62);
      }
    }

    return bestHsl?.toColor() ?? fallback;
  }
}
