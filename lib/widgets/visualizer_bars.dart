import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/visualizer_service.dart';

/// Displays real Android FFT frequency spectrum bars when Live FFT Visualizer
/// is enabled and permitted. Otherwise renders nothing (zero fake audio data).
class VisualizerBars extends StatefulWidget {
  final VisualizerService service;
  final int? audioSessionId;
  final bool enabled;
  final bool isPlaying;
  final Color color;
  final double height;

  const VisualizerBars({
    super.key,
    required this.service,
    required this.audioSessionId,
    required this.enabled,
    required this.isPlaying,
    required this.color,
    this.height = 38,
  });

  @override
  State<VisualizerBars> createState() => _VisualizerBarsState();
}

class _VisualizerBarsState extends State<VisualizerBars> {
  StreamSubscription<VisualizerFrame>? _sub;
  List<double> _bins = List.filled(24, 0.04);
  bool _active = false;

  @override
  void initState() {
    super.initState();
    _syncState();
  }

  @override
  void didUpdateWidget(covariant VisualizerBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled ||
        oldWidget.isPlaying != widget.isPlaying ||
        oldWidget.audioSessionId != widget.audioSessionId) {
      _syncState();
    }
  }

  Future<void> _syncState() async {
    if (widget.enabled && widget.isPlaying && (widget.audioSessionId ?? 0) > 0) {
      if (!_active) {
        final ok = await widget.service.start(widget.audioSessionId!);
        if (!mounted) return;
        if (ok) {
          _active = true;
          await _sub?.cancel();
          _sub = widget.service.frameStream.listen((frame) {
            if (!mounted) return;
            final sampled = List<double>.generate(
              24,
              (i) => frame.bins[(i * frame.bins.length ~/ 24) % frame.bins.length],
            );
            setState(() {
              _bins = sampled;
            });
          });
        }
      }
    } else {
      await _stop();
    }
  }

  Future<void> _stop() async {
    _active = false;
    await _sub?.cancel();
    _sub = null;
    await widget.service.stop();
    if (mounted) {
      setState(() {
        _bins = List.filled(24, 0.04);
      });
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    widget.service.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return const SizedBox.shrink();

    return SizedBox(
      height: widget.height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final mag in _bins)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1.5),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 70),
                  height: (mag.clamp(0.05, 1.0)) * widget.height,
                  decoration: BoxDecoration(
                    color: widget.color.withValues(alpha: 0.35 + mag.clamp(0.0, 1.0) * 0.6),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
