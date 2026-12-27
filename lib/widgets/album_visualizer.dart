import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/app_settings.dart';
import '../services/visualizer_service.dart';

/// Gradient color helper shared by both the full album visualizer and mini style previews.
class VisualizerPalette {
  VisualizerPalette._();

  static List<Color> colorsFor(VisualizerColorTheme theme, Color accent) {
    switch (theme) {
      case VisualizerColorTheme.accent:
        return [
          accent,
          Color.lerp(accent, Colors.white, 0.25)!,
          accent.withValues(alpha: 0.7),
        ];
      case VisualizerColorTheme.neonCyber:
        return const [
          Color(0xFF00E5FF),
          Color(0xFF7C4DFF),
          Color(0xFFFF2E93),
          Color(0xFF00E5FF),
        ];
      case VisualizerColorTheme.sunsetFire:
        return const [
          Color(0xFFFFD54F),
          Color(0xFFFF7043),
          Color(0xFFFF1744),
          Color(0xFFFFB300),
        ];
      case VisualizerColorTheme.aurora:
        return const [
          Color(0xFF00E676),
          Color(0xFF00BFA5),
          Color(0xFF00E5FF),
          Color(0xFF69F0AE),
        ];
      case VisualizerColorTheme.ice:
        return const [
          Color(0xFFFFFFFF),
          Color(0xFF80D8FF),
          Color(0xFF536DFE),
          Color(0xFFE1F5FE),
        ];
      case VisualizerColorTheme.rainbow:
        return const [
          Color(0xFFFF3D57),
          Color(0xFFFFB300),
          Color(0xFF00E676),
          Color(0xFF00E5FF),
          Color(0xFF7C4DFF),
          Color(0xFFFF4081),
          Color(0xFFFF3D57),
        ];
    }
  }

  static Color sampleColor(List<Color> colors, double t) {
    if (colors.isEmpty) return Colors.cyanAccent;
    if (colors.length == 1) return colors.first;
    final clamped = t.clamp(0.0, 1.0);
    final scaled = clamped * (colors.length - 1);
    final idx = scaled.floor().clamp(0, colors.length - 2);
    final frac = scaled - idx;
    return Color.lerp(colors[idx], colors[idx + 1], frac)!;
  }
}

/// Interactive wrapper that renders any of the 7 stylish live visualizers
/// tightly wrapped around/beside/under the album artwork.
///
/// Uses real Android hardware FFT & waveform capture whenever `RECORD_AUDIO`
/// permission is granted and the device audio driver allows it. Falls back to
/// a smooth playback-sync harmonic visualizer otherwise so visualizers always
/// feel responsive (and reports live status honestly via [onFftStatusChanged]).
class AlbumVisualizerFrame extends StatefulWidget {
  final VisualizerService service;
  final int? audioSessionId;
  final bool isPlaying;
  final bool liveFftEnabled;
  final VisualizerStyle style;
  final VisualizerColorTheme colorTheme;
  final Color accent;
  final double sensitivity;
  final bool glowEnabled;
  final bool rotateArtwork;
  final Widget artwork;
  final double artworkSize;
  final ValueChanged<bool>? onFftStatusChanged;

  const AlbumVisualizerFrame({
    super.key,
    required this.service,
    required this.audioSessionId,
    required this.isPlaying,
    required this.liveFftEnabled,
    required this.style,
    required this.colorTheme,
    required this.accent,
    required this.sensitivity,
    required this.glowEnabled,
    required this.rotateArtwork,
    required this.artwork,
    required this.artworkSize,
    this.onFftStatusChanged,
  });

  @override
  State<AlbumVisualizerFrame> createState() => _AlbumVisualizerFrameState();
}

class _AlbumVisualizerFrameState extends State<AlbumVisualizerFrame>
    with TickerProviderStateMixin {
  late final AnimationController _animCtrl;
  late final AnimationController _rotateCtrl;

  StreamSubscription<VisualizerFrame>? _sub;
  VisualizerFrame _currentFrame = VisualizerFrame.idle;
  final List<double> _peaks = List<double>.filled(48, 0.0);
  bool _fftActive = false;
  bool _hasReceivedFftData = false;
  double _timeSec = 0.0;
  DateTime _lastTick = DateTime.now();

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 16),
    )..addListener(_onFrameTick);
    _rotateCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    );
    _syncPlaybackState();
  }

  @override
  void didUpdateWidget(covariant AlbumVisualizerFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying ||
        oldWidget.liveFftEnabled != widget.liveFftEnabled ||
        oldWidget.audioSessionId != widget.audioSessionId ||
        oldWidget.style != widget.style ||
        oldWidget.rotateArtwork != widget.rotateArtwork) {
      _syncPlaybackState();
    }
  }

  void _onFrameTick() {
    final now = DateTime.now();
    final dt = (now.difference(_lastTick).inMilliseconds / 1000.0).clamp(0.0, 0.06);
    _lastTick = now;

    if (widget.isPlaying) {
      _timeSec += dt;
    }

    // Smoothly decay peak caps
    for (int i = 0; i < _peaks.length; i++) {
      final bin = i < _currentFrame.bins.length ? _currentFrame.bins[i] : 0.0;
      if (bin > _peaks[i]) {
        _peaks[i] = bin;
      } else {
        _peaks[i] = (_peaks[i] - dt * 0.65).clamp(0.0, 1.0);
      }
    }

    // Drive smooth fallback harmonic motion when real FFT isn't streaming yet
    if (!_hasReceivedFftData || !widget.liveFftEnabled) {
      _currentFrame = _computeSyncFrame(dt);
    }

    if (mounted) setState(() {});
  }

  VisualizerFrame _computeSyncFrame(double dt) {
    if (!widget.isPlaying) {
      final nextBins = List<double>.generate(48, (i) {
        final prev = i < _currentFrame.bins.length ? _currentFrame.bins[i] : 0.0;
        return (prev - dt * 1.4).clamp(0.03, 1.0);
      });
      final nextWave = List<double>.generate(64, (i) {
        final prev = i < _currentFrame.wave.length ? _currentFrame.wave[i] : 0.0;
        return prev * (1.0 - (dt * 6.0).clamp(0.0, 1.0));
      });
      final nextBass = (_currentFrame.bass - dt * 1.6).clamp(0.0, 1.0);
      return VisualizerFrame(bins: nextBins, wave: nextWave, bass: nextBass);
    }

    final t = _timeSec;
    final beat = (math.pow((math.sin(t * 4.4) * 0.5 + 0.5), 3.0) * 0.62 +
            math.pow((math.sin(t * 2.2 + 0.8) * 0.5 + 0.5), 2.0) * 0.38)
        .clamp(0.0, 1.0);

    final bins = List<double>.generate(48, (i) {
      final freqPos = i / 47.0;
      final lowBoost = 1.0 - freqPos * 0.42;
      final harmonic =
          math.sin(t * 5.2 + i * 0.42) * 0.25 +
          math.sin(t * 8.1 - i * 0.27) * 0.16 +
          math.cos(t * 3.3 + i * 0.71) * 0.14;
      final raw = (0.28 + beat * 0.48 * lowBoost + harmonic).clamp(0.04, 1.0);
      final prev = i < _currentFrame.bins.length ? _currentFrame.bins[i] : raw;
      return prev * 0.45 + raw * 0.55;
    });

    final wave = List<double>.generate(64, (i) {
      final x = (i / 63.0) * math.pi * 2;
      return (math.sin(x * 3 + t * 7.5) * 0.42 +
              math.sin(x * 6 - t * 5.2) * 0.26 +
              math.cos(x * 2 + t * 3.1) * 0.18) *
          (0.45 + beat * 0.55);
    });

    return VisualizerFrame(bins: bins, wave: wave, bass: beat);
  }

  Future<void> _syncPlaybackState() async {
    final activeStyle = widget.style != VisualizerStyle.off;

    if (activeStyle) {
      if (!_animCtrl.isAnimating) {
        _lastTick = DateTime.now();
        _animCtrl.repeat();
      }
    } else {
      _animCtrl.stop();
    }

    if (widget.isPlaying && widget.rotateArtwork && widget.style.isCircularArtwork) {
      if (!_rotateCtrl.isAnimating) _rotateCtrl.repeat();
    } else {
      _rotateCtrl.stop();
    }

    final shouldUseHardwareFft =
        activeStyle && widget.liveFftEnabled && widget.isPlaying && (widget.audioSessionId ?? 0) > 0;

    if (shouldUseHardwareFft) {
      final granted = await Permission.microphone.isGranted;
      if (!mounted) return;
      if (granted && !_fftActive) {
        final ok = await widget.service.start(widget.audioSessionId!);
        if (!mounted) return;
        if (ok) {
          _fftActive = true;
          await _sub?.cancel();
          _sub = widget.service.frameStream.listen(
            (frame) {
              if (!mounted) return;
              // Detect non-silent real FFT packets
              final energy = frame.bins.fold<double>(0.0, (s, v) => s + v);
              if (energy > 0.05) _hasReceivedFftData = true;
              if (_hasReceivedFftData) {
                _currentFrame = frame;
              }
            },
            onError: (_) {
              _hasReceivedFftData = false;
            },
          );
          widget.onFftStatusChanged?.call(true);
          return;
        }
      }
      if (!granted) {
        await _stopFft();
        widget.onFftStatusChanged?.call(false);
      }
    } else {
      await _stopFft();
    }
  }

  Future<void> _stopFft() async {
    _fftActive = false;
    _hasReceivedFftData = false;
    await _sub?.cancel();
    _sub = null;
    await widget.service.stop();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    _rotateCtrl.dispose();
    _sub?.cancel();
    widget.service.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final artSize = widget.artworkSize;
    final outerSize = widget.style == VisualizerStyle.off ? artSize : artSize + 68;
    final colors = VisualizerPalette.colorsFor(widget.colorTheme, widget.accent);
    final isCircular = widget.style.isCircularArtwork;
    final bassScale = widget.style == VisualizerStyle.off
        ? 1.0
        : 1.0 + (_currentFrame.bass * 0.045 * widget.sensitivity).clamp(0.0, 0.075);

    Widget art = widget.artwork;
    if (isCircular) {
      art = ClipOval(
        child: SizedBox(
          width: artSize,
          height: artSize,
          child: art,
        ),
      );
      if (widget.rotateArtwork) {
        art = RotationTransition(turns: _rotateCtrl, child: art);
      }
    } else {
      art = SizedBox(width: artSize, height: artSize, child: art);
    }

    return SizedBox(
      width: outerSize,
      height: outerSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (widget.style != VisualizerStyle.off)
            Positioned.fill(
              child: CustomPaint(
                painter: AlbumVisualizerPainter(
                  style: widget.style,
                  frame: _currentFrame,
                  peaks: _peaks,
                  artworkSize: artSize,
                  colors: colors,
                  sensitivity: widget.sensitivity,
                  glowEnabled: widget.glowEnabled,
                  phase: _timeSec,
                ),
              ),
            ),
          Transform.scale(
            scale: bassScale,
            child: art,
          ),
        ],
      ),
    );
  }
}

class AlbumVisualizerPainter extends CustomPainter {
  final VisualizerStyle style;
  final VisualizerFrame frame;
  final List<double> peaks;
  final double artworkSize;
  final List<Color> colors;
  final double sensitivity;
  final bool glowEnabled;
  final double phase;

  const AlbumVisualizerPainter({
    required this.style,
    required this.frame,
    required this.peaks,
    required this.artworkSize,
    required this.colors,
    required this.sensitivity,
    required this.glowEnabled,
    required this.phase,
  });

  double _bin(int idx, int total) {
    if (frame.bins.isEmpty) return 0.04;
    final mapped = ((idx / math.max(1, total)) * frame.bins.length).floor() % frame.bins.length;
    return (frame.bins[mapped] * sensitivity).clamp(0.04, 1.0);
  }

  double _peak(int idx, int total) {
    if (peaks.isEmpty) return 0.04;
    final mapped = ((idx / math.max(1, total)) * peaks.length).floor() % peaks.length;
    return (peaks[mapped] * sensitivity).clamp(0.04, 1.0);
  }

  double _wave(int idx, int total) {
    if (frame.wave.isEmpty) return 0.0;
    final mapped = ((idx / math.max(1, total)) * frame.wave.length).floor() % frame.wave.length;
    return (frame.wave[mapped] * sensitivity).clamp(-1.0, 1.0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    switch (style) {
      case VisualizerStyle.frame:
        _paintFourSideFrame(canvas, size);
        break;
      case VisualizerStyle.radial:
        _paintRadialHalo(canvas, size);
        break;
      case VisualizerStyle.circularWave:
        _paintCircularWave(canvas, size);
        break;
      case VisualizerStyle.particles:
        _paintParticles(canvas, size);
        break;
      case VisualizerStyle.mirror:
        _paintMirrorWings(canvas, size);
        break;
      case VisualizerStyle.waveBottom:
        _paintBottomReflectionBars(canvas, size);
        break;
      case VisualizerStyle.oscilloscope:
        _paintOscilloscopeRibbon(canvas, size);
        break;
      case VisualizerStyle.off:
        break;
    }
  }

  /// 1. Bars hugging ALL 4 sides directly around the rounded-square album art.
  void _paintFourSideFrame(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final half = artworkSize / 2;
    final gap = 6.0;
    final maxBar = ((size.width - artworkSize) / 2 - gap - 2).clamp(10.0, 32.0);
    final perSide = 16;
    final cornerInset = 18.0;
    final span = artworkSize - cornerInset * 2;
    final step = span / (perSide - 1);

    // Subtle glowing border halo around album cover
    final frameRect = Rect.fromCenter(
      center: Offset(cx, cy),
      width: artworkSize + 5,
      height: artworkSize + 5,
    );
    final glowBorder = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..shader = SweepGradient(colors: colors).createShader(frameRect);
    if (glowEnabled) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(frameRect, const Radius.circular(25)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = colors.first.withValues(alpha: 0.16 + frame.bass * 0.22)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(frameRect, const Radius.circular(25)),
      glowBorder,
    );

    final barPaint = Paint()
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < perSide; i++) {
      final t = i / (perSide - 1);
      final sym = ((i - (perSide - 1) / 2).abs() / (perSide / 2)).clamp(0.0, 1.0);
      final magL = _bin(i, perSide);
      final magR = _bin((perSide - 1 - i) + 4, perSide);
      final magT = _bin((sym * 20).round() + 2, 24);
      final magB = _bin((sym * 18).round(), 24);

      final pos = -half + cornerInset + i * step;

      // Left side bars (pointing outward left)
      final xL = cx - half - gap;
      final lenL = 4 + magL * maxBar;
      barPaint.color = VisualizerPalette.sampleColor(colors, t * 0.5);
      canvas.drawLine(Offset(xL, cy + pos), Offset(xL - lenL, cy + pos), barPaint);

      // Right side bars (pointing outward right)
      final xR = cx + half + gap;
      final lenR = 4 + magR * maxBar;
      barPaint.color = VisualizerPalette.sampleColor(colors, 0.5 + t * 0.5);
      canvas.drawLine(Offset(xR, cy + pos), Offset(xR + lenR, cy + pos), barPaint);

      // Top side bars (pointing outward up)
      final yT = cy - half - gap;
      final lenT = 4 + magT * maxBar;
      barPaint.color = VisualizerPalette.sampleColor(colors, (t + 0.25) % 1.0);
      canvas.drawLine(Offset(cx + pos, yT), Offset(cx + pos, yT - lenT), barPaint);

      // Bottom side bars (pointing outward down)
      final yB = cy + half + gap;
      final lenB = 4 + magB * maxBar;
      barPaint.color = VisualizerPalette.sampleColor(colors, (t + 0.75) % 1.0);
      canvas.drawLine(Offset(cx + pos, yB), Offset(cx + pos, yB + lenB), barPaint);
    }
  }

  /// 2. 360° radiating spectrum rays around circular artwork.
  void _paintRadialHalo(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final innerR = artworkSize / 2 + 8;
    final maxBar = ((size.width - artworkSize) / 2 - 10).clamp(12.0, 32.0);
    const barCount = 56;

    if (glowEnabled) {
      canvas.drawCircle(
        center,
        innerR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..color = colors.first.withValues(alpha: 0.16 + frame.bass * 0.28)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
    }

    canvas.drawCircle(
      center,
      innerR - 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..shader = SweepGradient(colors: colors).createShader(
          Rect.fromCircle(center: center, radius: innerR),
        ),
    );

    final paint = Paint()
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < barCount; i++) {
      final t = i / barCount;
      // Mirror spectrum around left/right halves for balanced symmetry
      final mirrorIdx = i < barCount ~/ 2 ? i : barCount - 1 - i;
      final mag = _bin(mirrorIdx, barCount ~/ 2);
      final pk = _peak(mirrorIdx, barCount ~/ 2);
      final angle = t * math.pi * 2 - math.pi / 2;
      final len = 4.0 + mag * maxBar;

      final p0 = Offset(
        center.dx + math.cos(angle) * innerR,
        center.dy + math.sin(angle) * innerR,
      );
      final p1 = Offset(
        center.dx + math.cos(angle) * (innerR + len),
        center.dy + math.sin(angle) * (innerR + len),
      );

      paint.color = VisualizerPalette.sampleColor(colors, t);
      canvas.drawLine(p0, p1, paint);

      // Peak tip dot
      if (pk > mag + 0.05) {
        final pd = Offset(
          center.dx + math.cos(angle) * (innerR + 4 + pk * maxBar),
          center.dy + math.sin(angle) * (innerR + 4 + pk * maxBar),
        );
        canvas.drawCircle(pd, 1.8, Paint()..color = Colors.white.withValues(alpha: 0.75));
      }
    }
  }

  /// 3. Smooth dual-layer fluid neon bezier ring around circular artwork.
  void _paintCircularWave(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseR = artworkSize / 2 + 12;
    final amp = ((size.width - artworkSize) / 2 - 14).clamp(10.0, 24.0);
    const pts = 48;

    Path buildRing(double scale, double phaseShift, double offsetR) {
      final list = <Offset>[];
      for (int i = 0; i < pts; i++) {
        final angle = (i / pts) * math.pi * 2 - math.pi / 2;
        final mirrorIdx = i < pts ~/ 2 ? i : pts - 1 - i;
        final mag = _bin(mirrorIdx, pts ~/ 2);
        final w = math.sin(angle * 4 + phase * 3.0 + phaseShift) * 0.25;
        final r = baseR + offsetR + (mag * amp * scale) + w * 6;
        list.add(Offset(center.dx + math.cos(angle) * r, center.dy + math.sin(angle) * r));
      }
      final path = Path();
      final firstMid = Offset((list.last.dx + list.first.dx) / 2, (list.last.dy + list.first.dy) / 2);
      path.moveTo(firstMid.dx, firstMid.dy);
      for (int i = 0; i < list.length; i++) {
        final cur = list[i];
        final next = list[(i + 1) % list.length];
        final mid = Offset((cur.dx + next.dx) / 2, (cur.dy + next.dy) / 2);
        path.quadraticBezierTo(cur.dx, cur.dy, mid.dx, mid.dy);
      }
      path.close();
      return path;
    }

    final outer = buildRing(1.0, 0.0, 2.0);
    final inner = buildRing(0.65, 1.7, -1.0);
    final rect = Rect.fromCircle(center: center, radius: baseR + amp);
    final shader = SweepGradient(
      colors: colors,
      transform: GradientRotation(phase * 0.5),
    ).createShader(rect);

    if (glowEnabled) {
      canvas.drawPath(
        outer,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..shader = shader
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
    }

    canvas.drawPath(
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = colors.last.withValues(alpha: 0.5),
    );
    canvas.drawPath(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..shader = shader,
    );
  }

  /// 4. Expanding neon bass pulse rings & radial orbiting spark dots.
  void _paintParticles(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseR = artworkSize / 2 + 8;
    final maxOut = ((size.width - artworkSize) / 2 - 8).clamp(12.0, 30.0);

    // Dual expanding shockwave rings synced with bass + phase
    for (int rIdx = 0; rIdx < 2; rIdx++) {
      final p = ((phase * 0.65 + rIdx * 0.5) % 1.0);
      final ringR = baseR + p * (maxOut + 4) + frame.bass * 4;
      final alpha = (1.0 - p) * (0.25 + frame.bass * 0.45);
      canvas.drawCircle(
        center,
        ringR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = VisualizerPalette.sampleColor(colors, p).withValues(alpha: alpha.clamp(0.0, 0.7)),
      );
    }

    // Orbiting reactive spark dots
    const dotCount = 36;
    for (int i = 0; i < dotCount; i++) {
      final t = i / dotCount;
      final mag = _bin(i, dotCount);
      final angle = t * math.pi * 2 + phase * 0.32;
      final radius = baseR + 4 + mag * maxOut;
      final pos = Offset(center.dx + math.cos(angle) * radius, center.dy + math.sin(angle) * radius);
      final dotR = 2.0 + mag * 3.8;
      final color = VisualizerPalette.sampleColor(colors, t);

      if (glowEnabled) {
        canvas.drawCircle(
          pos,
          dotR + 3.5,
          Paint()
            ..color = color.withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
      }
      canvas.drawCircle(pos, dotR, Paint()..color = color);
      canvas.drawCircle(pos, dotR * 0.45, Paint()..color = Colors.white.withValues(alpha: 0.85));
    }
  }

  /// 5. Dual mirrored equalizer wings framing the LEFT and RIGHT sides of the album cover.
  void _paintMirrorWings(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final half = artworkSize / 2;
    final gap = 6.0;
    final maxBar = ((size.width - artworkSize) / 2 - gap - 2).clamp(10.0, 30.0);
    const barCount = 20;
    final span = artworkSize * 0.88;
    final step = span / (barCount - 1);

    final paint = Paint()
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < barCount; i++) {
      final t = i / (barCount - 1);
      final centerBias = 1.0 - ((t - 0.5).abs() * 1.4).clamp(0.0, 0.72);
      final magL = (_bin(i, barCount) * (0.65 + centerBias * 0.55)).clamp(0.04, 1.0);
      final magR = (_bin(barCount - 1 - i, barCount) * (0.65 + centerBias * 0.55)).clamp(0.04, 1.0);
      final y = cy - span / 2 + i * step;

      final colorL = VisualizerPalette.sampleColor(colors, t);
      final colorR = VisualizerPalette.sampleColor(colors, 1.0 - t);

      if (glowEnabled) {
        paint
          ..color = colorL.withValues(alpha: 0.25)
          ..strokeWidth = 7;
        canvas.drawLine(Offset(cx - half - gap, y), Offset(cx - half - gap - 4 - magL * maxBar, y), paint);
        paint.color = colorR.withValues(alpha: 0.25);
        canvas.drawLine(Offset(cx + half + gap, y), Offset(cx + half + gap + 4 + magR * maxBar, y), paint);
      }

      paint
        ..strokeWidth = 3.6
        ..color = colorL;
      canvas.drawLine(Offset(cx - half - gap, y), Offset(cx - half - gap - 4 - magL * maxBar, y), paint);

      paint.color = colorR;
      canvas.drawLine(Offset(cx + half + gap, y), Offset(cx + half + gap + 4 + magR * maxBar, y), paint);
    }
  }

  /// 6. Classic glossy spectrum bars + peak caps + reflection underneath the album cover.
  void _paintBottomReflectionBars(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final bottomEdge = size.height / 2 + artworkSize / 2;
    final avail = ((size.height - artworkSize) / 2).clamp(24.0, 40.0);
    final baselineY = bottomEdge + avail * 0.62;
    const barCount = 28;
    final totalW = artworkSize + 18;
    final gap = 3.0;
    final barW = ((totalW - gap * (barCount - 1)) / barCount).clamp(2.5, 8.0);
    final startX = cx - totalW / 2;

    for (int i = 0; i < barCount; i++) {
      final t = i / (barCount - 1);
      final mag = _bin(i, barCount);
      final pk = _peak(i, barCount);
      final h = (3.0 + mag * (avail * 0.56)).clamp(2.0, avail * 0.65);
      final x = startX + i * (barW + gap);
      final c = VisualizerPalette.sampleColor(colors, t);

      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, baselineY - h, barW, h),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(rect, Paint()..color = c);

      // Peak cap
      final capY = baselineY - (3.0 + pk * (avail * 0.56)).clamp(2.0, avail * 0.65) - 3;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, capY, barW, 2.0), const Radius.circular(1)),
        Paint()..color = Colors.white.withValues(alpha: 0.85),
      );

      // Dim glossy reflection below baseline
      final refH = h * 0.38;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, baselineY + 2, barW, refH),
          const Radius.circular(2),
        ),
        Paint()..color = c.withValues(alpha: 0.24),
      );
    }
  }

  /// 7. Continuous flowing live neon oscilloscope ribbon framing the cover sides & bottom.
  void _paintOscilloscopeRibbon(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final half = artworkSize / 2;
    final bottomY = cy + half + 16;
    final leftX = size.width / 2 - half - 22;
    final rightX = size.width / 2 + half + 22;
    final spanW = rightX - leftX;
    const pts = 48;

    Path buildWavePath(double ampScale, double yShift) {
      final path = Path();
      for (int i = 0; i < pts; i++) {
        final t = i / (pts - 1);
        final x = leftX + t * spanW;
        final w = _wave(i, pts);
        final env = math.sin(t * math.pi); // Taper smoothly at ends
        final y = bottomY + yShift + w * 18 * ampScale * (0.25 + 0.75 * env);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      return path;
    }

    final mainPath = buildWavePath(1.0, 0.0);
    final echoPath = buildWavePath(0.65, 4.0);
    final shader = LinearGradient(colors: colors).createShader(
      Rect.fromLTWH(leftX, bottomY - 22, spanW, 44),
    );

    if (glowEnabled) {
      canvas.drawPath(
        mainPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..shader = shader
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
    }

    canvas.drawPath(
      echoPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = colors.last.withValues(alpha: 0.45),
    );
    canvas.drawPath(
      mainPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = shader,
    );

    // Subtle vertical glowing waveform lines on LEFT & RIGHT sides of album art
    final sideLeft = Path();
    final sideRight = Path();
    final topY = cy - half + 16;
    final sideH = artworkSize - 32;
    for (int i = 0; i < 28; i++) {
      final t = i / 27.0;
      final y = topY + t * sideH;
      final env = math.sin(t * math.pi);
      final wL = _wave(i, 28) * 14 * env;
      final wR = _wave(27 - i, 28) * 14 * env;
      final xL = size.width / 2 - half - 14 + wL;
      final xR = size.width / 2 + half + 14 + wR;
      if (i == 0) {
        sideLeft.moveTo(xL, y);
        sideRight.moveTo(xR, y);
      } else {
        sideLeft.lineTo(xL, y);
        sideRight.lineTo(xR, y);
      }
    }
    final sidePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.3
      ..strokeCap = StrokeCap.round
      ..color = colors.first.withValues(alpha: 0.85);
    canvas.drawPath(sideLeft, sidePaint);
    canvas.drawPath(sideRight, sidePaint..color = colors.last.withValues(alpha: 0.85));
  }

  @override
  bool shouldRepaint(covariant AlbumVisualizerPainter old) => true;
}
