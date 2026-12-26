import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/amoled_theme.dart';
import '../core/utils/formatters.dart';
import '../models/library_collections.dart';
import '../providers/player_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/artwork_widget.dart';
import '../widgets/mini_player.dart';
import '../widgets/playlist_picker_sheet.dart';
import '../widgets/track_options_sheet.dart';
import '../widgets/track_tile.dart';

class AlbumDetailScreen extends StatelessWidget {
  final AlbumItem album;

  const AlbumDetailScreen({super.key, required this.album});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final settings = context.watch<SettingsProvider>().settings;
    final accent = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: AmoledTheme.pitchBlack,
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverAppBar(
                  expandedHeight: 280,
                  pinned: true,
                  backgroundColor: AmoledTheme.pitchBlack,
                  actions: [
                    IconButton(
                      tooltip: 'Add album to playlist',
                      onPressed: () => PlaylistPickerSheet.show(
                        context,
                        trackIds: album.tracks.map((t) => t.id).toList(),
                        title: 'Add Album to Playlist',
                      ),
                      icon: const Icon(Icons.playlist_add_rounded),
                    ),
                  ],
                  flexibleSpace: FlexibleSpaceBar(
                    background: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            accent.withValues(alpha: 0.22),
                            AmoledTheme.pitchBlack,
                          ],
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(20, 76, 20, 16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          ArtworkWidget(
                            artworkPath: album.artworkPath,
                            size: 140,
                            borderRadius: 18,
                            fallbackIcon: Icons.album_rounded,
                            accentColor: accent,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            album.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${album.artist}${album.year > 0 ? " • ${album.year}" : ""} • ${album.trackCount} tracks • ${Formatters.totalDurationHuman(album.totalDuration)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12.5, color: AmoledTheme.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => player.playTracks(album.tracks),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Play All'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => player.playTracks(album.tracks, shuffle: true),
                            icon: const Icon(Icons.shuffle_rounded),
                            label: const Text('Shuffle'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverList.builder(
                  itemCount: album.tracks.length,
                  itemBuilder: (ctx, i) {
                    final t = album.tracks[i];
                    return TrackTile(
                      track: t,
                      trackNumberOverride: t.trackNumber > 0 ? t.trackNumber : i + 1,
                      compact: settings.compactTrackRows,
                      showQualityBadge: settings.showQualityBadges,
                      isCurrentTrack: player.currentTrack?.id == t.id,
                      isPlaying: player.isPlaying,
                      onTap: () => player.playTracks(album.tracks, startIndex: i),
                      onMorePressed: () => TrackOptionsSheet.show(context, t),
                    );
                  },
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          ),
          const MiniPlayer(),
        ],
      ),
    );
  }
}
