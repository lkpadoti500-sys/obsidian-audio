import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/amoled_theme.dart';
import '../core/utils/formatters.dart';
import '../models/library_collections.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/artwork_widget.dart';
import '../widgets/mini_player.dart';
import '../widgets/track_options_sheet.dart';
import '../widgets/track_tile.dart';
import 'album_detail_screen.dart';

class ArtistDetailScreen extends StatelessWidget {
  final ArtistItem artist;

  const ArtistDetailScreen({super.key, required this.artist});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final lib = context.watch<LibraryProvider>();
    final settings = context.watch<SettingsProvider>().settings;
    final accent = Theme.of(context).colorScheme.primary;
    final artistAlbums = lib.albums
        .where((a) => a.tracks.any((t) => t.artist == artist.name))
        .toList();

    return Scaffold(
      backgroundColor: AmoledTheme.pitchBlack,
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverAppBar(
                  expandedHeight: 240,
                  pinned: true,
                  backgroundColor: AmoledTheme.pitchBlack,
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
                      padding: const EdgeInsets.fromLTRB(20, 72, 20, 16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          ArtworkWidget(
                            artworkPath: artist.artworkPath,
                            size: 112,
                            borderRadius: 56,
                            fallbackIcon: Icons.person_rounded,
                            accentColor: accent,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            artist.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${artist.albumCount} albums • ${artist.trackCount} tracks • ${Formatters.totalDurationHuman(artist.totalDuration)}',
                            style: const TextStyle(fontSize: 12.5, color: AmoledTheme.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => player.playTracks(artist.tracks),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Play All'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => player.playTracks(artist.tracks, shuffle: true),
                            icon: const Icon(Icons.shuffle_rounded),
                            label: const Text('Shuffle'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (artistAlbums.isNotEmpty) ...[
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16, 4, 16, 10),
                      child: Text('Albums', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 162,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        scrollDirection: Axis.horizontal,
                        itemCount: artistAlbums.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (ctx, i) {
                          final a = artistAlbums[i];
                          return GestureDetector(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => AlbumDetailScreen(album: a)),
                            ),
                            child: SizedBox(
                              width: 120,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ArtworkWidget(
                                    artworkPath: a.artworkPath,
                                    size: 120,
                                    borderRadius: 12,
                                    fallbackIcon: Icons.album_rounded,
                                    accentColor: accent,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    a.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: Text('Songs', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
                  ),
                ),
                SliverList.builder(
                  itemCount: artist.tracks.length,
                  itemBuilder: (ctx, i) {
                    final t = artist.tracks[i];
                    return TrackTile(
                      track: t,
                      compact: settings.compactTrackRows,
                      showQualityBadge: settings.showQualityBadges,
                      isCurrentTrack: player.currentTrack?.id == t.id,
                      isPlaying: player.isPlaying,
                      onTap: () => player.playTracks(artist.tracks, startIndex: i),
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
