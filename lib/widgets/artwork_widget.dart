import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/theme/amoled_theme.dart';

/// Displays cached offline album artwork with a refined geometric AMOLED fallback.
class ArtworkWidget extends StatelessWidget {
  final String? artworkPath;
  final double size;
  final double borderRadius;
  final IconData fallbackIcon;
  final Color? accentColor;
  final String? heroTag;

  const ArtworkWidget({
    super.key,
    required this.artworkPath,
    required this.size,
    this.borderRadius = 10,
    this.fallbackIcon = Icons.music_note_rounded,
    this.accentColor,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final accent = accentColor ?? Theme.of(context).colorScheme.primary;
    final hasFile = artworkPath != null && artworkPath!.isNotEmpty;

    Widget content;
    if (hasFile) {
      content = Image.file(
        File(artworkPath!),
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * 2.5).round().clamp(120, 1024),
        errorBuilder: (_, _, _) => _fallback(accent),
        gaplessPlayback: true,
      );
    } else {
      content = _fallback(accent);
    }

    final clipped = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(width: size, height: size, child: content),
    );

    if (heroTag != null) {
      return Hero(tag: heroTag!, child: clipped);
    }
    return clipped;
  }

  Widget _fallback(Color accent) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AmoledTheme.surfaceHigh,
            AmoledTheme.surface,
            accent.withValues(alpha: 0.16),
          ],
        ),
        border: Border.all(color: AmoledTheme.hairline, width: 0.7),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Center(
        child: Icon(
          fallbackIcon,
          size: (size * 0.42).clamp(16, 84),
          color: accent.withValues(alpha: 0.75),
        ),
      ),
    );
  }
}
