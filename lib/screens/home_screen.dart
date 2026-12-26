import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/amoled_theme.dart';
import '../core/utils/formatters.dart';
import '../models/track.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/artwork_widget.dart';
import '../widgets/sleep_timer_sheet.dart';
import '../widgets/track_options_sheet.dart';
import '../widgets/track_tile.dart';
import 'equalizer_screen.dart';
import 'search_screen.dart';

class HomeScreen extends StatelessWidget {
  final VoidCallback onOpenLibrary;

  const HomeScreen({super.key, required this.onOpenLibrary});

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryProvider>();
    final player = context.watch<PlayerProvider>();
    final settings = context.watch<SettingsProvider>().settings;
    final accent = Theme.of(context).colorScheme.primary;

    final recentlyPlayed = lib.recentlyPlayedTracks.take(10).toList();
    final mostPlayed = lib.mostPlayedTracks.take(10).toList();
    final recentlyAdded = lib.recentlyAddedTracks.take(10).toList();
    final favorites = lib.favoriteTracks.take(10).toList();

    return Scaffold(
      backgroundColor: AmoledTheme.pitchBlack,
      body: RefreshIndicator(
        color: accent,
        backgroundColor: AmoledTheme.surfaceElevated,
        onRefresh: () => lib.scanLibrary(settings),
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              floating: true,
              title: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: accent.withValues(alpha: 0.5)),
                    ),
                    child: Icon(Icons.graphic_eq_rounded, size: 17, color: accent),
                  ),
                  const SizedBox(width: 10),
                  const Text('Obsidian Audio'),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'Search library',
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SearchScreen()),
                  ),
                  icon: const Icon(Icons.search_rounded),
                ),
                IconButton(
                  tooltip: 'Equalizer',
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const EqualizerScreen()),
                  ),
                  icon: const Icon(Icons.equalizer_rounded),
                ),
                IconButton(
                  tooltip: 'Sleep timer',
                  onPressed: () => SleepTimerSheet.show(context),
                  icon: Icon(
                    Icons.bedtime_outlined,
                    color: player.isSleepTimerActive ? accent : null,
                  ),
                ),
              ],
            ),

            if (lib.isScanning)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LinearProgressIndicator(minHeight: 2.5, color: accent),
                      const SizedBox(height: 6),
                      Text(
                        lib.scanStatusMessage,
                        style: const TextStyle(fontSize: 12, color: AmoledTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),

            if (player.isSleepTimerActive)
              SliverToBoxAdapter(
                child: GestureDetector(
                  onTap: () => SleepTimerSheet.show(context),
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: accent.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.bedtime_rounded, size: 18, color: accent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            player.sleepEndOfTrack
                                ? 'Sleep timer: after current track'
                                : 'Sleep timer: ${Formatters.duration(player.sleepRemaining!)} remaining',
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        const Text('Manage', style: TextStyle(fontSize: 12.5, color: AmoledTheme.textSecondary)),
                      ],
                    ),
                  ),
                ),
              ),

            // Library snapshot hero card
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        accent.withValues(alpha: 0.18),
                        AmoledTheme.surface,
                        AmoledTheme.surfaceLowest,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AmoledTheme.hairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _statPill('${lib.tracks.length}', 'Tracks'),
                          const SizedBox(width: 18),
                          _statPill('${lib.albums.length}', 'Albums'),
                          const SizedBox(width: 18),
                          _statPill('${lib.folders.length}', 'Folders'),
                          const Spacer(),
                          Text(
                            Formatters.totalDurationHuman(lib.totalLibraryDuration),
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: lib.tracks.isEmpty
                                  ? null
                                  : () => player.playTracks(lib.tracks, shuffle: true),
                              icon: const Icon(Icons.shuffle_rounded, size: 19),
                              label: const Text('Shuffle All'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            onPressed: lib.isScanning ? null : () => lib.scanLibrary(settings),
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Rescan'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            if (lib.tracks.isEmpty && !lib.isScanning)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.music_off_rounded, size: 54, color: accent.withValues(alpha: 0.55)),
                      const SizedBox(height: 14),
                      const Text(
                        'No local audio files found',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Copy MP3, FLAC, M4A, WAV, or OGG files to your device Music folder, or adjust your minimum track duration filter in Settings.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AmoledTheme.textSecondary, height: 1.45),
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: () => lib.scanLibrary(settings),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Scan Again'),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              if (favorites.isNotEmpty) ...[
                _sectionHeader(context, 'Favorites', '${favorites.length} hearted'),
                _horizontalTrackShelf(context, favorites, player, accent),
              ],
              if (recentlyPlayed.isNotEmpty) ...[
                _sectionHeader(context, 'Recently Played', 'Jump back in'),
                _horizontalTrackShelf(context, recentlyPlayed, player, accent),
              ],
              if (mostPlayed.isNotEmpty) ...[
                _sectionHeader(context, 'Most Played', 'On repeat'),
                SliverList.builder(
                  itemCount: mostPlayed.take(6).length,
                  itemBuilder: (ctx, i) {
                    final t = mostPlayed[i];
                    return TrackTile(
                      track: t,
                      compact: settings.compactTrackRows,
                      showQualityBadge: settings.showQualityBadges,
                      isCurrentTrack: player.currentTrack?.id == t.id,
                      isPlaying: player.isPlaying,
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        margin: const EdgeInsets.only(left: 8),
                        decoration: BoxDecoration(
                          color: AmoledTheme.surfaceHigh,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${t.playCount}×',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      onTap: () => player.playTracks(mostPlayed, startIndex: i),
                      onLongPress: () => TrackOptionsSheet.show(context, t),
                    );
                  },
                ),
              ],
              if (recentlyAdded.isNotEmpty) ...[
                _sectionHeader(
                  context,
                  'Recently Added',
                  'See all',
                  onAction: onOpenLibrary,
                ),
                SliverList.builder(
                  itemCount: recentlyAdded.take(10).length,
                  itemBuilder: (ctx, i) {
                    final t = recentlyAdded[i];
                    return TrackTile(
                      track: t,
                      compact: settings.compactTrackRows,
                      showQualityBadge: settings.showQualityBadges,
                      isCurrentTrack: player.currentTrack?.id == t.id,
                      isPlaying: player.isPlaying,
                      onTap: () => player.playTracks(recentlyAdded, startIndex: i),
                      onMorePressed: () => TrackOptionsSheet.show(context, t),
                    );
                  },
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 110)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statPill(String value, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AmoledTheme.textPrimary,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: AmoledTheme.textSecondary),
        ),
      ],
    );
  }

  SliverToBoxAdapter _sectionHeader(
    BuildContext context,
    String title,
    String actionLabel, {
    VoidCallback? onAction,
  }) {
    final accent = Theme.of(context).colorScheme.primary;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
        child: Row(
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 17.5,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
              ),
            ),
            const Spacer(),
            if (onAction != null)
              InkWell(
                onTap: onAction,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  child: Text(
                    actionLabel,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: accent),
                  ),
                ),
              )
            else
              Text(
                actionLabel,
                style: const TextStyle(fontSize: 12, color: AmoledTheme.textMuted),
              ),
          ],
        ),
      ),
    );
  }

  SliverToBoxAdapter _horizontalTrackShelf(
    BuildContext context,
    List<Track> tracks,
    PlayerProvider player,
    Color accent,
  ) {
    return SliverToBoxAdapter(
      child: SizedBox(
        height: 176,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          itemCount: tracks.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (ctx, i) {
            final t = tracks[i];
            final isActive = player.currentTrack?.id == t.id;
            return GestureDetector(
              onTap: () => player.playTracks(tracks, startIndex: i),
              onLongPress: () => TrackOptionsSheet.show(context, t),
              child: SizedBox(
                width: 128,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ArtworkWidget(
                      artworkPath: t.artworkPath,
                      size: 128,
                      borderRadius: 14,
                      accentColor: accent,
                    ),
                    const SizedBox(height: 7),
                    Text(
                      t.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isActive ? accent : AmoledTheme.textPrimary,
                      ),
                    ),
                    Text(
                      t.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: AmoledTheme.textSecondary),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
