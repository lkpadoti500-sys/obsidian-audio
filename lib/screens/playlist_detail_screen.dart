import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/amoled_theme.dart';
import '../core/utils/formatters.dart';
import '../models/track.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../providers/playlist_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/mini_player.dart';
import '../widgets/track_options_sheet.dart';
import '../widgets/track_tile.dart';

class PlaylistDetailScreen extends StatelessWidget {
  final String playlistId;
  final String? smartTitle;

  const PlaylistDetailScreen({
    super.key,
    required this.playlistId,
    this.smartTitle,
  });

  bool get isSmart => smartTitle != null;

  Future<void> _showEditDialog(
    BuildContext context,
    PlaylistProvider plProv,
    String name,
    String desc,
  ) async {
    final nameCtrl = TextEditingController(text: name);
    final descCtrl = TextEditingController(text: desc);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Playlist'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(hintText: 'Name')),
            const SizedBox(height: 12),
            TextField(controller: descCtrl, decoration: const InputDecoration(hintText: 'Description')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (nameCtrl.text.trim().isNotEmpty) Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await plProv.renameOrEditPlaylist(
        playlistId,
        name: nameCtrl.text,
        description: descCtrl.text,
      );
    }
  }

  Future<void> _showMultiTrackPicker(
    BuildContext context,
    List<Track> allTracks,
    List<int> existingIds,
  ) async {
    final selected = <int>{};
    String query = '';
    final result = await showModalBottomSheet<Set<int>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AmoledTheme.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (c, setModalState) {
          final filtered = allTracks.where((t) {
            if (existingIds.contains(t.id)) return false;
            if (query.isEmpty) return true;
            final q = query.toLowerCase();
            return t.title.toLowerCase().contains(q) ||
                t.artist.toLowerCase().contains(q);
          }).toList();

          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(context).size.height * 0.82,
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                    child: Row(
                      children: [
                        Text(
                          'Add Songs (${selected.length})',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                        const Spacer(),
                        FilledButton(
                          onPressed: selected.isEmpty ? null : () => Navigator.pop(ctx, selected),
                          child: const Text('Add'),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'Filter songs…',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                      onChanged: (v) => setModalState(() => query = v),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final t = filtered[i];
                        final checked = selected.contains(t.id);
                        return CheckboxListTile(
                          value: checked,
                          title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
                          onChanged: (v) {
                            setModalState(() {
                              if (v == true) {
                                selected.add(t.id);
                              } else {
                                selected.remove(t.id);
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (result != null && result.isNotEmpty && context.mounted) {
      final added = await context
          .read<PlaylistProvider>()
          .addTracksToPlaylist(playlistId, result.toList());
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added $added song(s)')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryProvider>();
    final plProv = context.watch<PlaylistProvider>();
    final player = context.watch<PlayerProvider>();
    final settings = context.watch<SettingsProvider>().settings;

    final custom = isSmart ? null : plProv.findById(playlistId);
    final title = smartTitle ?? custom?.name ?? 'Playlist';
    final description = custom?.description ?? '';
    final tracks = plProv.resolveTracks(playlistId, lib.tracks);
    final totalDur = Duration(
      milliseconds: tracks.fold<int>(0, (s, t) => s + t.durationMs),
    );

    return Scaffold(
      backgroundColor: AmoledTheme.pitchBlack,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title),
            Text(
              '${tracks.length} tracks • ${Formatters.totalDurationHuman(totalDur)}',
              style: const TextStyle(fontSize: 12, color: AmoledTheme.textSecondary, fontWeight: FontWeight.w400),
            ),
          ],
        ),
        actions: [
          if (!isSmart && custom != null)
            IconButton(
              tooltip: 'Add songs',
              onPressed: () => _showMultiTrackPicker(context, lib.tracks, custom.trackIds),
              icon: const Icon(Icons.add_rounded),
            ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'export') {
                final uri = await plProv.exportPlaylistM3u(
                  playlistName: title,
                  tracks: tracks,
                );
                if (context.mounted && uri != null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Exported "$title.m3u8"')),
                  );
                }
              } else if (value == 'edit' && custom != null) {
                await _showEditDialog(context, plProv, custom.name, custom.description);
              } else if (value == 'duplicate' && custom != null) {
                await plProv.duplicatePlaylist(custom.id);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Duplicated "${custom.name}"')),
                  );
                }
              } else if (value == 'delete' && custom != null) {
                await plProv.deletePlaylist(custom.id);
                if (context.mounted) Navigator.pop(context);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'export', child: Text('Export as .M3U8')),
              if (!isSmart && custom != null) ...const [
                PopupMenuItem(value: 'edit', child: Text('Rename / Edit')),
                PopupMenuItem(value: 'duplicate', child: Text('Duplicate playlist')),
                PopupMenuItem(value: 'delete', child: Text('Delete playlist')),
              ],
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (description.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  description,
                  style: const TextStyle(color: AmoledTheme.textSecondary, fontSize: 13),
                ),
              ),
            ),
          if (tracks.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => player.playTracks(tracks),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Play All'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => player.playTracks(tracks, shuffle: true),
                      icon: const Icon(Icons.shuffle_rounded),
                      label: const Text('Shuffle'),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: tracks.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.music_note_outlined, size: 46, color: AmoledTheme.textMuted),
                        const SizedBox(height: 10),
                        const Text('No tracks in this playlist yet', style: TextStyle(color: AmoledTheme.textSecondary)),
                        if (!isSmart && custom != null) ...[
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () => _showMultiTrackPicker(context, lib.tracks, custom.trackIds),
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Add Songs'),
                          ),
                        ],
                      ],
                    ),
                  )
                : isSmart
                    ? ListView.builder(
                        padding: const EdgeInsets.only(bottom: 24),
                        itemCount: tracks.length,
                        itemBuilder: (ctx, i) {
                          final t = tracks[i];
                          return TrackTile(
                            track: t,
                            compact: settings.compactTrackRows,
                            showQualityBadge: settings.showQualityBadges,
                            isCurrentTrack: player.currentTrack?.id == t.id,
                            isPlaying: player.isPlaying,
                            onTap: () => player.playTracks(tracks, startIndex: i),
                            onMorePressed: () => TrackOptionsSheet.show(context, t),
                          );
                        },
                      )
                    : ReorderableListView.builder(
                        padding: const EdgeInsets.only(bottom: 24),
                        itemCount: tracks.length,
                        onReorderItem: (oldIdx, newIdx) => plProv.reorderTracks(
                          playlistId,
                          oldIdx,
                          newIdx,
                          alreadyAdjusted: true,
                        ),
                        itemBuilder: (ctx, i) {
                          final t = tracks[i];
                          return Dismissible(
                            key: ValueKey('pl_${t.id}_$i'),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              color: AmoledTheme.danger.withValues(alpha: 0.2),
                              child: const Icon(Icons.remove_circle_outline_rounded, color: AmoledTheme.danger),
                            ),
                            onDismissed: (_) => plProv.removeTrackAt(playlistId, i),
                            child: TrackTile(
                              track: t,
                              compact: settings.compactTrackRows,
                              showQualityBadge: settings.showQualityBadges,
                              isCurrentTrack: player.currentTrack?.id == t.id,
                              isPlaying: player.isPlaying,
                              trailing: ReorderableDragStartListener(
                                index: i,
                                child: const Padding(
                                  padding: EdgeInsets.all(6),
                                  child: Icon(Icons.drag_handle_rounded, color: AmoledTheme.textMuted),
                                ),
                              ),
                              onTap: () => player.playTracks(tracks, startIndex: i),
                              onLongPress: () => TrackOptionsSheet.show(
                                context,
                                t,
                                onRemovedFromPlaylist: () => plProv.removeTrackAt(playlistId, i),
                              ),
                            ),
                          );
                        },
                      ),
          ),
          const MiniPlayer(),
        ],
      ),
    );
  }
}
