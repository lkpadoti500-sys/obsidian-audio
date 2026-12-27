import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../core/theme/amoled_theme.dart';
import '../models/app_settings.dart';
import '../providers/settings_provider.dart';
import '../services/visualizer_service.dart';
import 'album_visualizer.dart';

/// Rich bottom sheet to pick visualizer style (all 8 modes), color gradient theme,
/// sensitivity, neon glow, vinyl rotation, and real hardware FFT permission.
class VisualizerSheet extends StatefulWidget {
  final bool hardwareFftActive;

  const VisualizerSheet({super.key, required this.hardwareFftActive});

  static Future<void> show(BuildContext context, {required bool hardwareFftActive}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AmoledTheme.surface,
      builder: (_) => VisualizerSheet(hardwareFftActive: hardwareFftActive),
    );
  }

  @override
  State<VisualizerSheet> createState() => _VisualizerSheetState();
}

class _VisualizerSheetState extends State<VisualizerSheet> {
  bool _micGranted = false;

  @override
  void initState() {
    super.initState();
    _checkMic();
  }

  Future<void> _checkMic() async {
    final ok = await Permission.microphone.isGranted;
    if (mounted) setState(() => _micGranted = ok);
  }

  Future<void> _requestFftPermission() async {
    final status = await Permission.microphone.request();
    if (!mounted) return;
    setState(() => _micGranted = status.isGranted);
    if (status.isGranted) {
      await context.read<SettingsProvider>().update(
            (s) => s.copyWith(liveFftVisualizerEnabled: true),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Live Hardware FFT enabled!')),
        );
      }
    } else if (status.isPermanentlyDenied) {
      await openAppSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsProv = context.watch<SettingsProvider>();
    final s = settingsProv.settings;
    final accent = Theme.of(context).colorScheme.primary;
    final palette = VisualizerPalette.colorsFor(s.visualizerColorTheme, accent);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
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
                  Icon(Icons.auto_awesome_rounded, color: accent, size: 22),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Visualizer Studio',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: (_micGranted && s.liveFftVisualizerEnabled)
                          ? AmoledTheme.success.withValues(alpha: 0.16)
                          : AmoledTheme.surfaceHigh,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: (_micGranted && s.liveFftVisualizerEnabled)
                            ? AmoledTheme.success.withValues(alpha: 0.5)
                            : AmoledTheme.hairline,
                      ),
                    ),
                    child: Text(
                      (_micGranted && s.liveFftVisualizerEnabled) ? 'LIVE FFT' : 'BEAT SYNC',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: (_micGranted && s.liveFftVisualizerEnabled)
                            ? AmoledTheme.success
                            : AmoledTheme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              if (!_micGranted) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.mic_none_rounded, color: accent, size: 20),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Enable Real Hardware Audio FFT for exact frequency spectrum reaction (Android requires audio permission).',
                          style: TextStyle(fontSize: 11.5, color: AmoledTheme.textPrimary),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _requestFftPermission,
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        child: const Text('Enable'),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 18),
              const Text(
                'Visualizer Style',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AmoledTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.55,
                ),
                itemCount: VisualizerStyle.values.length,
                itemBuilder: (ctx, i) {
                  final style = VisualizerStyle.values[i];
                  final selected = s.visualizerStyle == style;
                  return InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => settingsProv.update(
                      (cur) => cur.copyWith(visualizerStyle: style),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: selected
                            ? accent.withValues(alpha: 0.14)
                            : AmoledTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected ? accent : AmoledTheme.hairline,
                          width: selected ? 1.5 : 0.8,
                        ),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 52,
                            height: 52,
                            child: CustomPaint(
                              painter: AlbumVisualizerPainter(
                                style: style,
                                frame: _previewFrame,
                                peaks: _previewPeaks,
                                artworkSize: 28,
                                colors: palette,
                                sensitivity: 1.0,
                                glowEnabled: false,
                                phase: 0.7,
                              ),
                              child: Center(
                                child: Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: AmoledTheme.surfaceHigh,
                                    shape: style.isCircularArtwork
                                        ? BoxShape.circle
                                        : BoxShape.rectangle,
                                    borderRadius: style.isCircularArtwork
                                        ? null
                                        : BorderRadius.circular(6),
                                    border: Border.all(color: AmoledTheme.hairline),
                                  ),
                                  child: Icon(
                                    style == VisualizerStyle.off
                                        ? Icons.visibility_off_rounded
                                        : Icons.music_note_rounded,
                                    size: 13,
                                    color: selected ? accent : AmoledTheme.textMuted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  style.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: selected ? accent : AmoledTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  style.subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: AmoledTheme.textSecondary,
                                    height: 1.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),

              const SizedBox(height: 18),
              const Text(
                'Color Gradient',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AmoledTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final theme in VisualizerColorTheme.values)
                    GestureDetector(
                      onTap: () => settingsProv.update(
                        (cur) => cur.copyWith(visualizerColorTheme: theme),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                        decoration: BoxDecoration(
                          color: AmoledTheme.surfaceElevated,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: s.visualizerColorTheme == theme
                                ? accent
                                : AmoledTheme.hairline,
                            width: s.visualizerColorTheme == theme ? 1.5 : 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 24,
                              height: 12,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                                gradient: LinearGradient(
                                  colors: VisualizerPalette.colorsFor(theme, accent),
                                ),
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              theme.label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: s.visualizerColorTheme == theme
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),

              const SizedBox(height: 18),
              Row(
                children: [
                  const Text(
                    'Reaction Sensitivity',
                    style: TextStyle(color: AmoledTheme.textSecondary, fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  Text(
                    '${s.visualizerSensitivity.toStringAsFixed(2)}x',
                    style: TextStyle(color: accent, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              Slider(
                value: s.visualizerSensitivity,
                min: 0.5,
                max: 2.0,
                divisions: 15,
                onChanged: (v) => settingsProv.update(
                  (cur) => cur.copyWith(visualizerSensitivity: v),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Neon glow halo'),
                subtitle: const Text('Adds soft AMOLED light bloom around spectrum'),
                value: s.visualizerGlow,
                onChanged: (v) => settingsProv.update((cur) => cur.copyWith(visualizerGlow: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Rotate circular album art'),
                subtitle: const Text('Spins like vinyl in Radial, Orbit Wave & Pulse Sparks'),
                value: s.rotateAlbumArt,
                onChanged: (v) => settingsProv.update((cur) => cur.copyWith(rotateAlbumArt: v)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final VisualizerFrame _previewFrame = VisualizerFrame(
  bins: List<double>.generate(48, (i) => (0.25 + 0.55 * ((i * 7) % 11) / 10.0).clamp(0.15, 0.9)),
  wave: List<double>.generate(64, (i) => (i.isEven ? 0.55 : -0.45) * (0.4 + (i % 5) * 0.14)),
  bass: 0.6,
);
final List<double> _previewPeaks = List<double>.filled(48, 0.8);
