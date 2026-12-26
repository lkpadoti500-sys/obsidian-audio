import 'package:material_ui/material_ui.dart';

class AccentPreset {
  final String id;
  final String label;
  final Color color;

  const AccentPreset(this.id, this.label, this.color);
}

/// True pitch-black AMOLED design system for Obsidian Audio.
class AmoledTheme {
  AmoledTheme._();

  static const Color pitchBlack = Color(0xFF000000);
  static const Color surfaceLowest = Color(0xFF07070A);
  static const Color surface = Color(0xFF0E0E13);
  static const Color surfaceElevated = Color(0xFF15151C);
  static const Color surfaceHigh = Color(0xFF1E1E27);
  static const Color hairline = Color(0xFF23232E);
  static const Color textPrimary = Color(0xFFF5F6FA);
  static const Color textSecondary = Color(0xFF9EA2B3);
  static const Color textMuted = Color(0xFF646879);
  static const Color danger = Color(0xFFFF4D67);
  static const Color success = Color(0xFF2CE59B);
  static const Color warning = Color(0xFFFFB74D);

  static const List<AccentPreset> presets = [
    AccentPreset('cyan', 'Cyan Pulse', Color(0xFF00E5FF)),
    AccentPreset('violet', 'Electric Violet', Color(0xFFB388FF)),
    AccentPreset('emerald', 'Emerald Glow', Color(0xFF00E676)),
    AccentPreset('amber', 'Amber Gold', Color(0xFFFFB300)),
    AccentPreset('crimson', 'Crimson Nova', Color(0xFFFF4060)),
    AccentPreset('mono', 'Pure White', Color(0xFFFFFFFF)),
  ];

  static Color accentById(String id) {
    return presets
        .firstWhere((p) => p.id == id, orElse: () => presets.first)
        .color;
  }

  static Color onAccent(Color accent) {
    return accent.computeLuminance() > 0.45 ? pitchBlack : textPrimary;
  }

  static ThemeData build(Color accent) {
    final onPrimary = onAccent(accent);
    final scheme = ColorScheme.dark(
      primary: accent,
      onPrimary: onPrimary,
      secondary: accent.withValues(alpha: 0.85),
      onSecondary: onPrimary,
      surface: pitchBlack,
      onSurface: textPrimary,
      surfaceContainerLowest: pitchBlack,
      surfaceContainerLow: surfaceLowest,
      surfaceContainer: surface,
      surfaceContainerHigh: surfaceElevated,
      surfaceContainerHighest: surfaceHigh,
      outline: hairline,
      outlineVariant: const Color(0xFF181820),
      error: danger,
      onError: textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: pitchBlack,
      canvasColor: pitchBlack,
      dividerColor: hairline,
      splashColor: accent.withValues(alpha: 0.10),
      highlightColor: accent.withValues(alpha: 0.05),
      appBarTheme: const AppBarTheme(
        backgroundColor: pitchBlack,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: hairline, width: 0.8),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        modalBackgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: hairline, width: 0.8),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surfaceHigh,
        contentTextStyle: const TextStyle(color: textPrimary, fontSize: 14),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: hairline),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: accent,
        inactiveTrackColor: surfaceHigh,
        thumbColor: accent,
        overlayColor: accent.withValues(alpha: 0.18),
        trackHeight: 3.5,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return onPrimary;
          return textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return accent;
          return surfaceHigh;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return accent;
          return hairline;
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        hintStyle: const TextStyle(color: textMuted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: accent, width: 1.4),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF050507),
        indicatorColor: accent.withValues(alpha: 0.16),
        surfaceTintColor: Colors.transparent,
        height: 64,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? accent : textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? accent : textSecondary,
            size: 23,
          );
        }),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: hairline),
        ),
      ),
    );
  }
}
