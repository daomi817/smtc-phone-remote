import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Shared color roles for the light and dark interface.
class AppPalette {
  const AppPalette({
    required this.brightness,
    required this.background,
    required this.backgroundEnd,
    required this.surface,
    required this.surfaceStrong,
    required this.field,
    required this.accent,
    required this.accentStrong,
    required this.text,
    required this.muted,
    required this.success,
    required this.danger,
    required this.border,
    required this.divider,
    required this.cardStart,
    required this.cardEnd,
    required this.albumStart,
    required this.albumEnd,
    required this.subtle,
  });

  const AppPalette.dark()
    : this(
        brightness: Brightness.dark,
        background: const Color(0xFF070B16),
        backgroundEnd: const Color(0xFF0C1528),
        surface: const Color(0xFF111B30),
        surfaceStrong: const Color(0xFF182743),
        field: const Color(0xFF0C1424),
        accent: const Color(0xFF4F8CFF),
        accentStrong: const Color(0xFF2F6FE5),
        text: const Color(0xFFF5F7FF),
        muted: const Color(0xFFA7B3C9),
        success: const Color(0xFF39D98A),
        danger: const Color(0xFFFF7B8D),
        border: const Color(0x1AFFFFFF),
        divider: const Color(0x14FFFFFF),
        cardStart: const Color(0xFF1A2A4A),
        cardEnd: const Color(0xFF101A2E),
        albumStart: const Color(0xFF223659),
        albumEnd: const Color(0xFF131F36),
        subtle: const Color(0xFF7183A3),
      );

  const AppPalette.light()
    : this(
        brightness: Brightness.light,
        background: const Color(0xFFF5F7FC),
        backgroundEnd: const Color(0xFFEAF0FB),
        surface: const Color(0xFFFFFFFF),
        surfaceStrong: const Color(0xFFE8EEF8),
        field: const Color(0xFFF3F6FB),
        accent: const Color(0xFF2563EB),
        accentStrong: const Color(0xFF1D4ED8),
        text: const Color(0xFF152037),
        muted: const Color(0xFF5E6B82),
        success: const Color(0xFF12805C),
        danger: const Color(0xFFC73850),
        border: const Color(0x140F2D50),
        divider: const Color(0x140F2D50),
        cardStart: const Color(0xFFFFFFFF),
        cardEnd: const Color(0xFFEEF4FF),
        albumStart: const Color(0xFFE7EEFB),
        albumEnd: const Color(0xFFDDE7F8),
        subtle: const Color(0xFF6B7A94),
      );

  final Brightness brightness;
  final Color background;
  final Color backgroundEnd;
  final Color surface;
  final Color surfaceStrong;
  final Color field;
  final Color accent;
  final Color accentStrong;
  final Color text;
  final Color muted;
  final Color success;
  final Color danger;
  final Color border;
  final Color divider;
  final Color cardStart;
  final Color cardEnd;
  final Color albumStart;
  final Color albumEnd;
  final Color subtle;

  static AppPalette of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? const AppPalette.dark()
        : const AppPalette.light();
  }
}

abstract final class AppTheme {
  static ThemeData theme(Brightness brightness) {
    final palette = brightness == Brightness.dark
        ? const AppPalette.dark()
        : const AppPalette.light();
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: palette.accentStrong,
        brightness: brightness,
        surface: palette.surface,
      ),
      scaffoldBackgroundColor: palette.background,
      textTheme: TextTheme(
        headlineSmall: TextStyle(
          fontSize: 30,
          height: 1.15,
          fontWeight: FontWeight.w700,
          color: palette.text,
        ),
        titleLarge: TextStyle(
          fontSize: 22,
          height: 1.2,
          fontWeight: FontWeight.w700,
          color: palette.text,
        ),
        titleMedium: TextStyle(
          fontSize: 18,
          height: 1.25,
          fontWeight: FontWeight.w600,
          color: palette.text,
        ),
        bodyLarge: TextStyle(fontSize: 16, color: palette.text),
        bodyMedium: TextStyle(fontSize: 14, color: palette.muted),
        labelLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: palette.text,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.field,
        hintStyle: TextStyle(color: palette.subtle),
        labelStyle: TextStyle(color: palette.muted),
        prefixIconColor: palette.muted,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 17,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: palette.accent, width: 1.4),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  static SystemUiOverlayStyle overlayStyle(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: const Color(0x00000000),
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: const Color(0x00000000),
      systemNavigationBarDividerColor: const Color(0x00000000),
      systemNavigationBarIconBrightness: dark
          ? Brightness.light
          : Brightness.dark,
    );
  }
}
