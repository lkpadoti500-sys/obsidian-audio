import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../core/theme/amoled_theme.dart';
import '../providers/library_provider.dart';
import '../providers/settings_provider.dart';

class PermissionGateScreen extends StatelessWidget {
  const PermissionGateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryProvider>();
    final settings = context.read<SettingsProvider>().settings;
    final accent = Theme.of(context).colorScheme.primary;
    final permanentlyDenied =
        lib.permissionStatus == AudioPermissionStatus.permanentlyDenied;

    return Scaffold(
      backgroundColor: AmoledTheme.pitchBlack,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 98,
                height: 98,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AmoledTheme.surface,
                  border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.22),
                      blurRadius: 34,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Icon(Icons.graphic_eq_rounded, size: 46, color: accent),
              ),
              const SizedBox(height: 30),
              const Text(
                'Obsidian Audio',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  color: AmoledTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Pure offline music playback with zero internet, zero tracking, and zero cloud accounts.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: AmoledTheme.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 28),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AmoledTheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AmoledTheme.hairline),
                ),
                child: Column(
                  children: [
                    _permissionRow(
                      icon: Icons.library_music_rounded,
                      title: 'Local Audio Access',
                      subtitle: lib.androidSdk >= 33
                          ? 'Reads audio files from device storage (READ_MEDIA_AUDIO)'
                          : 'Reads audio files from device storage (READ_EXTERNAL_STORAGE)',
                      accent: accent,
                    ),
                    if (lib.androidSdk >= 33) ...[
                      const Divider(height: 22, color: AmoledTheme.hairline),
                      _permissionRow(
                        icon: Icons.notifications_active_outlined,
                        title: 'Playback Controls Notification',
                        subtitle: 'Shows lock screen and notification media controls',
                        accent: accent,
                      ),
                    ],
                  ],
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton.icon(
                  onPressed: () async {
                    if (permanentlyDenied) {
                      await openAppSettings();
                    } else {
                      await lib.checkPermissions(requestIfNeeded: true);
                      if (lib.hasPermission) {
                        await lib.scanLibrary(settings);
                      }
                    }
                  },
                  icon: Icon(
                    permanentlyDenied
                        ? Icons.settings_outlined
                        : Icons.folder_open_rounded,
                  ),
                  label: Text(
                    permanentlyDenied
                        ? 'Open App Settings'
                        : 'Allow Access & Scan Music',
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              if (permanentlyDenied) ...[
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () async {
                    await lib.checkPermissions(requestIfNeeded: false);
                    if (lib.hasPermission) {
                      await lib.scanLibrary(settings);
                    }
                  },
                  child: const Text('I already enabled permission — Retry'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _permissionRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color accent,
  }) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: accent, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: AmoledTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: AmoledTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
