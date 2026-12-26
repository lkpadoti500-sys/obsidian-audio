import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/amoled_theme.dart';
import '../core/utils/formatters.dart';
import '../models/audio_effects_state.dart';
import '../providers/equalizer_provider.dart';
import '../providers/player_provider.dart';
import '../providers/settings_provider.dart';
import '../services/native_media_service.dart';
import '../widgets/eq_curve_painter.dart';

class EqualizerScreen extends StatefulWidget {
  const EqualizerScreen({super.key});

  @override
  State<EqualizerScreen> createState() => _EqualizerScreenState();
}

class _EqualizerScreenState extends State<EqualizerScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final sessionId = context.read<PlayerProvider>().audioSessionId;
      context.read<EqualizerProvider>().refresh(sessionId);
    });
  }

  Future<void> _saveCustomPresetDialog(BuildContext context) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save Custom Preset'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Preset name (e.g. Deep Bass)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<EqualizerProvider>().saveCurrentAsCustomPreset(ctrl.text);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved EQ preset "${ctrl.text.trim()}"')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final eqProv = context.watch<EqualizerProvider>();
    final player = context.watch<PlayerProvider>();
    final settingsProv = context.watch<SettingsProvider>();
    final settings = settingsProv.settings;
    final st = eqProv.state;
    final accent = Theme.of(context).colorScheme.primary;

    final sessionActive = (st.audioSessionId > 0) || ((player.audioSessionId ?? 0) > 0);

    return Scaffold(
      backgroundColor: AmoledTheme.pitchBlack,
      appBar: AppBar(
        title: const Text('Equalizer & Audio FX'),
        actions: [
          IconButton(
            tooltip: 'Open system equalizer',
            onPressed: () async {
              final ok = await context
                  .read<NativeMediaService>()
                  .openSystemEqualizer(player.audioSessionId);
              if (!ok && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('No system equalizer app found on this device.')),
                );
              }
            },
            icon: const Icon(Icons.open_in_new_rounded, size: 20),
          ),
          TextButton(
            onPressed: () async {
              await eqProv.resetAll();
              await player.resetSpeedAndPitch();
            },
            child: const Text('Reset'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          if (!sessionActive)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AmoledTheme.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AmoledTheme.warning.withValues(alpha: 0.4)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: AmoledTheme.warning, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Play a track to initialize the device audio session and read hardware EQ bands.',
                      style: TextStyle(fontSize: 12.5, color: AmoledTheme.textPrimary),
                    ),
                  ),
                ],
              ),
            ),

          // Equalizer Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AmoledTheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AmoledTheme.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.equalizer_rounded, color: st.eqEnabled ? accent : AmoledTheme.textMuted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Multi-Band Equalizer',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            st.eqSupported
                                ? '${st.bands.length} hardware bands (${(st.minLevelMb / 100).toStringAsFixed(0)} to +${(st.maxLevelMb / 100).toStringAsFixed(0)} dB)'
                                : sessionActive
                                    ? 'Not supported by device audio hardware'
                                    : 'Waiting for audio session',
                            style: const TextStyle(fontSize: 11.5, color: AmoledTheme.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: st.eqEnabled,
                      onChanged: st.eqSupported ? eqProv.setEqEnabled : null,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (st.bands.isNotEmpty) ...[
                  // Frequency response curve
                  SizedBox(
                    height: 108,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: EqCurvePainter(
                        bands: st.bands,
                        minLevelMb: st.minLevelMb,
                        maxLevelMb: st.maxLevelMb,
                        accent: accent,
                        enabled: st.eqEnabled,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Vertical band sliders
                  SizedBox(
                    height: 196,
                    child: Row(
                      children: [
                        for (final band in st.bands)
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  '${band.levelDb >= 0 ? "+" : ""}${band.levelDb.toStringAsFixed(1)}',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: st.eqEnabled ? accent : AmoledTheme.textMuted,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                                Expanded(
                                  child: RotatedBox(
                                    quarterTurns: 3,
                                    child: Slider(
                                      value: band.levelMb
                                          .toDouble()
                                          .clamp(st.minLevelMb.toDouble(), st.maxLevelMb.toDouble()),
                                      min: st.minLevelMb.toDouble(),
                                      max: st.maxLevelMb.toDouble(),
                                      onChanged: st.eqEnabled
                                          ? (v) => eqProv.setBandLevel(band.index, v.round())
                                          : null,
                                    ),
                                  ),
                                ),
                                Text(
                                  band.centerFreqHz > 0
                                      ? '${Formatters.frequencyLabel(band.centerFreqHz)}Hz'
                                      : 'B${band.index + 1}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AmoledTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Presets
                  Row(
                    children: [
                      const Text(
                        'Presets',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AmoledTheme.textSecondary,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () => _saveCustomPresetDialog(context),
                        icon: const Icon(Icons.bookmark_add_outlined, size: 17),
                        label: const Text('Save Custom'),
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (int i = 0; i < st.devicePresets.length; i++)
                        ChoiceChip(
                          label: Text(st.devicePresets[i]),
                          selected: st.activePresetName == st.devicePresets[i],
                          onSelected: (_) => eqProv.useDevicePreset(i),
                        ),
                      for (final custom in eqProv.customPresets)
                        InputChip(
                          label: Text(custom.name),
                          selected: st.activePresetName == custom.name,
                          onSelected: (_) => eqProv.useCustomPreset(custom),
                          onDeleted: () => eqProv.deleteCustomPreset(custom.id),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Bass Boost & Virtualizer
          _effectSliderCard(
            icon: Icons.speaker_rounded,
            title: 'Bass Boost',
            supported: st.bassSupported,
            sessionActive: sessionActive,
            enabled: st.bassEnabled,
            valueLabel: '${(st.bassStrength / 10).round()}%',
            value: st.bassStrength.toDouble(),
            min: 0,
            max: 1000,
            accent: accent,
            onToggle: (v) => eqProv.setBassBoost(enabled: v),
            onChanged: (v) => eqProv.setBassBoost(enabled: true, strength: v.round()),
          ),
          const SizedBox(height: 12),
          _effectSliderCard(
            icon: Icons.surround_sound_rounded,
            title: 'Virtualizer (3D Surround)',
            supported: st.virtualizerSupported,
            sessionActive: sessionActive,
            enabled: st.virtualizerEnabled,
            valueLabel: '${(st.virtualizerStrength / 10).round()}%',
            value: st.virtualizerStrength.toDouble(),
            min: 0,
            max: 1000,
            accent: accent,
            onToggle: (v) => eqProv.setVirtualizer(enabled: v),
            onChanged: (v) => eqProv.setVirtualizer(enabled: true, strength: v.round()),
          ),
          const SizedBox(height: 12),
          _effectSliderCard(
            icon: Icons.volume_up_rounded,
            title: 'Loudness Enhancer (Preamp)',
            supported: st.loudnessSupported,
            sessionActive: sessionActive,
            enabled: st.loudnessEnabled,
            valueLabel: '+${(st.loudnessGainMb / 100).toStringAsFixed(1)} dB',
            value: st.loudnessGainMb.toDouble(),
            min: 0,
            max: 1500,
            accent: accent,
            onToggle: (v) => eqProv.setLoudness(enabled: v),
            onChanged: (v) => eqProv.setLoudness(enabled: true, gainMb: v.round()),
          ),
          const SizedBox(height: 12),

          // Preset Reverb
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AmoledTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AmoledTheme.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.blur_on_rounded, color: st.reverbPreset > 0 ? accent : AmoledTheme.textMuted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Room Reverb', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                          Text(
                            st.reverbSupported
                                ? 'Android PresetReverb engine'
                                : sessionActive
                                    ? 'Not supported on this hardware'
                                    : 'Waiting for audio session',
                            style: const TextStyle(fontSize: 11.5, color: AmoledTheme.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final opt in ReverbPresetOption.options)
                      ChoiceChip(
                        label: Text(opt.label),
                        selected: st.reverbPreset == opt.id,
                        onSelected: st.reverbSupported ? (_) => eqProv.setReverbPreset(opt.id) : null,
                      ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Playback engine FX: Speed, Pitch, Skip Silence
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AmoledTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AmoledTheme.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.speed_rounded, color: accent),
                    const SizedBox(width: 10),
                    const Text(
                      'Playback Speed, Pitch & Silence',
                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Text('Speed', style: TextStyle(color: AmoledTheme.textSecondary)),
                    const Spacer(),
                    Text('${player.speed.toStringAsFixed(2)}x', style: TextStyle(color: accent, fontWeight: FontWeight.w700)),
                  ],
                ),
                Slider(
                  value: player.speed,
                  min: 0.5,
                  max: 2.0,
                  divisions: 30,
                  onChanged: player.setSpeed,
                ),
                Row(
                  children: [
                    const Text('Pitch', style: TextStyle(color: AmoledTheme.textSecondary)),
                    const Spacer(),
                    Text('${player.pitch.toStringAsFixed(2)}x', style: TextStyle(color: accent, fontWeight: FontWeight.w700)),
                  ],
                ),
                Slider(
                  value: player.pitch,
                  min: 0.5,
                  max: 2.0,
                  divisions: 30,
                  onChanged: player.setPitch,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Skip silence'),
                  subtitle: const Text('Automatically trims silent gaps during playback'),
                  value: settings.skipSilence,
                  onChanged: (v) async {
                    await settingsProv.update((s) => s.copyWith(skipSilence: v));
                    await player.handler.setSkipSilence(v);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _effectSliderCard({
    required IconData icon,
    required String title,
    required bool supported,
    required bool sessionActive,
    required bool enabled,
    required String valueLabel,
    required double value,
    required double min,
    required double max,
    required Color accent,
    required ValueChanged<bool> onToggle,
    required ValueChanged<double> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AmoledTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AmoledTheme.hairline),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(icon, color: (supported && enabled) ? accent : AmoledTheme.textMuted),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                    Text(
                      supported
                          ? valueLabel
                          : sessionActive
                              ? 'Not supported on this device'
                              : 'Waiting for audio session',
                      style: TextStyle(
                        fontSize: 12,
                        color: supported && enabled ? accent : AmoledTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: supported && enabled,
                onChanged: supported ? onToggle : null,
              ),
            ],
          ),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: supported ? onChanged : null,
          ),
        ],
      ),
    );
  }
}
