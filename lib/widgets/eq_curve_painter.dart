import 'package:material_ui/material_ui.dart';

import '../core/theme/amoled_theme.dart';
import '../models/audio_effects_state.dart';

/// Paints a smooth cubic-bezier frequency response curve across the real hardware EQ bands.
class EqCurvePainter extends CustomPainter {
  final List<EqBand> bands;
  final int minLevelMb;
  final int maxLevelMb;
  final Color accent;
  final bool enabled;

  const EqCurvePainter({
    required this.bands,
    required this.minLevelMb,
    required this.maxLevelMb,
    required this.accent,
    required this.enabled,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final centerY = size.height / 2;
    final gridPaint = Paint()
      ..color = AmoledTheme.hairline
      ..strokeWidth = 1;

    // Reference horizontal lines (+max, 0 dB, -min)
    canvas.drawLine(Offset(0, size.height * 0.15), Offset(size.width, size.height * 0.15), gridPaint);
    canvas.drawLine(
      Offset(0, centerY),
      Offset(size.width, centerY),
      Paint()
        ..color = AmoledTheme.textMuted.withValues(alpha: 0.45)
        ..strokeWidth = 1,
    );
    canvas.drawLine(Offset(0, size.height * 0.85), Offset(size.width, size.height * 0.85), gridPaint);

    if (bands.isEmpty) return;

    final span = (maxLevelMb - minLevelMb).clamp(1, 10000);
    final points = <Offset>[];
    final stepX = bands.length == 1 ? 0.0 : size.width / (bands.length - 1);
    for (int i = 0; i < bands.length; i++) {
      final norm = (bands[i].levelMb - minLevelMb) / span; // 0..1
      final x = bands.length == 1 ? size.width / 2 : i * stepX;
      final y = size.height * 0.85 - norm * (size.height * 0.7);
      points.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      linePath.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final activeColor = enabled ? accent : AmoledTheme.textMuted;

    final fillPath = Path.from(linePath)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            activeColor.withValues(alpha: enabled ? 0.32 : 0.10),
            activeColor.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      linePath,
      Paint()
        ..color = activeColor
        ..strokeWidth = 2.6
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    for (final pt in points) {
      canvas.drawCircle(
        pt,
        6,
        Paint()..color = AmoledTheme.surface,
      );
      canvas.drawCircle(
        pt,
        4.2,
        Paint()..color = activeColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant EqCurvePainter old) {
    if (old.enabled != enabled || old.accent != accent || old.bands.length != bands.length) {
      return true;
    }
    for (int i = 0; i < bands.length; i++) {
      if (old.bands[i].levelMb != bands[i].levelMb) return true;
    }
    return false;
  }
}
