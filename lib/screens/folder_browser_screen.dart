import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/amoled_theme.dart';
import '../core/utils/formatters.dart';
import '../models/library_collections.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/mini_player.dart';
import '../widgets/playlist_picker_sheet.dart';
import '../widgets/track_options_sheet.dart';
import '../widgets/track_tile.dart';

class FolderBrowserScreen extends StatefulWidget {
  final bool embedded;

  const FolderBrowserScreen({super.key, this.embedded = false});

  @override
  State<FolderBrowserScreen> createState() => _FolderBrowserScreenState();
}

class _FolderBrowserScreenState extends State<FolderBrowserScreen> {
  bool _treeMode = true;
  final List<String> _navStackPaths = [];

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryProvider>();
    final player = context.watch<PlayerProvider>();
    final settingsProv = context.watch<SettingsProvider>();
    final accent = Theme.of(context).colorScheme.primary;

    final body = lib.folders.isEmpty
        ? const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.folder_off_outlined, size: 46, color: AmoledTheme.textMuted),
                SizedBox(height: 10),
                Text('No audio folders found', style: TextStyle(color: AmoledTheme.textSecondary)),
              ],
            ),
          )
        : Column(
            children: [
              // Mode switch bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(
                  children: [
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: true,
                          icon: Icon(Icons.account_tree_outlined, size: 17),
                          label: Text('Tree'),
                        ),
                        ButtonSegment(
                          value: false,
                          icon: Icon(Icons.folder_outlined, size: 17),
                          label: Text('Flat'),
                        ),
                      ],
                      selected: {_treeMode},
                      onSelectionChanged: (s) {
                        setState(() {
                          _treeMode = s.first;
                          _navStackPaths.clear();
                        });
                      },
                    ),
                    const Spacer(),
                    Text(
                      '${lib.folders.length} folders',
                      style: const TextStyle(fontSize: 12, color: AmoledTheme.textMuted),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _treeMode
                    ? _buildTreeView(context, lib, player, settingsProv, accent)
                    : _buildFlatList(context, lib, player, settingsProv, accent),
              ),
            ],
          );

    if (widget.embedded) return body;

    return Scaffold(
      backgroundColor: AmoledTheme.pitchBlack,
      appBar: AppBar(title: const Text('Folder Browser')),
      body: Column(
        children: [
          Expanded(child: body),
          const MiniPlayer(),
        ],
      ),
    );
  }

  Widget _buildTreeView(
    BuildContext context,
    LibraryProvider lib,
    PlayerProvider player,
    SettingsProvider settingsProv,
    Color accent,
  ) {
    final root = lib.buildDirectoryTree();
    final settings = settingsProv.settings;

    // Resolve current node from navigation stack
    FolderTreeNode current = root;
    final crumbs = <FolderTreeNode>[root];
    for (final path in _navStackPaths) {
      final hit = current.subfolders.where((s) => s.path == path).firstOrNull;
      if (hit != null) {
        current = hit;
        crumbs.add(hit);
      } else {
        break;
      }
    }

    final allHere = current.allTracksRecursive();

    return Column(
      children: [
        // Breadcrumbs
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: crumbs.length,
            separatorBuilder: (_, _) => const Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: AmoledTheme.textMuted,
            ),
            itemBuilder: (ctx, i) {
              final node = crumbs[i];
              final isLast = i == crumbs.length - 1;
              return Center(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    setState(() {
                      if (i == 0) {
                        _navStackPaths.clear();
                      } else {
                        _navStackPaths.removeRange(i, _navStackPaths.length);
                      }
                    });
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Text(
                      node.name,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isLast ? FontWeight.w700 : FontWeight.w500,
                        color: isLast ? accent : AmoledTheme.textSecondary,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (allHere.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
            child: Row(
              children: [
                Text(
                  '${allHere.length} tracks here',
                  style: const TextStyle(fontSize: 12, color: AmoledTheme.textMuted),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => player.playTracks(allHere),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('Play All'),
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                ),
                TextButton.icon(
                  onPressed: () => player.playTracks(allHere, shuffle: true),
                  icon: const Icon(Icons.shuffle_rounded, size: 17),
                  label: const Text('Shuffle'),
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                ),
              ],
            ),
          ),
        const Divider(height: 1, color: AmoledTheme.hairline),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 110),
            children: [
              if (crumbs.length > 1)
                ListTile(
                  leading: const Icon(Icons.drive_folder_upload_rounded, color: AmoledTheme.textSecondary),
                  title: const Text('..  (Up one folder)', style: TextStyle(color: AmoledTheme.textSecondary)),
                  onTap: () => setState(() => _navStackPaths.removeLast()),
                ),
              for (final sub in current.subfolders)
                ListTile(
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: accent.withValues(alpha: 0.3)),
                    ),
                    child: Icon(Icons.folder_rounded, color: accent, size: 22),
                  ),
                  title: Text(sub.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    '${sub.recursiveTrackCount} track${sub.recursiveTrackCount == 1 ? '' : 's'}',
                    style: const TextStyle(color: AmoledTheme.textSecondary, fontSize: 12),
                  ),
                  trailing: _folderMenu(
                    context,
                    folderPath: sub.path,
                    tracks: sub.allTracksRecursive(),
                    lib: lib,
                    player: player,
                    settingsProv: settingsProv,
                  ),
                  onTap: () => setState(() => _navStackPaths.add(sub.path)),
                ),
              for (int i = 0; i < current.directTracks.length; i++)
                TrackTile(
                  track: current.directTracks[i],
                  compact: settings.compactTrackRows,
                  showQualityBadge: settings.showQualityBadges,
                  isCurrentTrack: player.currentTrack?.id == current.directTracks[i].id,
                  isPlaying: player.isPlaying,
                  onTap: () => player.playTracks(current.directTracks, startIndex: i),
                  onMorePressed: () => TrackOptionsSheet.show(context, current.directTracks[i]),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFlatList(
    BuildContext context,
    LibraryProvider lib,
    PlayerProvider player,
    SettingsProvider settingsProv,
    Color accent,
  ) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 110),
      itemCount: lib.folders.length,
      itemBuilder: (ctx, i) {
        final folder = lib.folders[i];
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: AmoledTheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AmoledTheme.hairline, width: 0.7),
          ),
          child: ListTile(
            leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.folder_rounded, color: accent, size: 22),
            ),
            title: Text(folder.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(
              '${folder.trackCount} tracks • ${Formatters.totalDurationHuman(folder.totalDuration)} • ${Formatters.fileSize(folder.totalBytes)}\n${folder.path}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AmoledTheme.textSecondary, fontSize: 11.5),
            ),
            isThreeLine: true,
            trailing: _folderMenu(
              context,
              folderPath: folder.path,
              tracks: folder.tracks,
              lib: lib,
              player: player,
              settingsProv: settingsProv,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => _FolderTracksDetail(folder: folder)),
            ),
          ),
        );
      },
    );
  }

  Widget _folderMenu(
    BuildContext context, {
    required String folderPath,
    required List<dynamic> tracks,
    required LibraryProvider lib,
    required PlayerProvider player,
    required SettingsProvider settingsProv,
  }) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert_rounded, color: AmoledTheme.textSecondary),
      onSelected: (value) async {
        final castTracks = tracks.cast();
        if (value == 'play') {
          await player.playTracks(List.from(castTracks));
        } else if (value == 'shuffle') {
          await player.playTracks(List.from(castTracks), shuffle: true);
        } else if (value == 'queue') {
          await player.addToQueue(List.from(castTracks));
        } else if (value == 'playlist') {
          if (context.mounted) {
            await PlaylistPickerSheet.show(
              context,
              trackIds: [for (final t in castTracks) t.id as int],
              title: 'Add Folder to Playlist',
            );
          }
        } else if (value == 'exclude') {
          await settingsProv.toggleExcludedFolder(folderPath);
          await lib.scanLibrary(settingsProv.settings);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Excluded "$folderPath" from library scan')),
            );
          }
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'play', child: Text('Play folder')),
        PopupMenuItem(value: 'shuffle', child: Text('Shuffle folder')),
        PopupMenuItem(value: 'queue', child: Text('Add to queue')),
        PopupMenuItem(value: 'playlist', child: Text('Add to playlist')),
        PopupMenuItem(value: 'exclude', child: Text('Exclude from scan')),
      ],
    );
  }
}

class _FolderTracksDetail extends StatelessWidget {
  final FolderInfo folder;

  const _FolderTracksDetail({required this.folder});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final settings = context.watch<SettingsProvider>().settings;

    return Scaffold(
      backgroundColor: AmoledTheme.pitchBlack,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(folder.name),
            Text(
              folder.path,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: AmoledTheme.textSecondary, fontWeight: FontWeight.w400),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Shuffle folder',
            onPressed: () => player.playTracks(folder.tracks, shuffle: true),
            icon: const Icon(Icons.shuffle_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: folder.tracks.length,
              itemBuilder: (ctx, i) {
                final t = folder.tracks[i];
                return TrackTile(
                  track: t,
                  compact: settings.compactTrackRows,
                  showQualityBadge: settings.showQualityBadges,
                  isCurrentTrack: player.currentTrack?.id == t.id,
                  isPlaying: player.isPlaying,
                  onTap: () => player.playTracks(folder.tracks, startIndex: i),
                  onMorePressed: () => TrackOptionsSheet.show(context, t),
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
