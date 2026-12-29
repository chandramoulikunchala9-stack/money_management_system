import 'package:material_ui/material_ui.dart';
import 'package:money_matters/core/theme/app_colors.dart';

abstract final class AppTheme {
  static ThemeData light({ColorScheme? dynamicScheme}) {
    final scheme = _harmonize(
      dynamicScheme ??
          ColorScheme.fromSeed(
            seedColor: AppColors.emerald,
            brightness: Brightness.light,
            surface: AppColors.lightBackground,
          ),
      Brightness.light,
    );
    return _theme(scheme);
  }

  static ThemeData dark({ColorScheme? dynamicScheme}) {
    final scheme = _harmonize(
      dynamicScheme ??
          ColorScheme.fromSeed(
            seedColor: AppColors.mint,
            brightness: Brightness.dark,
            surface: AppColors.darkBackground,
          ),
      Brightness.dark,
    );
    return _theme(scheme);
  }

  static ColorScheme _harmonize(ColorScheme source, Brightness brightness) {
    final fallback = ColorScheme.fromSeed(
      seedColor: brightness == Brightness.dark
          ? AppColors.mint
          : AppColors.emerald,
      brightness: brightness,
    );
    return source.copyWith(
      primary: brightness == Brightness.dark
          ? fallback.primary
          : AppColors.emerald,
      secondary: brightness == Brightness.dark
          ? const Color(0xFF6CE4B6)
          : const Color(0xFF00765B),
      error: brightness == Brightness.dark
          ? const Color(0xFFFFA19B)
          : const Color(0xFFBA3E40),
      primaryContainer: brightness == Brightness.dark
          ? const Color(0xFF144F44)
          : const Color(0xFFD7F4E7),
      onPrimaryContainer: brightness == Brightness.dark
          ? const Color(0xFFD0F9E7)
          : AppColors.emerald,
      surfaceContainerLow: brightness == Brightness.dark
          ? AppColors.darkSurface
          : Colors.white,
      surfaceContainerLowest: brightness == Brightness.dark
          ? AppColors.darkSurface
          : Colors.white,
      surfaceContainer: brightness == Brightness.dark
          ? AppColors.darkSurface
          : Colors.white,
      outlineVariant: brightness == Brightness.dark
          ? const Color(0xFF324251)
          : const Color(0xFFDDE7E4),
      onSurface: brightness == Brightness.dark
          ? const Color(0xFFEDF6F3)
          : const Color(0xFF142E2B),
      onSurfaceVariant: brightness == Brightness.dark
          ? const Color(0xFFB1C5C7)
          : const Color(0xFF526866),
      surface: brightness == Brightness.dark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
    );
  }

  static ThemeData _theme(ColorScheme scheme) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      visualDensity: VisualDensity.standard,
    );

    return base.copyWith(
      appBarTheme: AppBarThemeData(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: scheme.surface,
        centerTitle: false,
        titleSpacing: 20,
        titleTextStyle: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 22,
          height: 1.25,
          color: scheme.onSurface,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.65,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        foregroundColor: scheme.onPrimary,
        backgroundColor: scheme.primary,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      searchBarTheme: SearchBarThemeData(
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainerLow),
        side: WidgetStatePropertyAll(BorderSide(color: scheme.outlineVariant)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        linearTrackColor: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        linearMinHeight: 7,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.primary,
        subtitleTextStyle: base.textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      textTheme: base.textTheme.copyWith(
        titleSmall: TextStyle(
          color: scheme.onSurface,
          fontFamily: 'Roboto',
          fontSize: 15,
          height: 1.3,
          fontFeatures: const [FontFeature.tabularFigures()],
          fontWeight: FontWeight.w600,
        ),
        headlineSmall: base.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
        ),
        headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        titleMedium: TextStyle(
          color: scheme.onSurface,
          fontFamily: 'Roboto',
          fontSize: 17,
          height: 1.3,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 76,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.primaryContainer,
        labelTextStyle: WidgetStatePropertyAll(
          const TextStyle(
            fontSize: 12,
            height: 1.3,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.primaryContainer,
        useIndicator: true,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        side: BorderSide(color: scheme.outlineVariant),
        selectedColor: scheme.primaryContainer,
        showCheckmark: false,
        shape: const StadiumBorder(),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
