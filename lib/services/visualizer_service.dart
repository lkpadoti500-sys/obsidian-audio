import 'dart:async';

import 'package:flutter/services.dart';

import '../core/constants/app_constants.dart';

class VisualizerFrame {
  final List<double> bins;
  final List<double> wave;
  final double bass;

  const VisualizerFrame({
    required this.bins,
    required this.wave,
    required this.bass,
  });

  static final VisualizerFrame idle = VisualizerFrame(
    bins: List<double>.filled(48, 0.03),
    wave: List<double>.filled(64, 0.0),
    bass: 0.0,
  );
}

class VisualizerService {
  static const MethodChannel _method = MethodChannel(AppConstants.visualizerMethodChannel);
  static const EventChannel _events = EventChannel(AppConstants.visualizerEventChannel);

  Stream<VisualizerFrame> get frameStream => _events
      .receiveBroadcastStream()
      .map((event) {
        if (event is Map) {
          final rawBins = (event['bins'] as List<dynamic>? ?? [])
              .map((e) => (e as num).toDouble().clamp(0.0, 1.0))
              .toList();
          final rawWave = (event['wave'] as List<dynamic>? ?? [])
              .map((e) => (e as num).toDouble().clamp(-1.0, 1.0))
              .toList();
          final bass = (event['bass'] as num?)?.toDouble().clamp(0.0, 1.0) ?? 0.0;
          return VisualizerFrame(
            bins: rawBins.isEmpty ? VisualizerFrame.idle.bins : rawBins,
            wave: rawWave.isEmpty ? VisualizerFrame.idle.wave : rawWave,
            bass: bass,
          );
        }
        // Backward compatibility if raw list emitted
        if (event is List) {
          final bins = event.map((e) => (e as num).toDouble().clamp(0.0, 1.0)).toList();
          return VisualizerFrame(
            bins: bins,
            wave: VisualizerFrame.idle.wave,
            bass: bins.isEmpty ? 0.0 : bins.first,
          );
        }
        return VisualizerFrame.idle;
      });

  Future<bool> start(int audioSessionId) async {
    if (audioSessionId <= 0) return false;
    try {
      return (await _method.invokeMethod<bool>('start', {
            'audioSessionId': audioSessionId,
          })) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> stop() async {
    try {
      await _method.invokeMethod('stop');
    } catch (_) {}
  }
}
