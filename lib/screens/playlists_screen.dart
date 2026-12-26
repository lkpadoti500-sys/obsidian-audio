import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/amoled_theme.dart';
import '../models/playlist.dart';
import '../providers/library_provider.dart';
import '../providers/playlist_provider.dart';
import 'playlist_detail_screen.dart';

class PlaylistsScreen extends StatelessWidget {
  const PlaylistsScreen({super.key});

  Future<void> _showCreatePlaylistDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final ok = await showDialog<bool>(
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
              if (nameCtrl.text.trim().isNotEmpty) Navigator.pop(ctx, true);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<PlaylistProvider>().createPlaylist(
            name: nameCtrl.text,
            description: descCtrl.text,
          );
    }
  }

  Future<void> _importM3u(BuildContext context) async {
    final lib = context.read<LibraryProvider>();
    final plProv = context.read<PlaylistProvider>();
    try {
      final res = await plProv.importPlaylistM3u(lib.tracks);
      if (!context.mounted || res.playlist == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Imported "${res.playlist!.name}": matched ${res.matchedCount} of ${res.totalEntries} tracks',
          ),
        ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryProvider>();
    final plProv = context.watch<PlaylistProvider>();
    final smart = plProv.smartPlaylists(lib.tracks);
    final custom = plProv.customPlaylists;
    final accent = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: AmoledTheme.pitchBlack,
      appBar: AppBar(
        title: const Text('Playlists'),
        actions: [
          IconButton(
            tooltip: 'Import M3U / M3U8',
            onPressed: () => _importM3u(context),
            icon: const Icon(Icons.file_upload_outlined),
          ),
          IconButton(
            tooltip: 'Create playlist',
            onPressed: () => _showCreatePlaylistDialog(context),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 110),
        children: [
          const Text(
            'Smart Collections',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: AmoledTheme.textSecondary),
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.55,
            ),
            itemCount: smart.length,
            itemBuilder: (ctx, i) {
              final pl = smart[i];
              final icon = switch (pl.id) {
                AppConstants.smartFavoritesId => Icons.favorite_rounded,
                AppConstants.smartRecentlyPlayedId => Icons.history_rounded,
                AppConstants.smartMostPlayedId => Icons.local_fire_department_rounded,
                _ => Icons.new_releases_rounded,
              };
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PlaylistDetailScreen(playlistId: pl.id, smartTitle: pl.name),
                  ),
                ),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AmoledTheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AmoledTheme.hairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(icon, color: accent, size: 22),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pl.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${pl.trackCount} tracks',
                            style: const TextStyle(fontSize: 12, color: AmoledTheme.textSecondary),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              const Text(
                'Your Playlists',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: AmoledTheme.textSecondary),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => _showCreatePlaylistDialog(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (custom.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AmoledTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AmoledTheme.hairline),
              ),
              child: Column(
                children: [
                  Icon(Icons.queue_music_rounded, size: 42, color: accent.withValues(alpha: 0.6)),
                  const SizedBox(height: 10),
                  const Text(
                    'No custom playlists yet',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Create a playlist or import an offline .m3u / .m3u8 file.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AmoledTheme.textSecondary, fontSize: 12.5),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FilledButton.icon(
                        onPressed: () => _showCreatePlaylistDialog(context),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Create'),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: () => _importM3u(context),
                        icon: const Icon(Icons.file_upload_outlined, size: 18),
                        label: const Text('Import M3U'),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
            for (final pl in custom) _customPlaylistCard(context, pl, accent, plProv),
        ],
      ),
    );
  }

  Widget _customPlaylistCard(
    BuildContext context,
    PlaylistModel pl,
    Color accent,
    PlaylistProvider plProv,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AmoledTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AmoledTheme.hairline),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: accent.withValues(alpha: 0.3)),
          ),
          child: Icon(Icons.queue_music_rounded, color: accent),
        ),
        title: Text(pl.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
          pl.description.isNotEmpty
              ? '${pl.trackCount} tracks • ${pl.description}'
              : '${pl.trackCount} tracks',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AmoledTheme.textSecondary, fontSize: 12),
        ),
        trailing: PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert_rounded, color: AmoledTheme.textSecondary),
          onSelected: (value) async {
            if (value == 'duplicate') {
              await plProv.duplicatePlaylist(pl.id);
            } else if (value == 'delete') {
              await plProv.deletePlaylist(pl.id);
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
            PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
        ),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => PlaylistDetailScreen(playlistId: pl.id)),
        ),
      ),
    );
  }
}
