import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Offline dominant accent color extractor using Flutter's built-in native
/// `dart:ui` image codec (zero extra Dart image-decoder dependency).
class PaletteExtractor {
  PaletteExtractor._();

  static Future<Color?> extractAccentFromFile(
    String? filePath, {
    required Color fallback,
  }) async {
    if (filePath == null || filePath.isEmpty) return null;
    try {
      final file = File(filePath);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      return await extractAccentFromBytes(bytes, fallback: fallback);
    } catch (_) {
      return null;
    }
  }

  static Future<Color> extractAccentFromBytes(
    Uint8List bytes, {
    required Color fallback,
  }) async {
    ui.Codec? codec;
    ui.Image? image;
    try {
      codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 24,
        targetHeight: 24,
      );
      final frame = await codec.getNextFrame();
      image = frame.image;
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) return fallback;
      return extractAccentFromRgba(
        data.buffer.asUint8List(),
        fallback: fallback,
      );
    } catch (_) {
      return fallback;
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }

  /// Pure-Dart dominant hue bucket scorer over raw RGBA8888 pixel bytes.
  static Color extractAccentFromRgba(
    Uint8List rgba, {
    required Color fallback,
  }) {
    double bestScore = -1;
    HSLColor? bestHsl;

    final bucketWeights = List<double>.filled(12, 0);
    final bucketHueSum = List<double>.filled(12, 0);
    final bucketSatSum = List<double>.filled(12, 0);
    final bucketCount = List<double>.filled(12, 0);

    for (int i = 0; i + 3 < rgba.length; i += 4) {
      final a = rgba[i + 3];
      if (a < 128) continue;
      final color = Color.fromARGB(255, rgba[i], rgba[i + 1], rgba[i + 2]);
      final hsl = HSLColor.fromColor(color);
      if (hsl.saturation < 0.22 || hsl.lightness < 0.14 || hsl.lightness > 0.88) {
        continue;
      }

      final bucket = (hsl.hue / 30).floor().clamp(0, 11);
      final weight = hsl.saturation * (1.0 - (hsl.lightness - 0.52).abs());
      bucketWeights[bucket] += weight;
      bucketHueSum[bucket] += hsl.hue * weight;
      bucketSatSum[bucket] += hsl.saturation * weight;
      bucketCount[bucket] += weight;
    }

    for (int i = 0; i < 12; i++) {
      if (bucketWeights[i] > bestScore && bucketCount[i] > 0) {
        bestScore = bucketWeights[i];
        final avgHue = (bucketHueSum[i] / bucketCount[i]).clamp(0.0, 360.0);
        final avgSat = (bucketSatSum[i] / bucketCount[i]).clamp(0.55, 0.92);
        bestHsl = HSLColor.fromAHSL(1.0, avgHue, avgSat, 0.62);
      }
    }

    return bestHsl?.toColor() ?? fallback;
  }
}
