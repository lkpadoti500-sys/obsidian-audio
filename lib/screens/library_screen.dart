import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/amoled_theme.dart';
import '../core/utils/formatters.dart';
import '../models/app_settings.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/artwork_widget.dart';
import '../widgets/track_options_sheet.dart';
import '../widgets/track_tile.dart';
import 'album_detail_screen.dart';
import 'artist_detail_screen.dart';
import 'folder_browser_screen.dart';
import 'genre_detail_screen.dart';
import 'search_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showSortSheet(BuildContext context) {
    final settingsProv = context.read<SettingsProvider>();
    final lib = context.read<LibraryProvider>();
    final accent = Theme.of(context).colorScheme.primary;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AmoledTheme.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (c, setModalState) {
          final s = settingsProv.settings;
          return SafeArea(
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
                  padding: const EdgeInsets.fromLTRB(20, 14, 16, 6),
                  child: Row(
                    children: [
                      const Text(
                        'Sort Songs',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () async {
                          final nextAsc = !s.trackSortAscending;
                          await settingsProv.update((cur) => cur.copyWith(trackSortAscending: nextAsc));
                          lib.applySort(s.trackSortField, nextAsc);
                          setModalState(() {});
                        },
                        icon: Icon(
                          s.trackSortAscending
                              ? Icons.arrow_upward_rounded
                              : Icons.arrow_downward_rounded,
                          size: 18,
                        ),
                        label: Text(s.trackSortAscending ? 'Ascending' : 'Descending'),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AmoledTheme.hairline),
                for (final field in TrackSortField.values)
                  ListTile(
                    dense: true,
                    title: Text(field.label),
                    trailing: s.trackSortField == field
                        ? Icon(Icons.check_rounded, color: accent)
                        : null,
                    onTap: () async {
                      await settingsProv.update((cur) => cur.copyWith(trackSortField: field));
                      lib.applySort(field, s.trackSortAscending);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  ),
                const SizedBox(height: 10),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryProvider>();
    final player = context.watch<PlayerProvider>();
    final settings = context.watch<SettingsProvider>().settings;
    final accent = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: AmoledTheme.pitchBlack,
      appBar: AppBar(
        title: const Text('Library'),
        actions: [
          IconButton(
            tooltip: 'Search',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SearchScreen()),
            ),
            icon: const Icon(Icons.search_rounded),
          ),
          IconButton(
            tooltip: 'Sort songs',
            onPressed: () => _showSortSheet(context),
            icon: const Icon(Icons.sort_rounded),
          ),
          IconButton(
            tooltip: 'Shuffle all songs',
            onPressed: lib.tracks.isEmpty
                ? null
                : () => player.playTracks(lib.tracks, shuffle: true),
            icon: const Icon(Icons.shuffle_rounded),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorColor: accent,
          labelColor: accent,
          unselectedLabelColor: AmoledTheme.textSecondary,
          dividerColor: AmoledTheme.hairline,
          tabs: const [
            Tab(text: 'Songs'),
            Tab(text: 'Albums'),
            Tab(text: 'Artists'),
            Tab(text: 'Genres'),
            Tab(text: 'Folders'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Songs tab
          lib.tracks.isEmpty
              ? const _EmptyTab(icon: Icons.music_note_rounded, message: 'No songs in library')
              : RefreshIndicator(
                  color: accent,
                  onRefresh: () => lib.scanLibrary(settings),
                  child: ListView.builder(
                    padding: const EdgeInsets.only(bottom: 110),
                    itemCount: lib.tracks.length,
                    itemBuilder: (ctx, i) {
                      final t = lib.tracks[i];
                      return TrackTile(
                        track: t,
                        compact: settings.compactTrackRows,
                        showQualityBadge: settings.showQualityBadges,
                        isCurrentTrack: player.currentTrack?.id == t.id,
                        isPlaying: player.isPlaying,
                        onTap: () => player.playTracks(lib.tracks, startIndex: i),
                        onMorePressed: () => TrackOptionsSheet.show(context, t),
                      );
                    },
                  ),
                ),

          // Albums tab
          lib.albums.isEmpty
              ? const _EmptyTab(icon: Icons.album_rounded, message: 'No albums found')
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 110),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.78,
                  ),
                  itemCount: lib.albums.length,
                  itemBuilder: (ctx, i) {
                    final album = lib.albums[i];
                    return GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => AlbumDetailScreen(album: album)),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AmoledTheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AmoledTheme.hairline, width: 0.8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Center(
                                child: LayoutBuilder(
                                  builder: (c, box) => ArtworkWidget(
                                    artworkPath: album.artworkPath,
                                    size: box.maxWidth,
                                    borderRadius: 12,
                                    fallbackIcon: Icons.album_rounded,
                                    accentColor: accent,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 9),
                            Text(
                              album.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${album.artist} • ${album.trackCount}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: AmoledTheme.textSecondary, fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

          // Artists tab
          lib.artists.isEmpty
              ? const _EmptyTab(icon: Icons.person_outline_rounded, message: 'No artists found')
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 110),
                  itemCount: lib.artists.length,
                  itemBuilder: (ctx, i) {
                    final artist = lib.artists[i];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                      leading: ArtworkWidget(
                        artworkPath: artist.artworkPath,
                        size: 50,
                        borderRadius: 25,
                        fallbackIcon: Icons.person_rounded,
                        accentColor: accent,
                      ),
                      title: Text(
                        artist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${artist.albumCount} album${artist.albumCount == 1 ? '' : 's'} • ${artist.trackCount} track${artist.trackCount == 1 ? '' : 's'}',
                        style: const TextStyle(color: AmoledTheme.textSecondary, fontSize: 12.5),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded, color: AmoledTheme.textMuted),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => ArtistDetailScreen(artist: artist)),
                      ),
                    );
                  },
                ),

          // Genres tab
          lib.genres.isEmpty
              ? const _EmptyTab(icon: Icons.category_outlined, message: 'No genres found')
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 110),
                  itemCount: lib.genres.length,
                  itemBuilder: (ctx, i) {
                    final g = lib.genres[i];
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
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.label_rounded, color: accent, size: 20),
                        ),
                        title: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          '${g.trackCount} tracks • ${Formatters.totalDurationHuman(g.totalDuration)}',
                          style: const TextStyle(color: AmoledTheme.textSecondary, fontSize: 12),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded, color: AmoledTheme.textMuted),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => GenreDetailScreen(genre: g)),
                        ),
                      ),
                    );
                  },
                ),

          // Folders tab (embedded real Folder Browser)
          const FolderBrowserScreen(embedded: true),
        ],
      ),
    );
  }
}

class _EmptyTab extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyTab({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 46, color: AmoledTheme.textMuted),
          const SizedBox(height: 10),
          Text(message, style: const TextStyle(color: AmoledTheme.textSecondary)),
        ],
      ),
    );
  }
}
