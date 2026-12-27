import 'dart:io';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/amoled_theme.dart';
import '../core/utils/formatters.dart';
import '../models/app_settings.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../providers/settings_provider.dart';
import '../services/obsidian_audio_handler.dart';
import '../services/visualizer_service.dart';
import '../widgets/album_visualizer.dart';
import '../widgets/artwork_widget.dart';
import '../widgets/playlist_picker_sheet.dart';
import '../widgets/queue_sheet.dart';
import '../widgets/sleep_timer_sheet.dart';
import '../widgets/track_options_sheet.dart';
import '../widgets/visualizer_sheet.dart';
import 'album_detail_screen.dart';
import 'artist_detail_screen.dart';
import 'equalizer_screen.dart';
import 'lyrics_screen.dart';

class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => const NowPlayingScreen(),
        transitionsBuilder: (_, animation, _, child) {
          final curve = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
          return SlideTransition(
            position: Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero).animate(curve),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> {
  double? _dragValueMs;
  bool _hardwareFftActive = false;

  void _showSpeedPitchSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AmoledTheme.surface,
      builder: (ctx) => Consumer<PlayerProvider>(
        builder: (_, player, _) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AmoledTheme.hairline,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Text(
                      'Speed & Pitch',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: player.resetSpeedAndPitch,
                      child: const Text('Reset 1.0x'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Text('Speed', style: TextStyle(color: AmoledTheme.textSecondary)),
                    const Spacer(),
                    Text(
                      '${player.speed.toStringAsFixed(2)}x',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                Slider(
                  value: player.speed,
                  min: 0.5,
                  max: 2.0,
                  divisions: 30,
                  onChanged: player.setSpeed,
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final preset in const [0.75, 1.0, 1.25, 1.5, 2.0])
                      ChoiceChip(
                        label: Text('${preset}x'),
                        selected: (player.speed - preset).abs() < 0.02,
                        onSelected: (_) => player.setSpeed(preset),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Text('Pitch', style: TextStyle(color: AmoledTheme.textSecondary)),
                    const Spacer(),
                    Text(
                      '${player.pitch.toStringAsFixed(2)}x',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                Slider(
                  value: player.pitch,
                  min: 0.5,
                  max: 2.0,
                  divisions: 30,
                  onChanged: player.setPitch,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final settingsProv = context.watch<SettingsProvider>();
    final settings = settingsProv.settings;
    final lib = context.read<LibraryProvider>();
    final vizService = context.read<VisualizerService>();
    final track = player.currentTrack;

    if (track == null) {
      return Scaffold(
        backgroundColor: AmoledTheme.pitchBlack,
        appBar: AppBar(),
        body: const Center(
          child: Text('Nothing playing', style: TextStyle(color: AmoledTheme.textSecondary)),
        ),
      );
    }

    final accent = Theme.of(context).colorScheme.primary;
    final durMs = player.duration.inMilliseconds.clamp(1, 864000000).toDouble();
    final posMs = (_dragValueMs ?? player.position.inMilliseconds.toDouble()).clamp(0.0, durMs);
    final remaining = Duration(milliseconds: (durMs - posMs).round().clamp(0, durMs.round()));

    return Scaffold(
      backgroundColor: AmoledTheme.pitchBlack,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Subtle blurred album-art atmospheric backdrop fading into true AMOLED black
          if (track.artworkPath != null && track.artworkPath!.isNotEmpty)
            Positioned.fill(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 55, sigmaY: 55),
                child: Opacity(
                  opacity: 0.24,
                  child: Image.file(
                    File(track.artworkPath!),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.45),
                    Colors.black.withValues(alpha: 0.85),
                    AmoledTheme.pitchBlack,
                  ],
                ),
              ),
            ),
          ),

          SafeArea(
            child: GestureDetector(
              onVerticalDragEnd: (details) {
                if ((details.primaryVelocity ?? 0) > 450) {
                  Navigator.of(context).pop();
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Column(
                  children: [
                    // Top bar
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Collapse player',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              const Text(
                                'NOW PLAYING',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.8,
                                  color: AmoledTheme.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                track.album,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: AmoledTheme.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Track options',
                          onPressed: () => TrackOptionsSheet.show(context, track),
                          icon: const Icon(Icons.more_vert_rounded),
                        ),
                      ],
                    ),

                    const Spacer(flex: 2),

                    // Live album-side visualizer wrapped around album art (swipe art to skip, tap chip to switch style)
                    GestureDetector(
                      onHorizontalDragEnd: (details) {
                        final v = details.primaryVelocity ?? 0;
                        if (v < -300) {
                          player.skipNext();
                        } else if (v > 300) {
                          player.skipPrevious();
                        }
                      },
                      child: LayoutBuilder(
                        builder: (ctx, box) {
                          final screenH = MediaQuery.of(ctx).size.height;
                          final maxOuter = (box.maxWidth)
                              .clamp(250.0, (screenH * 0.41).clamp(250.0, 348.0));
                          final artSize = settings.visualizerStyle == VisualizerStyle.off
                              ? (maxOuter - 12).clamp(200.0, 310.0)
                              : (maxOuter - 68).clamp(176.0, 268.0);
                          return Center(
                            child: AlbumVisualizerFrame(
                              service: vizService,
                              audioSessionId: player.audioSessionId,
                              isPlaying: player.isPlaying,
                              liveFftEnabled: settings.liveFftVisualizerEnabled,
                              style: settings.visualizerStyle,
                              colorTheme: settings.visualizerColorTheme,
                              accent: accent,
                              sensitivity: settings.visualizerSensitivity,
                              glowEnabled: settings.visualizerGlow,
                              rotateArtwork: settings.rotateAlbumArt,
                              artworkSize: artSize,
                              onFftStatusChanged: (active) {
                                if (mounted && _hardwareFftActive != active) {
                                  setState(() => _hardwareFftActive = active);
                                }
                              },
                              artwork: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    settings.visualizerStyle.isCircularArtwork
                                        ? artSize / 2
                                        : 22,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: accent.withValues(
                                        alpha: player.isPlaying ? 0.24 : 0.08,
                                      ),
                                      blurRadius: 30,
                                      spreadRadius: -4,
                                      offset: const Offset(0, 12),
                                    ),
                                  ],
                                ),
                                child: ArtworkWidget(
                                  artworkPath: track.artworkPath,
                                  size: artSize,
                                  borderRadius: settings.visualizerStyle.isCircularArtwork
                                      ? artSize / 2
                                      : 22,
                                  accentColor: accent,
                                  heroTag: 'active_artwork',
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 8),

                    // Interactive visualizer style pill (1-tap opens Visualizer Studio)
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => VisualizerSheet.show(
                        context,
                        hardwareFftActive: _hardwareFftActive,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: AmoledTheme.surface.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: settings.visualizerStyle != VisualizerStyle.off
                                ? accent.withValues(alpha: 0.45)
                                : AmoledTheme.hairline,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: settings.visualizerStyle == VisualizerStyle.off
                                    ? AmoledTheme.textMuted
                                    : (_hardwareFftActive && player.isPlaying)
                                        ? AmoledTheme.success
                                        : accent,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              settings.visualizerStyle == VisualizerStyle.off
                                  ? 'Visualizer Off'
                                  : '${settings.visualizerStyle.label} • ${settings.visualizerColorTheme.label}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AmoledTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Icon(Icons.tune_rounded, size: 13, color: accent),
                          ],
                        ),
                      ),
                    ),

                    const Spacer(flex: 2),

                    // Title, Artist, Favorite, Quality pill
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              GestureDetector(
                                onTap: () {
                                  final album = lib.albums
                                      .where((a) =>
                                          a.albumId == track.albumId && a.name == track.album)
                                      .firstOrNull;
                                  if (album != null) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) => AlbumDetailScreen(album: album)),
                                    );
                                  }
                                },
                                child: Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                    color: AmoledTheme.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              GestureDetector(
                                onTap: () {
                                  final artist = lib.artists
                                      .where((a) => a.name == track.artist)
                                      .firstOrNull;
                                  if (artist != null) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) => ArtistDetailScreen(artist: artist)),
                                    );
                                  }
                                },
                                child: Text(
                                  track.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    color: AmoledTheme.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Add to playlist',
                          onPressed: () =>
                              PlaylistPickerSheet.show(context, trackIds: [track.id]),
                          icon: const Icon(
                            Icons.playlist_add_rounded,
                            color: AmoledTheme.textSecondary,
                          ),
                        ),
                        IconButton(
                          tooltip: track.isFavorite ? 'Unfavorite' : 'Favorite',
                          onPressed: player.toggleFavoriteCurrent,
                          icon: Icon(
                            track.isFavorite
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 26,
                            color: track.isFavorite ? accent : AmoledTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),

                    if (settings.showQualityBadges) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(
                            color: AmoledTheme.surfaceElevated,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AmoledTheme.hairline),
                          ),
                          child: Text(
                            track.qualityBadge,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: track.isLossless ? accent : AmoledTheme.textSecondary,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 14),

                    // Seekbar
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                      ),
                      child: Slider(
                        value: posMs,
                        min: 0,
                        max: durMs,
                        onChangeStart: (v) => setState(() => _dragValueMs = v),
                        onChanged: (v) => setState(() => _dragValueMs = v),
                        onChangeEnd: (v) {
                          player.seek(Duration(milliseconds: v.round()));
                          setState(() => _dragValueMs = null);
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        children: [
                          Text(
                            Formatters.duration(Duration(milliseconds: posMs.round())),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AmoledTheme.textSecondary,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const Spacer(),
                          GestureDetector(
                            onTap: () => settingsProv.update(
                              (s) => s.copyWith(showRemainingTime: !s.showRemainingTime),
                            ),
                            child: Text(
                              settings.showRemainingTime
                                  ? '-${Formatters.duration(remaining)}'
                                  : Formatters.duration(player.duration),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AmoledTheme.textSecondary,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Primary transport controls
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          tooltip: 'Shuffle',
                          onPressed: player.toggleShuffle,
                          icon: Icon(
                            Icons.shuffle_rounded,
                            size: 24,
                            color: player.shuffleEnabled ? accent : AmoledTheme.textSecondary,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Previous',
                          onPressed: player.skipPrevious,
                          icon: const Icon(Icons.skip_previous_rounded, size: 38),
                        ),
                        GestureDetector(
                          onTap: player.playPause,
                          child: Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: accent,
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withValues(alpha: 0.35),
                                  blurRadius: 22,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Icon(
                              player.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 40,
                              color: AmoledTheme.onAccent(accent),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next',
                          onPressed: player.skipNext,
                          icon: const Icon(Icons.skip_next_rounded, size: 38),
                        ),
                        IconButton(
                          tooltip: 'Repeat mode',
                          onPressed: player.cycleRepeatMode,
                          icon: Icon(
                            player.repeatMode == RepeatModeState.one
                                ? Icons.repeat_one_rounded
                                : Icons.repeat_rounded,
                            size: 24,
                            color: player.repeatMode != RepeatModeState.off
                                ? accent
                                : AmoledTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),

                    const Spacer(),

                    // Bottom utility dock
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      decoration: BoxDecoration(
                        color: AmoledTheme.surface.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AmoledTheme.hairline),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _dockBtn(
                            icon: Icons.lyrics_outlined,
                            label: 'Lyrics',
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => LyricsScreen(track: track)),
                            ),
                          ),
                          _dockBtn(
                            icon: Icons.equalizer_rounded,
                            label: 'EQ & FX',
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const EqualizerScreen()),
                            ),
                          ),
                          _dockBtn(
                            icon: Icons.bedtime_outlined,
                            label: player.isSleepTimerActive
                                ? (player.sleepEndOfTrack
                                    ? 'Track'
                                    : Formatters.duration(player.sleepRemaining!))
                                : 'Sleep',
                            highlight: player.isSleepTimerActive ? accent : null,
                            onTap: () => SleepTimerSheet.show(context),
                          ),
                          _dockBtn(
                            icon: Icons.speed_rounded,
                            label: (player.speed - 1.0).abs() > 0.01
                                ? '${player.speed.toStringAsFixed(2)}x'
                                : 'Speed',
                            highlight: (player.speed - 1.0).abs() > 0.01 ||
                                    (player.pitch - 1.0).abs() > 0.01
                                ? accent
                                : null,
                            onTap: () => _showSpeedPitchSheet(context),
                          ),
                          _dockBtn(
                            icon: Icons.queue_music_rounded,
                            label: 'Queue',
                            onTap: () => QueueSheet.show(context),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dockBtn({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? highlight,
  }) {
    final c = highlight ?? AmoledTheme.textSecondary;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: c),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                color: c,
                fontWeight: highlight != null ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
