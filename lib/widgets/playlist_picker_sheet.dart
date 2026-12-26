import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/amoled_theme.dart';
import '../providers/playlist_provider.dart';

/// Modal sheet to add one or more tracks to an existing or newly created playlist.
class PlaylistPickerSheet extends StatelessWidget {
  final List<int> trackIds;
  final String? title;

  const PlaylistPickerSheet({
    super.key,
    required this.trackIds,
    this.title,
  });

  static Future<void> show(
    BuildContext context, {
    required List<int> trackIds,
    String? title,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AmoledTheme.surface,
      builder: (_) => PlaylistPickerSheet(trackIds: trackIds, title: title),
    );
  }

  Future<void> _showCreateDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Playlist'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Playlist name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(hintText: 'Description (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (nameCtrl.text.trim().isNotEmpty) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Create & Add'),
          ),
        ],
      ),
    );
    if (created == true && context.mounted) {
      final plProvider = context.read<PlaylistProvider>();
      final pl = await plProvider.createPlaylist(
        name: nameCtrl.text,
        description: descCtrl.text,
        initialTrackIds: trackIds,
      );
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Created "${pl.name}" with ${trackIds.length} track(s)')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final playlists = context.watch<PlaylistProvider>().customPlaylists;
    final accent = Theme.of(context).colorScheme.primary;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
              padding: const EdgeInsets.fromLTRB(20, 16, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title ?? 'Add to Playlist (${trackIds.length})',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AmoledTheme.textPrimary,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _showCreateDialog(context),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('New'),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AmoledTheme.hairline),
            if (playlists.isEmpty)
              Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  children: [
                    Icon(Icons.queue_music_rounded, size: 44, color: accent.withValues(alpha: 0.6)),
                    const SizedBox(height: 10),
                    const Text(
                      'No custom playlists yet',
                      style: TextStyle(color: AmoledTheme.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => _showCreateDialog(context),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Create Playlist'),
                    ),
                  ],
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: playlists.length,
                  itemBuilder: (ctx, i) {
                    final pl = playlists[i];
                    return ListTile(
                      leading: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AmoledTheme.surfaceHigh,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AmoledTheme.hairline),
                        ),
                        child: Icon(Icons.queue_music_rounded, color: accent),
                      ),
                      title: Text(pl.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${pl.trackCount} tracks'),
                      onTap: () async {
                        final added = await context
                            .read<PlaylistProvider>()
                            .addTracksToPlaylist(pl.id, trackIds);
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(
                              content: Text(
                                added > 0
                                    ? 'Added $added track(s) to "${pl.name}"'
                                    : 'Already in "${pl.name}"',
                              ),
                            ),
                          );
                        }
                      },
                    );
                  },
                ),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
