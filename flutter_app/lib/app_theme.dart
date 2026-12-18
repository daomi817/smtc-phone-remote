import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Shared color roles for the light and dark interface.
///
/// The palette follows the product's deep-navy / electric-blue direction and
/// matches the browser client's dark tokens. Every semantic pair used for text
/// is kept at or above 4.5:1 contrast.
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
        background: const Color(0xFF070B16),
        backgroundEnd: const Color(0xFF0B1322),
        surface: const Color(0xFF111A2C),
        surfaceStrong: const Color(0xFF18233A),
        field: const Color(0xFF0B1220),
        accent: const Color(0xFF4F8CFF),
        accentStrong: const Color(0xFF2F6FE5),
        accentForeground: const Color(0xFFFFFFFF),
        text: const Color(0xFFF5F7FF),
        muted: const Color(0xFFA7B3C9),
        success: const Color(0xFF39D98A),
        danger: const Color(0xFFFF7B8D),
        border: const Color(0x1AFFFFFF),
        divider: const Color(0x14FFFFFF),
        cardStart: const Color(0xFF111A2C),
        cardEnd: const Color(0xFF0D1424),
        albumStart: const Color(0xFF1A2A47),
        albumEnd: const Color(0xFF111A2C),
        subtle: const Color(0xFF8C9BB5),
      );

  const AppPalette.light()
    : this(
        brightness: Brightness.light,
        background: const Color(0xFFF3F6FC),
        backgroundEnd: const Color(0xFFF8FAFF),
        surface: const Color(0xFFFFFFFF),
        surfaceStrong: const Color(0xFFE7EEF9),
        field: const Color(0xFFF1F5FB),
        accent: const Color(0xFF1D5BD8),
        accentStrong: const Color(0xFF1A4FC4),
        accentForeground: const Color(0xFFFFFFFF),
        text: const Color(0xFF0D1830),
        muted: const Color(0xFF4C5C78),
        success: const Color(0xFF147A52),
        danger: const Color(0xFFB4233B),
        border: const Color(0x1F0D1830),
        divider: const Color(0x140D1830),
        cardStart: const Color(0xFFFFFFFF),
        cardEnd: const Color(0xFFF5F8FE),
        albumStart: const Color(0xFFDFE9FC),
        albumEnd: const Color(0xFFC9D9F7),
        subtle: const Color(0xFF5F6E88),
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
    final colorScheme = ColorScheme.fromSeed(
      seedColor: palette.accentStrong,
      brightness: brightness,
      surface: palette.surface,
    ).copyWith(
      primary: palette.accentStrong,
      onPrimary: palette.accentForeground,
      secondary: palette.accent,
      onSecondary: brightness == Brightness.dark
          ? palette.background
          : palette.accentForeground,
      secondaryContainer: brightness == Brightness.dark
          ? const Color(0xFF1D3055)
          : const Color(0xFFDCE8FB),
      onSecondaryContainer: palette.text,
      surface: palette.surface,
      onSurface: palette.text,
      onSurfaceVariant: palette.muted,
      surfaceContainerLowest: palette.surface,
      surfaceContainerLow: palette.surface,
      surfaceContainer: palette.surface,
      surfaceContainerHigh: palette.surface,
      surfaceContainerHighest: palette.surfaceStrong,
      error: palette.danger,
      onError: brightness == Brightness.dark
          ? const Color(0xFF24070C)
          : palette.accentForeground,
      outline: palette.border,
      outlineVariant: palette.divider,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.background,
      iconTheme: IconThemeData(color: palette.text),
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
        bodySmall: TextStyle(fontSize: 12, color: palette.muted),
        labelLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: palette.text,
        ),
        labelMedium: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: palette.muted,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.field,
        hintStyle: TextStyle(color: palette.subtle),
        labelStyle: TextStyle(color: palette.muted, fontSize: 14),
        floatingLabelStyle: TextStyle(color: palette.accent, fontSize: 14),
        prefixIconColor: palette.muted,
        errorStyle: TextStyle(
          color: palette.danger,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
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
          borderSide: BorderSide(color: palette.accent, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: palette.danger, width: 1.4),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: palette.danger, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.accentStrong,
          foregroundColor: palette.accentForeground,
          disabledBackgroundColor: palette.surfaceStrong,
          disabledForegroundColor: palette.muted,
          minimumSize: const Size(64, 54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.text,
          minimumSize: const Size(64, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.accent,
          minimumSize: const Size(48, 48),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: palette.text),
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
