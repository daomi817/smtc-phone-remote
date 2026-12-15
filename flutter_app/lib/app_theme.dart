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
    required this.accentForeground,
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
        background: const Color(0xFF101512),
        backgroundEnd: const Color(0xFF141C17),
        surface: const Color(0xFF18201B),
        surfaceStrong: const Color(0xFF222C26),
        field: const Color(0xFF141B17),
        accent: const Color(0xFF91D8B8),
        accentStrong: const Color(0xFF69BE9B),
        accentForeground: const Color(0xFF0C2B1F),
        text: const Color(0xFFF0F5F1),
        muted: const Color(0xFF9BA9A0),
        success: const Color(0xFF91D8B8),
        danger: const Color(0xFFF0A4A4),
        border: const Color(0x1CF0F5F1),
        divider: const Color(0x14F0F5F1),
        cardStart: const Color(0xFF18201B),
        cardEnd: const Color(0xFF141C17),
        albumStart: const Color(0xFF223129),
        albumEnd: const Color(0xFF18241E),
        subtle: const Color(0xFF84968B),
      );

  const AppPalette.light()
    : this(
        brightness: Brightness.light,
        background: const Color(0xFFF2F5F1),
        backgroundEnd: const Color(0xFFF7F9F6),
        surface: const Color(0xFFFFFFFF),
        surfaceStrong: const Color(0xFFE9EFEB),
        field: const Color(0xFFF4F7F4),
        accent: const Color(0xFF176B52),
        accentStrong: const Color(0xFF12533F),
        accentForeground: const Color(0xFFFFFFFF),
        text: const Color(0xFF16231D),
        muted: const Color(0xFF68766E),
        success: const Color(0xFF176B52),
        danger: const Color(0xFFA23B3B),
        border: const Color(0x1416231D),
        divider: const Color(0x1416231D),
        cardStart: const Color(0xFFFFFFFF),
        cardEnd: const Color(0xFFF2F5F1),
        albumStart: const Color(0xFFE9F1EC),
        albumEnd: const Color(0xFFDCE9E1),
        subtle: const Color(0xFF7C8981),
      );

  final Brightness brightness;
  final Color background;
  final Color backgroundEnd;
  final Color surface;
  final Color surfaceStrong;
  final Color field;
  final Color accent;
  final Color accentStrong;
  final Color accentForeground;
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
