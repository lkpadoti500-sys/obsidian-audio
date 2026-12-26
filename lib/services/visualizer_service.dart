import 'dart:async';

import 'package:flutter/services.dart';

import '../core/constants/app_constants.dart';

class VisualizerService {
  static const MethodChannel _method = MethodChannel(AppConstants.visualizerMethodChannel);
  static const EventChannel _events = EventChannel(AppConstants.visualizerEventChannel);

  Stream<List<double>> get fftStream => _events
      .receiveBroadcastStream()
      .map((event) => (event as List<dynamic>).map((e) => (e as num).toDouble()).toList());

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
