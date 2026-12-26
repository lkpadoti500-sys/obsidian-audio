import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/amoled_theme.dart';
import '../core/utils/formatters.dart';
import '../providers/player_provider.dart';
import '../services/obsidian_audio_handler.dart';
import 'artwork_widget.dart';
import 'playlist_picker_sheet.dart';

class QueueSheet extends StatelessWidget {
  const QueueSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AmoledTheme.surface,
      builder: (_) => const QueueSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final queue = player.queue;
    final currentId = player.currentTrack?.id;
    final accent = Theme.of(context).colorScheme.primary;
    final totalDur = Duration(
      milliseconds: queue.fold<int>(0, (sum, t) => sum + t.durationMs),
    );

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.78,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: AmoledTheme.hairline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Playing Queue',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${queue.length} tracks • ${Formatters.totalDurationHuman(totalDur)}',
                          style: const TextStyle(fontSize: 12.5, color: AmoledTheme.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Shuffle',
                    onPressed: player.toggleShuffle,
                    icon: Icon(
                      Icons.shuffle_rounded,
                      color: player.shuffleEnabled ? accent : AmoledTheme.textSecondary,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Repeat',
                    onPressed: player.cycleRepeatMode,
                    icon: Icon(
                      player.repeatMode == RepeatModeState.one
                          ? Icons.repeat_one_rounded
                          : Icons.repeat_rounded,
                      color: player.repeatMode != RepeatModeState.off
                          ? accent
                          : AmoledTheme.textSecondary,
                    ),
                  ),
                  if (queue.isNotEmpty)
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert_rounded, color: AmoledTheme.textSecondary),
                      onSelected: (value) async {
                        if (value == 'save') {
                          PlaylistPickerSheet.show(
                            context,
                            trackIds: queue.map((t) => t.id).toList(),
                            title: 'Save Queue as Playlist',
                          );
                        } else if (value == 'clear') {
                          Navigator.pop(context);
                          await player.clearQueue();
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'save',
                          child: Text('Save queue to playlist'),
                        ),
                        PopupMenuItem(
                          value: 'clear',
                          child: Text('Clear queue'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const Divider(height: 1, color: AmoledTheme.hairline),
            Expanded(
              child: queue.isEmpty
                  ? const Center(
                      child: Text(
                        'Queue is empty',
                        style: TextStyle(color: AmoledTheme.textSecondary),
                      ),
                    )
                  : ReorderableListView.builder(
                      itemCount: queue.length,
                      onReorderItem: (oldIdx, newIdx) {
                        player.moveQueueItem(oldIdx, newIdx);
                      },
                      itemBuilder: (ctx, i) {
                        final track = queue[i];
                        final isCurrent = track.id == currentId && i == player.handler.currentIndex;
                        return Dismissible(
                          key: ValueKey('q_${track.id}_$i'),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            color: AmoledTheme.danger.withValues(alpha: 0.2),
                            child: const Icon(Icons.delete_outline_rounded, color: AmoledTheme.danger),
                          ),
                          onDismissed: (_) => player.removeQueueItem(i),
                          child: ListTile(
                            tileColor: isCurrent ? accent.withValues(alpha: 0.08) : null,
                            leading: ArtworkWidget(
                              artworkPath: track.artworkPath,
                              size: 44,
                              borderRadius: 8,
                              accentColor: accent,
                            ),
                            title: Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isCurrent ? accent : AmoledTheme.textPrimary,
                                fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                              ),
                            ),
                            subtitle: Text(
                              '${track.artist} • ${Formatters.duration(track.duration)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: AmoledTheme.textSecondary, fontSize: 12),
                            ),
                            trailing: ReorderableDragStartListener(
                              index: i,
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(Icons.drag_handle_rounded, color: AmoledTheme.textMuted),
                              ),
                            ),
                            onTap: () => player.skipToQueueItem(i),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
