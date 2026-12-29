import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Blue means "you can tap this" and the fastest pickup; green (tertiary) means
/// the cheapest fare. Cards sit on a slightly darker ground.
ThemeData cabTheme(Brightness brightness) {
  final light = brightness == Brightness.light;
  Color c(int l, int d) => Color(light ? l : d);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF1D4FD7),
        brightness: brightness,
      ).copyWith(
        primary: c(0xFF1D4FD7, 0xFFA8C7FA),
        onPrimary: c(0xFFFFFFFF, 0xFF062E6F),
        primaryContainer: c(0xFFE6EDFF, 0xFF1B3F78),
        onPrimaryContainer: c(0xFF1740AE, 0xFFD6E3FF),
        tertiary: c(0xFF0B7A43, 0xFF7FDA93),
        tertiaryContainer: c(0xFFE3F5EB, 0xFF143D24),
        onTertiaryContainer: c(0xFF07603A, 0xFFB5F0C2),
        surface: c(0xFFF5F6F8, 0xFF101216),
        surfaceContainerLowest: c(0xFFFFFFFF, 0xFF1B1E24),
        surfaceContainerHighest: c(0xFFE6E9EF, 0xFF2B2F37),
        onSurface: c(0xFF1B2333, 0xFFE4E6EB),
        onSurfaceVariant: c(0xFF556070, 0xFFBDC1CB),
        outline: c(0xFF747D8E, 0xFF8B919D),
        outlineVariant: c(0xFFDCE0E7, 0xFF3A3F49),
      );
  // Component styles start from the platform's own type.
  final type = ThemeData(brightness: brightness).textTheme;
  final card = scheme.surfaceContainerLowest;
  final button = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(64, 52)),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    textStyle: WidgetStatePropertyAll(
      type.labelLarge?.copyWith(fontSize: 17, fontWeight: FontWeight.w600),
    ),
  );

  return ThemeData(
    colorScheme: scheme,
    // Material's extra letter spacing looks loose in Apple's typeface.
    typography: Typography.material2021(
      platform: defaultTargetPlatform,
      colorScheme: scheme,
      englishLike: Typography.englishLike2021.apply(letterSpacingFactor: 0),
    ),
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: card,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: type.titleLarge?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    filledButtonTheme: FilledButtonThemeData(style: button),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      space: 1,
      thickness: 1,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: card,
      selectedColor: scheme.primary,
      showCheckmark: false,
      side: BorderSide(color: scheme.outlineVariant),
      shape: const StadiumBorder(),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// Figures that line up in columns.
const figures = [FontFeature.tabularFigures()];

/// Large text needs stacked layouts instead of side-by-side ones.
bool textIsLarge(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 22;
