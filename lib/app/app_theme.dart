import 'package:flutter/material.dart';
import 'package:videodownloader/engine/ytdl.dart';

/// The app's look: one red-to-orange accent on calm surfaces (neutral grey and white in
/// light, warm dark in dark), soft rounded shapes.
class AppTheme {
  AppTheme._();

  static const _seed = Color(0xFFE53935);

  /// The accent used on the link card, the logo and the Download button.
  static const accent = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF2D55), Color(0xFFFF7A3D)],
  );

  /// Everything about audio (the "Audio" tags, the converter): a violet that sits next to the
  /// red-to-orange accent, and its lighter gradient for the converter's icon.
  static const audio = Color(0xFF8B5CF6);
  static const audioGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFA78BFA), Color(0xFFF472B6)],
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
    final seeded = ColorScheme.fromSeed(seedColor: _seed, brightness: brightness);
    final scheme = dark ? _darkScheme(seeded) : _lightScheme(seeded);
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

  /// Dark keeps the colours Flutter works out from the red seed (a warm, wine-dark page);
  /// only the main reds are set by hand, because the generated ones come out brownish.
  static ColorScheme _darkScheme(ColorScheme seeded) => seeded.copyWith(
    // Same as @color/splash_bg (values-night) in android/app/src/main/res, so the splash blends into the app.
    surface: const Color(0xFF1A1113),
    primary: const Color(0xFFFF6B81),
    onPrimary: const Color(0xFF3F000C),
    primaryContainer: const Color(0xFF5A1624),
    onPrimaryContainer: const Color(0xFFFFDADF),
  );

  /// Light is neutral on purpose: a cool grey page with white cards and dark ink text.
  /// The red seed tinted every surface pink, which made the whole app look pink; now the
  /// red-to-orange accent shows only where it is meant to (logo, link card, Download button,
  /// what is selected), and everything else stays out of its way.
  static ColorScheme _lightScheme(ColorScheme seeded) => seeded.copyWith(
    // Same as @color/splash_bg (values) in android/app/src/main/res, so the splash blends into the app.
    surface: const Color(0xFFF3F5F8),
    surfaceBright: Colors.white,
    surfaceDim: const Color(0xFFDDE1E7),
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Colors.white,
    surfaceContainer: Colors.white,
    surfaceContainerHigh: Colors.white,
    surfaceContainerHighest: const Color(0xFFE9EDF2),
    surfaceTint: Colors.transparent,
    onSurface: const Color(0xFF14181F),
    onSurfaceVariant: const Color(0xFF5A6472),
    outline: const Color(0xFF8A94A3),
    outlineVariant: const Color(0xFFD5DAE1),
    inverseSurface: const Color(0xFF242A33),
    onInverseSurface: const Color(0xFFF1F3F6),
    primary: const Color(0xFFE8334F),
    onPrimary: Colors.white,
    // What is selected gets a red outline and a red icon; its background stays a quiet grey.
    primaryContainer: const Color(0xFFEEF1F5),
    onPrimaryContainer: const Color(0xFF14181F),
    secondary: const Color(0xFF4A5565),
    onSecondary: Colors.white,
    secondaryContainer: const Color(0xFFE6EBF2),
    onSecondaryContainer: const Color(0xFF1C2530),
  );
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
