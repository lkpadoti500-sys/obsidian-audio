import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/amoled_theme.dart';
import '../core/utils/formatters.dart';
import '../models/library_collections.dart';
import '../providers/player_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/mini_player.dart';
import '../widgets/playlist_picker_sheet.dart';
import '../widgets/track_options_sheet.dart';
import '../widgets/track_tile.dart';

class GenreDetailScreen extends StatelessWidget {
  final GenreItem genre;

  const GenreDetailScreen({super.key, required this.genre});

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
            Text(genre.name),
            Text(
              '${genre.trackCount} tracks • ${Formatters.totalDurationHuman(genre.totalDuration)}',
              style: const TextStyle(fontSize: 12, color: AmoledTheme.textSecondary, fontWeight: FontWeight.w400),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Add genre tracks to playlist',
            onPressed: () => PlaylistPickerSheet.show(
              context,
              trackIds: genre.tracks.map((t) => t.id).toList(),
              title: 'Add ${genre.name} to Playlist',
            ),
            icon: const Icon(Icons.playlist_add_rounded),
          ),
          IconButton(
            tooltip: 'Shuffle genre',
            onPressed: () => player.playTracks(genre.tracks, shuffle: true),
            icon: const Icon(Icons.shuffle_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: genre.tracks.length,
              itemBuilder: (ctx, i) {
                final t = genre.tracks[i];
                return TrackTile(
                  track: t,
                  compact: settings.compactTrackRows,
                  showQualityBadge: settings.showQualityBadges,
                  isCurrentTrack: player.currentTrack?.id == t.id,
                  isPlaying: player.isPlaying,
                  onTap: () => player.playTracks(genre.tracks, startIndex: i),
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
