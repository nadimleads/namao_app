import 'package:flutter/material.dart';
import 'package:videodownloader/engine/ytdl.dart';

/// The app's look: one red-to-orange accent, soft rounded surfaces, light and dark.
class AppTheme {
  AppTheme._();

  static const _seed = Color(0xFFE53935);

  /// The accent used on the link card, the logo and the Download button.
  static const accent = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF2D55), Color(0xFFFF7A3D)],
  );

  static const success = Color(0xFF2EAD6B);
  static const warning = Color(0xFFF2A33A);

  /// Each theme is worked out once, the first time it's needed, and then reused.
  static final ThemeData light = _build(Brightness.light);
  static final ThemeData dark = _build(Brightness.dark);

  static ThemeData of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    // The generated reds come out brownish, so the main ones are set by hand to match the accent.
    final scheme =
        ColorScheme.fromSeed(seedColor: _seed, brightness: brightness).copyWith(
          // Same as @color/splash_bg in android/app/src/main/res, so the splash blends into the app.
          surface: dark ? const Color(0xFF1A1113) : const Color(0xFFFFF8F7),
          primary: dark ? const Color(0xFFFF6B81) : const Color(0xFFE8334F),
          onPrimary: dark ? const Color(0xFF3F000C) : Colors.white,
          primaryContainer: dark
              ? const Color(0xFF5A1624)
              : const Color(0xFFFFE1E5),
          onPrimaryContainer: dark
              ? const Color(0xFFFFDADF)
              : const Color(0xFF5C0A1A),
        );
    final base = ThemeData(colorScheme: scheme, brightness: brightness);
    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: base.textTheme.copyWith(
        headlineSmall: base.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        labelLarge: base.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      splashFactory: InkSparkle.splashFactory,
    );
  }
}

/// Light, dark, or follow the phone. Chosen in Settings and remembered.
class ThemeChoice {
  ThemeChoice._();

  static const _key = 'themeMode';

  static final mode = ValueNotifier<ThemeMode>(ThemeMode.system);

  /// Reads the saved choice; call before the first frame so the app doesn't flash.
  static Future<void> load() async {
    try {
      final saved = await Ytdl.getSetting(_key)
          .timeout(const Duration(seconds: 2));
      mode.value = ThemeMode.values.firstWhere(
        (m) => m.name == saved,
        orElse: () => ThemeMode.system,
      );
    } catch (_) {
      // Keep following the phone.
    }
  }

  static void set(ThemeMode m) {
    mode.value = m;
    Ytdl.setSetting(_key, m.name).catchError((_) {});
  }
}
