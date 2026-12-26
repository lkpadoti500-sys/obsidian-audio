import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/amoled_theme.dart';
import '../providers/player_provider.dart';
import '../screens/now_playing_screen.dart';
import 'artwork_widget.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final track = player.currentTrack;
    if (track == null) return const SizedBox.shrink();

    final accent = Theme.of(context).colorScheme.primary;
    final durMs = player.duration.inMilliseconds;
    final progress = durMs > 0
        ? (player.position.inMilliseconds / durMs).clamp(0.0, 1.0)
        : 0.0;

    return GestureDetector(
      onTap: () => NowPlayingScreen.open(context),
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) < -250) {
          NowPlayingScreen.open(context);
        }
      },
      onHorizontalDragEnd: (details) {
        final v = details.primaryVelocity ?? 0;
        if (v < -300) {
          player.skipNext();
        } else if (v > 300) {
          player.skipPrevious();
        }
      },
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 6),
        decoration: BoxDecoration(
          color: const Color(0xFF101016),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AmoledTheme.hairline, width: 0.9),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.7),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Precision playback progress hairline
            LinearProgressIndicator(
              value: progress,
              minHeight: 2.2,
              backgroundColor: AmoledTheme.surfaceHigh,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
              child: Row(
                children: [
                  ArtworkWidget(
                    artworkPath: track.artworkPath,
                    size: 44,
                    borderRadius: 10,
                    accentColor: accent,
                    heroTag: 'active_artwork',
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AmoledTheme.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AmoledTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: player.toggleFavoriteCurrent,
                    icon: Icon(
                      track.isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 20,
                      color: track.isFavorite ? accent : AmoledTheme.textSecondary,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    onPressed: player.playPause,
                    icon: Icon(
                      player.isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      size: 28,
                      color: AmoledTheme.textPrimary,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    onPressed: player.skipNext,
                    icon: const Icon(
                      Icons.skip_next_rounded,
                      size: 25,
                      color: AmoledTheme.textSecondary,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
