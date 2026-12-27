import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/amoled_theme.dart';
import '../core/utils/formatters.dart';
import '../models/app_settings.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/visualizer_sheet.dart';
import 'equalizer_screen.dart';
import 'folder_browser_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settingsProv = context.watch<SettingsProvider>();
    final lib = context.watch<LibraryProvider>();
    final player = context.watch<PlayerProvider>();
    final s = settingsProv.settings;
    final accent = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: AmoledTheme.pitchBlack,
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 110),
        children: [
          _sectionLabel('Appearance'),
          _card([
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('AMOLED Accent Color', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      for (final preset in AmoledTheme.presets)
                        GestureDetector(
                          onTap: () => settingsProv.update(
                            (cur) => cur.copyWith(accentPresetId: preset.id),
                          ),
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: preset.color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: s.accentPresetId == preset.id
                                    ? AmoledTheme.textPrimary
                                    : Colors.transparent,
                                width: 2.5,
                              ),
                            ),
                            child: s.accentPresetId == preset.id
                                ? Icon(
                                    Icons.check_rounded,
                                    size: 18,
                                    color: AmoledTheme.onAccent(preset.color),
                                  )
                                : null,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AmoledTheme.hairline),
            SwitchListTile(
              title: const Text('Dynamic artwork accent'),
              subtitle: const Text('Adapts UI highlight color from current album cover'),
              value: s.dynamicArtworkAccent,
              onChanged: (v) => settingsProv.update((cur) => cur.copyWith(dynamicArtworkAccent: v)),
            ),
            SwitchListTile(
              title: const Text('Show quality badges'),
              subtitle: const Text('Displays lossless/bitrate pills in lists and player'),
              value: s.showQualityBadges,
              onChanged: (v) => settingsProv.update((cur) => cur.copyWith(showQualityBadges: v)),
            ),
            SwitchListTile(
              title: const Text('Compact track rows'),
              subtitle: const Text('Fits more songs per screen'),
              value: s.compactTrackRows,
              onChanged: (v) => settingsProv.update((cur) => cur.copyWith(compactTrackRows: v)),
            ),
            SwitchListTile(
              title: const Text('Show remaining time'),
              subtitle: const Text('Shows countdown instead of total duration in Now Playing'),
              value: s.showRemainingTime,
              onChanged: (v) => settingsProv.update((cur) => cur.copyWith(showRemainingTime: v)),
            ),
          ]),

          const SizedBox(height: 18),
          _sectionLabel('Audio & Playback'),
          _card([
            ListTile(
              leading: Icon(Icons.equalizer_rounded, color: accent),
              title: const Text('Equalizer & Audio Effects'),
              subtitle: const Text('Bands, presets, bass boost, virtualizer, reverb, loudness'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EqualizerScreen()),
              ),
            ),
            const Divider(height: 1, color: AmoledTheme.hairline),
            ListTile(
              title: const Text('Audio Focus Behavior'),
              subtitle: Text(s.audioFocusBehavior.label),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () async {
                final chosen = await showDialog<AudioFocusBehavior>(
                  context: context,
                  builder: (ctx) => SimpleDialog(
                    title: const Text('Audio Focus Behavior'),
                    children: [
                      for (final opt in AudioFocusBehavior.values)
                        SimpleDialogOption(
                          onPressed: () => Navigator.pop(ctx, opt),
                          child: Row(
                            children: [
                              Icon(
                                s.audioFocusBehavior == opt
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_off_rounded,
                                color: s.audioFocusBehavior == opt ? accent : AmoledTheme.textMuted,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(child: Text(opt.label)),
                            ],
                          ),
                        ),
                    ],
                  ),
                );
                if (chosen != null) {
                  await settingsProv.update((cur) => cur.copyWith(audioFocusBehavior: chosen));
                  player.attachSettings(settingsProv.settings);
                }
              },
            ),
            SwitchListTile(
              title: const Text('Pause on headset disconnect'),
              subtitle: const Text('Stops playback if headphones or Bluetooth unplug'),
              value: s.pauseOnHeadsetDisconnect,
              onChanged: (v) async {
                await settingsProv.update((cur) => cur.copyWith(pauseOnHeadsetDisconnect: v));
                player.attachSettings(settingsProv.settings);
              },
            ),
            SwitchListTile(
              title: const Text('Smooth fade on play / pause'),
              subtitle: const Text('Gentle volume envelope prevents abrupt audio pops'),
              value: s.smoothFadePlayPause,
              onChanged: (v) async {
                await settingsProv.update((cur) => cur.copyWith(smoothFadePlayPause: v));
                player.attachSettings(settingsProv.settings);
              },
            ),
            SwitchListTile(
              title: const Text('Resume playback on startup'),
              subtitle: const Text('Automatically play last track when app opens'),
              value: s.resumeOnStartup,
              onChanged: (v) => settingsProv.update((cur) => cur.copyWith(resumeOnStartup: v)),
            ),
            SwitchListTile(
              title: const Text('Skip silence'),
              subtitle: const Text('Trims silent segments using ExoPlayer'),
              value: s.skipSilence,
              onChanged: (v) async {
                await settingsProv.update((cur) => cur.copyWith(skipSilence: v));
                player.attachSettings(settingsProv.settings);
              },
            ),
            SwitchListTile(
              title: const Text('Sleep timer fade out'),
              subtitle: Text('Fades audio over final ${s.sleepTimerFadeSeconds} seconds'),
              value: s.sleepTimerFadeOut,
              onChanged: (v) async {
                await settingsProv.update((cur) => cur.copyWith(sleepTimerFadeOut: v));
                player.attachSettings(settingsProv.settings);
              },
            ),
          ]),

          const SizedBox(height: 18),
          _sectionLabel('Library & Scanner'),
          _card([
            ListTile(
              title: const Text('Rescan Local Audio'),
              subtitle: Text('${lib.tracks.length} tracks • ${Formatters.fileSize(lib.totalLibraryBytes)}'),
              trailing: lib.isScanning
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(Icons.refresh_rounded, color: accent),
              onTap: lib.isScanning ? null : () => lib.scanLibrary(s),
            ),
            const Divider(height: 1, color: AmoledTheme.hairline),
            ListTile(
              title: const Text('Minimum Track Duration'),
              subtitle: Text('Ignore clips shorter than ${s.minTrackDurationSec}s'),
              trailing: DropdownButton<int>(
                value: s.minTrackDurationSec,
                underline: const SizedBox.shrink(),
                dropdownColor: AmoledTheme.surfaceElevated,
                items: const [
                  DropdownMenuItem(value: 0, child: Text('0s (All)')),
                  DropdownMenuItem(value: 15, child: Text('15s')),
                  DropdownMenuItem(value: 30, child: Text('30s')),
                  DropdownMenuItem(value: 60, child: Text('60s')),
                ],
                onChanged: (v) async {
                  if (v == null) return;
                  await settingsProv.update((cur) => cur.copyWith(minTrackDurationSec: v));
                  await lib.scanLibrary(settingsProv.settings);
                },
              ),
            ),
            ListTile(
              title: const Text('Minimum File Size'),
              subtitle: Text(s.minTrackSizeKb == 0 ? 'No minimum' : 'Ignore files under ${s.minTrackSizeKb} KB'),
              trailing: DropdownButton<int>(
                value: s.minTrackSizeKb,
                underline: const SizedBox.shrink(),
                dropdownColor: AmoledTheme.surfaceElevated,
                items: const [
                  DropdownMenuItem(value: 0, child: Text('None')),
                  DropdownMenuItem(value: 100, child: Text('100 KB')),
                  DropdownMenuItem(value: 500, child: Text('500 KB')),
                  DropdownMenuItem(value: 1024, child: Text('1 MB')),
                ],
                onChanged: (v) async {
                  if (v == null) return;
                  await settingsProv.update((cur) => cur.copyWith(minTrackSizeKb: v));
                  await lib.scanLibrary(settingsProv.settings);
                },
              ),
            ),
            ListTile(
              title: const Text('Excluded Folders'),
              subtitle: Text(
                s.excludedFolders.isEmpty
                    ? 'None excluded'
                    : '${s.excludedFolders.length} folder(s) hidden from scan',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _showExcludedFoldersSheet(context, settingsProv, lib),
            ),
            ListTile(
              title: const Text('Folder Browser'),
              subtitle: Text('${lib.folders.length} active audio folders'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const FolderBrowserScreen()),
              ),
            ),
            ListTile(
              title: const Text('Clear Artwork Cache'),
              subtitle: Text('Currently using ${Formatters.fileSize(lib.artworkCacheBytes)}'),
              trailing: const Icon(Icons.cleaning_services_outlined),
              onTap: () async {
                final freed = await lib.clearArtworkCache();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Cleared ${Formatters.fileSize(freed)} artwork cache')),
                  );
                }
              },
            ),
          ]),

          const SizedBox(height: 18),
          _sectionLabel('Lyrics & Visualizer'),
          _card([
            ListTile(
              leading: Icon(Icons.auto_awesome_rounded, color: accent),
              title: const Text('Visualizer Studio'),
              subtitle: Text(
                '${s.visualizerStyle.label} • ${s.visualizerColorTheme.label}',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => VisualizerSheet.show(context, hardwareFftActive: false),
            ),
            const Divider(height: 1, color: AmoledTheme.hairline),
            SwitchListTile(
              title: const Text('Live Hardware FFT Visualizer'),
              subtitle: const Text(
                'Uses real Android Visualizer spectrum when audio permission is granted',
              ),
              value: s.liveFftVisualizerEnabled,
              onChanged: (v) async {
                if (v) {
                  final status = await Permission.microphone.request();
                  if (!status.isGranted) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Android requires RECORD_AUDIO permission for live hardware FFT. Beat Sync mode stays active otherwise.',
                          ),
                        ),
                      );
                    }
                    return;
                  }
                }
                await settingsProv.update((cur) => cur.copyWith(liveFftVisualizerEnabled: v));
              },
            ),
            SwitchListTile(
              title: const Text('Visualizer neon glow'),
              subtitle: const Text('Adds glowing AMOLED bloom around album visualizer'),
              value: s.visualizerGlow,
              onChanged: (v) => settingsProv.update((cur) => cur.copyWith(visualizerGlow: v)),
            ),
            SwitchListTile(
              title: const Text('Rotate circular album art'),
              subtitle: const Text('Spins like vinyl in Radial, Orbit Wave & Pulse Sparks'),
              value: s.rotateAlbumArt,
              onChanged: (v) => settingsProv.update((cur) => cur.copyWith(rotateAlbumArt: v)),
            ),
            ListTile(
              title: const Text('Lyrics Font Size'),
              subtitle: Text('${s.lyricsFontSize.round()} pt'),
              trailing: SizedBox(
                width: 140,
                child: Slider(
                  value: s.lyricsFontSize,
                  min: 14,
                  max: 30,
                  divisions: 8,
                  onChanged: (v) =>
                      settingsProv.update((cur) => cur.copyWith(lyricsFontSize: v)),
                ),
              ),
            ),
          ]),

          const SizedBox(height: 18),
          _sectionLabel('System & Permissions'),
          _card([
            ListTile(
              leading: Icon(
                lib.hasPermission ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
                color: lib.hasPermission ? AmoledTheme.success : AmoledTheme.warning,
              ),
              title: const Text('Local Audio Permission'),
              subtitle: Text(lib.hasPermission ? 'Granted' : 'Required to scan songs'),
              onTap: () => openAppSettings(),
            ),
            ListTile(
              leading: Icon(
                lib.notificationGranted ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
                color: lib.notificationGranted ? AmoledTheme.success : AmoledTheme.warning,
              ),
              title: const Text('Notification Controls Permission'),
              subtitle: Text(
                lib.notificationGranted
                    ? 'Enabled for lock screen & media controls'
                    : 'Tap to enable playback notifications',
              ),
              onTap: () => lib.requestNotificationPermission(),
            ),
            ListTile(
              leading: Icon(
                lib.batteryOptIgnored ? Icons.check_circle_rounded : Icons.battery_saver_rounded,
                color: lib.batteryOptIgnored ? AmoledTheme.success : AmoledTheme.warning,
              ),
              title: const Text('Background Battery Optimization'),
              subtitle: Text(
                lib.batteryOptIgnored
                    ? 'Unrestricted (best background stability)'
                    : 'Tap to exempt for uninterrupted playback',
              ),
              onTap: () => lib.requestBatteryOptimizationExemption(),
            ),
            ListTile(
              leading: Icon(Icons.directions_car_rounded, color: accent),
              title: const Text('Android Auto Ready'),
              subtitle: const Text('MediaBrowserService exposes Songs, Albums, Artists, Playlists & Folders'),
            ),
          ]),

          const SizedBox(height: 18),
          _sectionLabel('Data & About'),
          _card([
            ListTile(
              leading: const Icon(Icons.history_toggle_off_rounded),
              title: const Text('Clear Playback History & Play Counts'),
              onTap: () async {
                final ok = await _confirm(
                  context,
                  'Clear History?',
                  'Resets play counts and recently played history. Your playlists and favorites stay intact.',
                );
                if (ok) {
                  await lib.clearHistoryAndCounts();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Playback history cleared')),
                    );
                  }
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.restore_rounded),
              title: const Text('Reset All Settings'),
              onTap: () async {
                final ok = await _confirm(
                  context,
                  'Reset Settings?',
                  'Restores appearance, playback, and scanner preferences to defaults.',
                );
                if (ok) {
                  await settingsProv.resetToDefaults();
                  player.attachSettings(settingsProv.settings);
                }
              },
            ),
            const Divider(height: 1, color: AmoledTheme.hairline),
            ListTile(
              leading: Icon(Icons.shield_outlined, color: accent),
              title: const Text('${AppConstants.appName} v${AppConstants.appVersion}'),
              subtitle: const Text(
                '100% Offline • No INTERNET permission • No login or cloud\nSupported: MP3, FLAC, M4A, AAC, WAV, OGG, OPUS, ALAC, AIFF',
              ),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
          color: AmoledTheme.textSecondary,
        ),
      ),
    );
  }

  Widget _card(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: AmoledTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AmoledTheme.hairline, width: 0.8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }

  Future<bool> _confirm(BuildContext context, String title, String msg) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(msg),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AmoledTheme.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    return res == true;
  }

  void _showExcludedFoldersSheet(
    BuildContext context,
    SettingsProvider settingsProv,
    LibraryProvider lib,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AmoledTheme.surface,
      builder: (ctx) => Consumer<SettingsProvider>(
        builder: (_, prov, _) {
          final excluded = prov.settings.excludedFolders;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Excluded Folders',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Exclude folders from the Folders tab menu. Tap remove below to restore a folder.',
                    style: TextStyle(color: AmoledTheme.textSecondary, fontSize: 12.5),
                  ),
                  const SizedBox(height: 12),
                  if (excluded.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: Text(
                          'No folders excluded',
                          style: TextStyle(color: AmoledTheme.textMuted),
                        ),
                      ),
                    )
                  else
                    for (final fp in excluded)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.folder_off_outlined, color: AmoledTheme.warning),
                        title: Text(fp, maxLines: 2, overflow: TextOverflow.ellipsis),
                        trailing: IconButton(
                          icon: const Icon(Icons.restore_rounded),
                          onPressed: () async {
                            await prov.toggleExcludedFolder(fp);
                            await lib.scanLibrary(prov.settings);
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
  }
}
