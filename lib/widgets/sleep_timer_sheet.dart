import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/amoled_theme.dart';
import '../core/utils/formatters.dart';
import '../providers/player_provider.dart';
import '../providers/settings_provider.dart';

class SleepTimerSheet extends StatefulWidget {
  const SleepTimerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AmoledTheme.surface,
      builder: (_) => const SleepTimerSheet(),
    );
  }

  @override
  State<SleepTimerSheet> createState() => _SleepTimerSheetState();
}

class _SleepTimerSheetState extends State<SleepTimerSheet> {
  int _customHours = 0;
  int _customMinutes = 25;

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final settingsProv = context.watch<SettingsProvider>();
    final settings = settingsProv.settings;
    final accent = Theme.of(context).colorScheme.primary;
    final remaining = player.sleepRemaining;

    final presets = [5, 10, 15, 30, 45, 60, 90];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: SingleChildScrollView(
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
                  Icon(Icons.bedtime_rounded, color: accent, size: 22),
                  const SizedBox(width: 10),
                  const Text(
                    'Sleep Timer',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (player.isSleepTimerActive) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: accent.withValues(alpha: 0.4)),
                  ),
                  child: Column(
                    children: [
                      Text(
                        player.sleepEndOfTrack
                            ? 'Stops after current track'
                            : 'Stopping in ${Formatters.duration(remaining!)}',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: accent,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (!player.sleepEndOfTrack) ...[
                            OutlinedButton.icon(
                              onPressed: () => player.extendSleepTimer(const Duration(minutes: 5)),
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('+5 min'),
                            ),
                            const SizedBox(width: 12),
                          ],
                          FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: AmoledTheme.danger),
                            onPressed: player.cancelSleepTimer,
                            icon: const Icon(Icons.close_rounded, size: 18),
                            label: const Text('Cancel'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
              ],
              const Text(
                'Quick Presets',
                style: TextStyle(
                  fontSize: 13,
                  color: AmoledTheme.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final min in presets)
                    ActionChip(
                      backgroundColor: AmoledTheme.surfaceElevated,
                      side: const BorderSide(color: AmoledTheme.hairline),
                      label: Text(min >= 60 ? '${min ~/ 60}h ${min % 60 > 0 ? "${min % 60}m" : ""}'.trim() : '$min min'),
                      onPressed: () {
                        player.startSleepTimer(
                          Duration(minutes: min),
                          fadeOut: settings.sleepTimerFadeOut,
                          fadeSeconds: settings.sleepTimerFadeSeconds,
                        );
                        Navigator.pop(context);
                      },
                    ),
                  ActionChip(
                    backgroundColor: AmoledTheme.surfaceElevated,
                    side: BorderSide(color: accent.withValues(alpha: 0.45)),
                    avatar: Icon(Icons.music_off_rounded, size: 16, color: accent),
                    label: const Text('End of track'),
                    onPressed: () {
                      player.startEndOfTrackSleepTimer();
                      Navigator.pop(context);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Text(
                'Custom Duration',
                style: TextStyle(
                  fontSize: 13,
                  color: AmoledTheme.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AmoledTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AmoledTheme.hairline),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const SizedBox(
                          width: 64,
                          child: Text('Hours', style: TextStyle(color: AmoledTheme.textSecondary)),
                        ),
                        Expanded(
                          child: Slider(
                            value: _customHours.toDouble(),
                            min: 0,
                            max: 6,
                            divisions: 6,
                            label: '${_customHours}h',
                            onChanged: (v) => setState(() => _customHours = v.round()),
                          ),
                        ),
                        SizedBox(
                          width: 34,
                          child: Text('${_customHours}h', textAlign: TextAlign.right),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        const SizedBox(
                          width: 64,
                          child: Text('Minutes', style: TextStyle(color: AmoledTheme.textSecondary)),
                        ),
                        Expanded(
                          child: Slider(
                            value: _customMinutes.toDouble(),
                            min: 1,
                            max: 59,
                            divisions: 58,
                            label: '${_customMinutes}m',
                            onChanged: (v) => setState(() => _customMinutes = v.round()),
                          ),
                        ),
                        SizedBox(
                          width: 34,
                          child: Text('${_customMinutes}m', textAlign: TextAlign.right),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          final dur = Duration(hours: _customHours, minutes: _customMinutes);
                          if (dur.inSeconds > 0) {
                            player.startSleepTimer(
                              dur,
                              fadeOut: settings.sleepTimerFadeOut,
                              fadeSeconds: settings.sleepTimerFadeSeconds,
                            );
                            Navigator.pop(context);
                          }
                        },
                        child: Text(
                          'Start ${_customHours > 0 ? "${_customHours}h " : ""}${_customMinutes}m Timer',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Fade out audio'),
                subtitle: Text('Gradually lower volume over final ${settings.sleepTimerFadeSeconds}s'),
                value: settings.sleepTimerFadeOut,
                onChanged: (v) {
                  settingsProv.update((s) => s.copyWith(sleepTimerFadeOut: v));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
