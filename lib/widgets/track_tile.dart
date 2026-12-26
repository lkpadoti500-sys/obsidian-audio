import 'package:material_ui/material_ui.dart';

import '../core/theme/amoled_theme.dart';
import '../core/utils/formatters.dart';
import '../models/track.dart';
import 'artwork_widget.dart';

class TrackTile extends StatelessWidget {
  final Track track;
  final bool isCurrentTrack;
  final bool isPlaying;
  final bool compact;
  final bool showQualityBadge;
  final int? trackNumberOverride;
  final Widget? trailing;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onMorePressed;

  const TrackTile({
    super.key,
    required this.track,
    required this.onTap,
    this.isCurrentTrack = false,
    this.isPlaying = false,
    this.compact = false,
    this.showQualityBadge = true,
    this.trackNumberOverride,
    this.trailing,
    this.onLongPress,
    this.onMorePressed,
  });

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final artSize = compact ? 42.0 : 50.0;

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: compact ? 6 : 9,
        ),
        color: isCurrentTrack ? accent.withValues(alpha: 0.08) : Colors.transparent,
        child: Row(
          children: [
            if (trackNumberOverride != null)
              SizedBox(
                width: 32,
                child: isCurrentTrack
                    ? Icon(
                        isPlaying ? Icons.graphic_eq_rounded : Icons.pause_rounded,
                        color: accent,
                        size: 20,
                      )
                    : Text(
                        trackNumberOverride.toString(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AmoledTheme.textMuted,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
              )
            else
              Stack(
                alignment: Alignment.center,
                children: [
                  ArtworkWidget(
                    artworkPath: track.artworkPath,
                    size: artSize,
                    borderRadius: 10,
                    accentColor: accent,
                  ),
                  if (isCurrentTrack)
                    Container(
                      width: artSize,
                      height: artSize,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.58),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: accent, width: 1.2),
                      ),
                      child: Icon(
                        isPlaying ? Icons.graphic_eq_rounded : Icons.pause_rounded,
                        color: accent,
                        size: 22,
                      ),
                    ),
                ],
              ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 14 : 15,
                      fontWeight: isCurrentTrack ? FontWeight.w700 : FontWeight.w500,
                      color: isCurrentTrack ? accent : AmoledTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (showQualityBadge && track.isLossless) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.35),
                              width: 0.6,
                            ),
                          ),
                          child: Text(
                            track.codec,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: accent,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                      Expanded(
                        child: Text(
                          '${track.artist} • ${track.album}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AmoledTheme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (track.isFavorite)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Icon(Icons.favorite_rounded, size: 14, color: accent),
              ),
            Text(
              Formatters.duration(track.duration),
              style: const TextStyle(
                fontSize: 12,
                color: AmoledTheme.textMuted,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            if (trailing != null)
              trailing!
            else if (onMorePressed != null)
              IconButton(
                onPressed: onMorePressed,
                icon: const Icon(
                  Icons.more_vert_rounded,
                  size: 20,
                  color: AmoledTheme.textSecondary,
                ),
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.only(left: 4),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
          ],
        ),
      ),
    );
  }
}
