import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/amoled_theme.dart';
import '../core/utils/formatters.dart';
import '../models/track.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../screens/album_detail_screen.dart';
import '../screens/artist_detail_screen.dart';
import '../screens/lyrics_screen.dart';
import '../services/native_media_service.dart';
import 'artwork_widget.dart';
import 'playlist_picker_sheet.dart';

/// Complete real action sheet for any local track.
class TrackOptionsSheet extends StatelessWidget {
  final Track track;
  final VoidCallback? onRemovedFromPlaylist;

  const TrackOptionsSheet({
    super.key,
    required this.track,
    this.onRemovedFromPlaylist,
  });

  static Future<void> show(
    BuildContext context,
    Track track, {
    VoidCallback? onRemovedFromPlaylist,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AmoledTheme.surface,
      builder: (_) => TrackOptionsSheet(
        track: track,
        onRemovedFromPlaylist: onRemovedFromPlaylist,
      ),
    );
  }

  Future<void> _showTrackInfo(BuildContext context) async {
    final media = context.read<NativeMediaService>();
    showDialog<void>(
      context: context,
      builder: (ctx) => FutureBuilder<Map<String, dynamic>>(
        future: media.getTrackDetails(
          filePath: track.filePath,
          contentUri: track.contentUri,
        ),
        builder: (c, snap) {
          final details = snap.data ?? {};
          final bitrate = (details['bitrateKbps'] as int?) ?? track.bitrateKbps;
          final sampleRate = details['sampleRateHz'] as int?;
          final bits = details['bitsPerSample'] as int?;
          final rows = <MapEntry<String, String>>[
            MapEntry('Title', track.title),
            MapEntry('Artist', track.artist),
            MapEntry('Album', track.album),
            MapEntry('Genre', track.genre),
            if (track.year > 0) MapEntry('Year', track.year.toString()),
            if (track.trackNumber > 0) MapEntry('Track', '${track.trackNumber} (Disc ${track.discNumber})'),
            if (track.composer.isNotEmpty) MapEntry('Composer', track.composer),
            MapEntry('Format', track.codec),
            if (bitrate > 0) MapEntry('Bitrate', '$bitrate kbps'),
            if (sampleRate != null && sampleRate > 0)
              MapEntry('Sample Rate', Formatters.sampleRate(sampleRate)),
            if (bits != null && bits > 0) MapEntry('Bit Depth', '$bits-bit'),
            MapEntry('Duration', Formatters.duration(track.duration)),
            MapEntry('File Size', Formatters.fileSize(track.sizeBytes)),
            MapEntry('Plays', track.playCount.toString()),
            MapEntry('Location', track.filePath.isNotEmpty ? track.filePath : track.contentUri),
          ];

          return AlertDialog(
            title: const Text('Track Info & Audio Details'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (snap.connectionState == ConnectionState.waiting)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: LinearProgressIndicator(minHeight: 2),
                      ),
                    for (final entry in rows)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 96,
                              child: Text(
                                entry.key,
                                style: const TextStyle(
                                  color: AmoledTheme.textMuted,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            Expanded(
                              child: SelectableText(
                                entry.value,
                                style: const TextStyle(
                                  color: AmoledTheme.textPrimary,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Audio File?'),
        content: Text(
          'This will permanently delete "${track.title}" from your device storage.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AmoledTheme.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final lib = context.read<LibraryProvider>();
    final res = await lib.deleteTrack(track);
    if (!context.mounted) return;
    if (res.deleted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Deleted "${track.title}"')),
      );
    } else if (res.pendingIntent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Confirm deletion in the Android system dialog.')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete: ${res.reason ?? "Permission denied"}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final liveTrack = context.watch<LibraryProvider>().findById(track.id) ?? track;

    return SafeArea(
      child: SingleChildScrollView(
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
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
              child: Row(
                children: [
                  ArtworkWidget(
                    artworkPath: liveTrack.artworkPath,
                    size: 52,
                    borderRadius: 12,
                    accentColor: accent,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          liveTrack.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${liveTrack.artist} • ${liveTrack.album}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AmoledTheme.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          liveTrack.qualityBadge,
                          style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AmoledTheme.hairline),
            _item(
              context,
              icon: Icons.playlist_play_rounded,
              label: 'Play Next',
              onTap: () async {
                Navigator.pop(context);
                await context.read<PlayerProvider>().playNext(liveTrack);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Will play "${liveTrack.title}" next')),
                  );
                }
              },
            ),
            _item(
              context,
              icon: Icons.add_to_queue_rounded,
              label: 'Add to Queue',
              onTap: () async {
                Navigator.pop(context);
                await context.read<PlayerProvider>().addToQueue([liveTrack]);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Added "${liveTrack.title}" to queue')),
                  );
                }
              },
            ),
            _item(
              context,
              icon: liveTrack.isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              iconColor: liveTrack.isFavorite ? accent : null,
              label: liveTrack.isFavorite ? 'Remove from Favorites' : 'Add to Favorites',
              onTap: () async {
                Navigator.pop(context);
                final updated = await context.read<LibraryProvider>().toggleFavorite(liveTrack.id);
                if (updated != null && context.mounted) {
                  context.read<PlayerProvider>().handler.updateTrackMetadataInQueue(updated);
                }
              },
            ),
            _item(
              context,
              icon: Icons.playlist_add_rounded,
              label: 'Add to Playlist',
              onTap: () {
                Navigator.pop(context);
                PlaylistPickerSheet.show(context, trackIds: [liveTrack.id]);
              },
            ),
            if (onRemovedFromPlaylist != null)
              _item(
                context,
                icon: Icons.playlist_remove_rounded,
                label: 'Remove from this Playlist',
                iconColor: AmoledTheme.warning,
                onTap: () {
                  Navigator.pop(context);
                  onRemovedFromPlaylist!();
                },
              ),
            _item(
              context,
              icon: Icons.lyrics_outlined,
              label: 'Lyrics',
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => LyricsScreen(track: liveTrack)),
                );
              },
            ),
            _item(
              context,
              icon: Icons.album_rounded,
              label: 'Go to Album',
              onTap: () {
                final lib = context.read<LibraryProvider>();
                final album = lib.albums
                    .where((a) => a.albumId == liveTrack.albumId && a.name == liveTrack.album)
                    .firstOrNull;
                Navigator.pop(context);
                if (album != null) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => AlbumDetailScreen(album: album)),
                  );
                }
              },
            ),
            _item(
              context,
              icon: Icons.person_outline_rounded,
              label: 'Go to Artist',
              onTap: () {
                final lib = context.read<LibraryProvider>();
                final artist = lib.artists
                    .where((a) => a.name == liveTrack.artist)
                    .firstOrNull;
                Navigator.pop(context);
                if (artist != null) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ArtistDetailScreen(artist: artist)),
                  );
                }
              },
            ),
            _item(
              context,
              icon: Icons.info_outline_rounded,
              label: 'Track Info & Audio Details',
              onTap: () {
                Navigator.pop(context);
                _showTrackInfo(context);
              },
            ),
            _item(
              context,
              icon: Icons.notifications_active_outlined,
              label: 'Set as Ringtone',
              onTap: () async {
                final media = context.read<NativeMediaService>();
                Navigator.pop(context);
                final res = await media.setAsRingtone(liveTrack.id);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        res.ok
                            ? '"${liveTrack.title}" set as ringtone'
                            : res.needsPermission
                                ? 'Grant "Modify system settings" permission and try again'
                                : 'Could not set ringtone',
                      ),
                    ),
                  );
                }
              },
            ),
            _item(
              context,
              icon: Icons.delete_outline_rounded,
              iconColor: AmoledTheme.danger,
              label: 'Delete from Device',
              onTap: () {
                Navigator.pop(context);
                _confirmDelete(context);
              },
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _item(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? iconColor,
  }) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 1),
      leading: Icon(icon, size: 22, color: iconColor ?? AmoledTheme.textSecondary),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 14.5,
          color: iconColor == AmoledTheme.danger ? AmoledTheme.danger : AmoledTheme.textPrimary,
          fontWeight: FontWeight.w500,
        ),
      ),
      onTap: onTap,
    );
  }
}
