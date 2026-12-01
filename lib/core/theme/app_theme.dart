import 'package:flutter/material.dart';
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
      secondary: AppColors.mint,
      error: AppColors.expense,
      surface: brightness == Brightness.dark
          ? AppColors.darkSurface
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
      textTheme: base.textTheme.copyWith(
        headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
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
        height: 72,
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.primaryContainer,
        labelTextStyle: WidgetStatePropertyAll(
          base.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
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
