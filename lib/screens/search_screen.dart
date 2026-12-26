import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/amoled_theme.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../providers/playlist_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/artwork_widget.dart';
import '../widgets/mini_player.dart';
import '../widgets/track_options_sheet.dart';
import '../widgets/track_tile.dart';
import 'album_detail_screen.dart';
import 'artist_detail_screen.dart';
import 'playlist_detail_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _ctrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryProvider>();
    final player = context.watch<PlayerProvider>();
    final plProv = context.watch<PlaylistProvider>();
    final settings = context.watch<SettingsProvider>().settings;
    final accent = Theme.of(context).colorScheme.primary;
    final q = _query.trim().toLowerCase();

    final songMatches = q.isEmpty
        ? const []
        : lib.tracks
            .where((t) =>
                t.title.toLowerCase().contains(q) ||
                t.artist.toLowerCase().contains(q) ||
                t.album.toLowerCase().contains(q) ||
                t.genre.toLowerCase().contains(q))
            .take(50)
            .toList();

    final albumMatches = q.isEmpty
        ? const []
        : lib.albums
            .where((a) =>
                a.name.toLowerCase().contains(q) ||
                a.artist.toLowerCase().contains(q))
            .take(12)
            .toList();

    final artistMatches = q.isEmpty
        ? const []
        : lib.artists
            .where((a) => a.name.toLowerCase().contains(q))
            .take(12)
            .toList();

    final playlistMatches = q.isEmpty
        ? const []
        : plProv.customPlaylists
            .where((p) => p.name.toLowerCase().contains(q))
            .take(10)
            .toList();

    return Scaffold(
      backgroundColor: AmoledTheme.pitchBlack,
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _ctrl,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search songs, albums, artists, playlists…',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            fillColor: Colors.transparent,
            suffixIcon: _query.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () {
                      _ctrl.clear();
                      setState(() => _query = '');
                    },
                  )
                : null,
          ),
          onChanged: (v) => setState(() => _query = v),
          onSubmitted: (v) {
            if (v.trim().isNotEmpty) lib.addSearchHistory(v);
          },
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: q.isEmpty
                ? _buildHistory(lib, accent)
                : (songMatches.isEmpty &&
                        albumMatches.isEmpty &&
                        artistMatches.isEmpty &&
                        playlistMatches.isEmpty)
                    ? const Center(
                        child: Text(
                          'No matching offline results',
                          style: TextStyle(color: AmoledTheme.textSecondary),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.only(bottom: 24),
                        children: [
                          if (artistMatches.isNotEmpty) ...[
                            _heading('Artists'),
                            for (final a in artistMatches)
                              ListTile(
                                leading: ArtworkWidget(
                                  artworkPath: a.artworkPath,
                                  size: 44,
                                  borderRadius: 22,
                                  fallbackIcon: Icons.person_rounded,
                                  accentColor: accent,
                                ),
                                title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: Text('${a.trackCount} tracks'),
                                onTap: () {
                                  lib.addSearchHistory(_query);
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => ArtistDetailScreen(artist: a)),
                                  );
                                },
                              ),
                          ],
                          if (albumMatches.isNotEmpty) ...[
                            _heading('Albums'),
                            for (final a in albumMatches)
                              ListTile(
                                leading: ArtworkWidget(
                                  artworkPath: a.artworkPath,
                                  size: 44,
                                  borderRadius: 8,
                                  fallbackIcon: Icons.album_rounded,
                                  accentColor: accent,
                                ),
                                title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: Text('${a.artist} • ${a.trackCount} tracks'),
                                onTap: () {
                                  lib.addSearchHistory(_query);
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => AlbumDetailScreen(album: a)),
                                  );
                                },
                              ),
                          ],
                          if (playlistMatches.isNotEmpty) ...[
                            _heading('Playlists'),
                            for (final p in playlistMatches)
                              ListTile(
                                leading: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(Icons.queue_music_rounded, color: accent),
                                ),
                                title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: Text('${p.trackCount} tracks'),
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => PlaylistDetailScreen(playlistId: p.id)),
                                ),
                              ),
                          ],
                          if (songMatches.isNotEmpty) ...[
                            _heading('Songs (${songMatches.length})'),
                            for (int i = 0; i < songMatches.length; i++)
                              TrackTile(
                                track: songMatches[i],
                                compact: settings.compactTrackRows,
                                showQualityBadge: settings.showQualityBadges,
                                isCurrentTrack: player.currentTrack?.id == songMatches[i].id,
                                isPlaying: player.isPlaying,
                                onTap: () {
                                  lib.addSearchHistory(_query);
                                  player.playTracks(List.from(songMatches), startIndex: i);
                                },
                                onMorePressed: () => TrackOptionsSheet.show(context, songMatches[i]),
                              ),
                          ],
                        ],
                      ),
          ),
          const MiniPlayer(),
        ],
      ),
    );
  }

  Widget _heading(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: AmoledTheme.textSecondary,
        ),
      ),
    );
  }

  Widget _buildHistory(LibraryProvider lib, Color accent) {
    if (lib.searchHistory.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_rounded, size: 48, color: accent.withValues(alpha: 0.4)),
            const SizedBox(height: 10),
            const Text(
              'Instant offline library search',
              style: TextStyle(color: AmoledTheme.textSecondary),
            ),
          ],
        ),
      );
    }

    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 6),
          child: Row(
            children: [
              const Text(
                'Recent Searches',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AmoledTheme.textSecondary),
              ),
              const Spacer(),
              TextButton(
                onPressed: lib.clearSearchHistory,
                child: const Text('Clear all'),
              ),
            ],
          ),
        ),
        for (final item in lib.searchHistory)
          ListTile(
            leading: const Icon(Icons.history_rounded, color: AmoledTheme.textMuted, size: 20),
            title: Text(item),
            trailing: IconButton(
              icon: const Icon(Icons.close_rounded, size: 18, color: AmoledTheme.textMuted),
              onPressed: () => lib.removeSearchHistory(item),
            ),
            onTap: () {
              _ctrl.text = item;
              setState(() => _query = item);
            },
          ),
      ],
    );
  }
}
