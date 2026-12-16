import 'package:material_ui/material_ui.dart';

/// Stumpbook's colors: the greens of a woodlot, bark brown, and the amber of
/// fresh-cut growth rings.
class Brand {
  Brand._();

  static const forest = Color(0xFF2E5E3E);
  static const forestDark = Color(0xFF1C3B27);
  static const moss = Color(0xFF7C9A5B);
  static const bark = Color(0xFF7A5230);
  static const amber = Color(0xFFD9A441);
  static const paper = Color(0xFFFBF8F1);
  static const ink = Color(0xFF1F2A22);
  static const problem = Color(0xFFB3261E);
  static const warning = Color(0xFFB26B00);
  static const info = Color(0xFF4F6B7A);
  static const ok = Color(0xFF2E7D4F);

  static const displayFont = 'Fraunces';
  static const bodyFont = 'Inter';
}

class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final base = ColorScheme.fromSeed(
      seedColor: Brand.forest,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );
    final scheme = isDark
        ? base.copyWith(
            primary: const Color(0xFF9CCB9F),
            onPrimary: const Color(0xFF0E2615),
            secondary: const Color(0xFFE0B98F),
            tertiary: Brand.amber,
            surface: const Color(0xFF151C17),
            error: const Color(0xFFF2B8B5),
          )
        : base.copyWith(
            primary: Brand.forest,
            onPrimary: Colors.white,
            primaryContainer: const Color(0xFFD5E8D2),
            onPrimaryContainer: Brand.forestDark,
            secondary: Brand.bark,
            onSecondary: Colors.white,
            secondaryContainer: const Color(0xFFF1E2D2),
            onSecondaryContainer: const Color(0xFF3B2412),
            tertiary: const Color(0xFF8A6412),
            tertiaryContainer: const Color(0xFFF8E6BC),
            onTertiaryContainer: const Color(0xFF3A2A00),
            surface: Brand.paper,
            onSurface: Brand.ink,
            surfaceContainerLowest: Colors.white,
            surfaceContainerLow: const Color(0xFFF6F2E8),
            surfaceContainer: const Color(0xFFF1ECE0),
            surfaceContainerHigh: const Color(0xFFEBE5D8),
            surfaceContainerHighest: const Color(0xFFE4DDCE),
            outlineVariant: const Color(0xFFDDD6C6),
            error: Brand.problem,
          );

    final text = Typography.material2021(platform: TargetPlatform.android).black
        .apply(fontFamily: Brand.bodyFont, bodyColor: scheme.onSurface, displayColor: scheme.onSurface);
    TextStyle? display(TextStyle? s, {double? size, FontWeight weight = FontWeight.w600}) => s?.copyWith(
      fontFamily: Brand.displayFont,
      fontWeight: weight,
      fontSize: size ?? s.fontSize,
      letterSpacing: -0.2,
      height: 1.15,
    );
    final textTheme = text.copyWith(
      displayLarge: display(text.displayLarge),
      displayMedium: display(text.displayMedium),
      displaySmall: display(text.displaySmall, size: 34),
      headlineLarge: display(text.headlineLarge),
      headlineMedium: display(text.headlineMedium, size: 26),
      headlineSmall: display(text.headlineSmall, size: 22),
      titleLarge: display(text.titleLarge, size: 20),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0),
      titleSmall: text.titleSmall?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0),
      labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.1),
      bodyMedium: text.bodyMedium?.copyWith(height: 1.4),
      bodySmall: text.bodySmall?.copyWith(height: 1.35, color: scheme.onSurfaceVariant),
    );

    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: brightness,
      fontFamily: Brand.bodyFont,
      textTheme: textTheme,
      scaffoldBackgroundColor: scheme.surface,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: isDark ? const Color(0xFF1D261F) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: isDark ? 0.4 : 1)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? const Color(0xFF111713) : Colors.white,
        indicatorColor: scheme.primaryContainer,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStatePropertyAll(textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(textStyle: textTheme.labelLarge)),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        extendedTextStyle: textTheme.labelLarge,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF1D261F) : Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: BorderSide(color: scheme.outlineVariant),
        labelStyle: textTheme.labelMedium,
      ),
      listTileTheme: ListTileThemeData(shape: shape, contentPadding: const EdgeInsets.symmetric(horizontal: 16)),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
      ),
    );
  }
}
