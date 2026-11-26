import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppExtraColors extends ThemeExtension<AppExtraColors> {
  const AppExtraColors({
    required this.muted,
    required this.cardBorder,
    required this.softSurface,
    required this.shadowAmbient,
    required this.shadowCrisp,
    required this.fabGlowPrimary,
    required this.fabGlowAmbient,
  });

  final Color muted;
  final Color cardBorder;
  final Color softSurface;
  final Color shadowAmbient;
  final Color shadowCrisp;
  final Color fabGlowPrimary;
  final Color fabGlowAmbient;

  static const light = AppExtraColors(
    muted: Color(0xFF64748B),
    cardBorder: Color(0x0D1E2A44),
    softSurface: Color(0xFFF4ECE8),
    shadowAmbient: Color(0x0F1E2A44),
    shadowCrisp: Color(0x081E2A44),
    fabGlowPrimary: Color(0x47FF6B5B),
    fabGlowAmbient: Color(0x29FF6B5B),
  );

  static const dark = AppExtraColors(
    muted: Color(0xFF94A3B8),
    cardBorder: Color(0x14FFFFFF),
    softSurface: Color(0xFF232D42),
    shadowAmbient: Color(0x38000000),
    shadowCrisp: Color(0x1F000000),
    fabGlowPrimary: Color(0x47FF8A7C),
    fabGlowAmbient: Color(0x29FF8A7C),
  );

  @override
  AppExtraColors copyWith({
    Color? muted,
    Color? cardBorder,
    Color? softSurface,
    Color? shadowAmbient,
    Color? shadowCrisp,
    Color? fabGlowPrimary,
    Color? fabGlowAmbient,
  }) {
    return AppExtraColors(
      muted: muted ?? this.muted,
      cardBorder: cardBorder ?? this.cardBorder,
      softSurface: softSurface ?? this.softSurface,
      shadowAmbient: shadowAmbient ?? this.shadowAmbient,
      shadowCrisp: shadowCrisp ?? this.shadowCrisp,
      fabGlowPrimary: fabGlowPrimary ?? this.fabGlowPrimary,
      fabGlowAmbient: fabGlowAmbient ?? this.fabGlowAmbient,
    );
  }

  @override
  AppExtraColors lerp(ThemeExtension<AppExtraColors>? other, double t) {
    if (other is! AppExtraColors) return this;
    return AppExtraColors(
      muted: Color.lerp(muted, other.muted, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      softSurface: Color.lerp(softSurface, other.softSurface, t)!,
      shadowAmbient: Color.lerp(shadowAmbient, other.shadowAmbient, t)!,
      shadowCrisp: Color.lerp(shadowCrisp, other.shadowCrisp, t)!,
      fabGlowPrimary: Color.lerp(fabGlowPrimary, other.fabGlowPrimary, t)!,
      fabGlowAmbient: Color.lerp(fabGlowAmbient, other.fabGlowAmbient, t)!,
    );
  }
}

class TextCardColorOption {
  const TextCardColorOption({
    required this.name,
    required this.hex,
    required this.background,
    required this.foreground,
  });

  final String name;
  final String hex;
  final Color background;
  final Color foreground;
}

class AppTheme {
  AppTheme._();

  // Light palette (DESIGN.md prose)
  static const Color lightCanvas = Color(0xFFFFF9F6);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightPrimary = Color(0xFFFF6B5B);
  static const Color lightPrimaryContainer = Color(0xFFFFE8E5);
  static const Color lightOnPrimaryContainer = Color(0xFF4A120B);
  static const Color lightSecondary = Color(0xFF1E2A44);
  static const Color lightTertiary = Color(0xFF2EC4B6);
  static const Color lightMuted = Color(0xFF64748B);
  static const Color lightError = Color(0xFFBA1A1A);

  // Dark palette (DESIGN.md prose)
  static const Color darkBackground = Color(0xFF121824);
  static const Color darkSurface = Color(0xFF1A2234);
  static const Color darkPrimary = Color(0xFFFF8A7C);
  static const Color darkPrimaryContainer = Color(0xFF3E2226);
  static const Color darkText = Color(0xFFFFE8E5);
  static const Color darkTertiary = Color(0xFF45E2D4);
  static const Color darkError = Color(0xFFFFB4AB);

  static const List<TextCardColorOption> textCardPalette = [
    TextCardColorOption(
      name: 'Coral',
      hex: '#FF6B5B',
      background: Color(0xFFFFB4A8),
      foreground: Color(0xFF1E2A44),
    ),
    TextCardColorOption(
      name: 'Mint',
      hex: '#2EC4B6',
      background: Color(0xFF2EC4B6),
      foreground: Color(0xFF0A2422),
    ),
    TextCardColorOption(
      name: 'Navy',
      hex: '#1E2A44',
      background: Color(0xFF1E2A44),
      foreground: Color(0xFFFFF9F6),
    ),
    TextCardColorOption(
      name: 'Peach',
      hex: '#FFD3B6',
      background: Color(0xFFFFD3B6),
      foreground: Color(0xFF2E1E16),
    ),
    TextCardColorOption(
      name: 'Lavender',
      hex: '#C9B8FF',
      background: Color(0xFFC9B8FF),
      foreground: Color(0xFF1E1938),
    ),
    TextCardColorOption(
      name: 'Sun Yellow',
      hex: '#FFE082',
      background: Color(0xFFFFE082),
      foreground: Color(0xFF2D2306),
    ),
  ];

  static TextCardColorOption resolveTextCardColor(String? hex) {
    if (hex == null || hex.isEmpty) return textCardPalette.first;
    final normalized = hex.toUpperCase();
    for (final option in textCardPalette) {
      if (option.hex.toUpperCase() == normalized) return option;
    }
    try {
      final clean = normalized.replaceFirst('#', '');
      final value = int.parse(clean.length == 6 ? 'FF$clean' : clean, radix: 16);
      final bg = Color(value);
      final fg = bg.computeLuminance() > 0.45
          ? const Color(0xFF1E2A44)
          : const Color(0xFFFFF9F6);
      return TextCardColorOption(
        name: 'Custom',
        hex: hex,
        background: bg,
        foreground: fg,
      );
    } catch (_) {
      return textCardPalette.first;
    }
  }

  static List<BoxShadow> cardShadows(BuildContext context) {
    final extra = extraOf(context);
    return [
      BoxShadow(
        color: extra.shadowCrisp,
        blurRadius: 4,
        offset: const Offset(0, 2),
      ),
      BoxShadow(
        color: extra.shadowAmbient,
        blurRadius: 24,
        offset: const Offset(0, 10),
      ),
    ];
  }

  static List<BoxShadow> fabShadows(BuildContext context) {
    final extra = extraOf(context);
    return [
      BoxShadow(
        color: extra.fabGlowPrimary,
        blurRadius: 16,
        offset: const Offset(0, 8),
      ),
      BoxShadow(
        color: extra.fabGlowAmbient,
        blurRadius: 32,
        offset: const Offset(0, 16),
      ),
    ];
  }

  static AppExtraColors extraOf(BuildContext context) {
    return Theme.of(context).extension<AppExtraColors>() ??
        (Theme.of(context).brightness == Brightness.dark
            ? AppExtraColors.dark
            : AppExtraColors.light);
  }

  static ThemeData lightTheme() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: lightPrimary,
      onPrimary: Colors.white,
      primaryContainer: lightPrimaryContainer,
      onPrimaryContainer: lightOnPrimaryContainer,
      secondary: lightSecondary,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFE6ECF7),
      onSecondaryContainer: lightSecondary,
      tertiary: lightTertiary,
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFD6F7F4),
      onTertiaryContainer: Color(0xFF063B36),
      error: lightError,
      onError: Colors.white,
      errorContainer: Color(0xFFFFDAD6),
      onErrorContainer: Color(0xFF410002),
      surface: lightSurface,
      onSurface: lightSecondary,
      surfaceContainerLowest: lightSurface,
      surfaceContainerLow: Color(0xFFFFF4EE),
      surfaceContainer: Color(0xFFF6EFEA),
      surfaceContainerHigh: Color(0xFFEFE6E0),
      surfaceContainerHighest: Color(0xFFE8DDD6),
      onSurfaceVariant: lightMuted,
      outline: Color(0xFFCBD5E1),
      outlineVariant: Color(0xFFE2E8F0),
      shadow: Color(0xFF1E2A44),
      scrim: Color(0x661E2A44),
      inverseSurface: lightSecondary,
      onInverseSurface: lightCanvas,
      inversePrimary: darkPrimary,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: lightCanvas,
      extra: AppExtraColors.light,
    );
  }

  static ThemeData darkTheme() {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: darkPrimary,
      onPrimary: Color(0xFF2B0B08),
      primaryContainer: darkPrimaryContainer,
      onPrimaryContainer: darkText,
      secondary: darkText,
      onSecondary: darkBackground,
      secondaryContainer: Color(0xFF243047),
      onSecondaryContainer: darkText,
      tertiary: darkTertiary,
      onTertiary: Color(0xFF042623),
      tertiaryContainer: Color(0xFF133A37),
      onTertiaryContainer: Color(0xFFB3F8F0),
      error: darkError,
      onError: Color(0xFF690005),
      errorContainer: Color(0xFF531317),
      onErrorContainer: Color(0xFFFFDAD6),
      surface: darkSurface,
      onSurface: darkText,
      surfaceContainerLowest: darkBackground,
      surfaceContainerLow: Color(0xFF161D2D),
      surfaceContainer: darkSurface,
      surfaceContainerHigh: Color(0xFF222C42),
      surfaceContainerHighest: Color(0xFF2B3750),
      onSurfaceVariant: Color(0xFF94A3B8),
      outline: Color(0xFF475569),
      outlineVariant: Color(0xFF2D3A54),
      shadow: Colors.black,
      scrim: Color(0x99000000),
      inverseSurface: darkText,
      onInverseSurface: darkBackground,
      inversePrimary: lightPrimary,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: darkBackground,
      extra: AppExtraColors.dark,
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required Color scaffoldBackgroundColor,
    required AppExtraColors extra,
  }) {
    final baseTextTheme = GoogleFonts.plusJakartaSansTextTheme(
      colorScheme.brightness == Brightness.dark
          ? ThemeData.dark().textTheme
          : ThemeData.light().textTheme,
    ).apply(
      bodyColor: colorScheme.onSurface,
      displayColor: colorScheme.onSurface,
    );

    final textTheme = baseTextTheme.copyWith(
      headlineLarge: baseTextTheme.headlineLarge?.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
      ),
      headlineMedium: baseTextTheme.headlineMedium?.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      headlineSmall: baseTextTheme.headlineSmall?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      titleLarge: baseTextTheme.titleLarge?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: baseTextTheme.titleMedium?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: baseTextTheme.titleSmall?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: baseTextTheme.bodyLarge?.copyWith(
        fontSize: 16,
        height: 1.5,
      ),
      bodyMedium: baseTextTheme.bodyMedium?.copyWith(
        fontSize: 14,
        height: 1.45,
      ),
      bodySmall: baseTextTheme.bodySmall?.copyWith(
        fontSize: 12,
        color: extra.muted,
      ),
      labelLarge: baseTextTheme.labelLarge?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      labelMedium: baseTextTheme.labelMedium?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      labelSmall: baseTextTheme.labelSmall?.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackgroundColor,
      textTheme: textTheme,
      extensions: [extra],
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: colorScheme.onSurface,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: extra.cardBorder, width: 1.2),
        ),
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: const StadiumBorder(),
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          textStyle: textTheme.labelLarge?.copyWith(fontSize: 15),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: const StadiumBorder(),
          foregroundColor: colorScheme.onSurface,
          side: BorderSide(
            color: colorScheme.outline,
            width: 1.4,
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colorScheme.primary,
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: extra.cardBorder, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: extra.cardBorder, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colorScheme.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colorScheme.error, width: 2),
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: extra.muted),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        showDragHandle: true,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colorScheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onInverseSurface,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.onPrimary;
          }
          return colorScheme.onSurfaceVariant;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return colorScheme.surfaceContainerHigh;
        }),
      ),
      dividerTheme: const DividerThemeData(
        color: Colors.transparent,
        thickness: 0,
        space: 0,
      ),
    );
  }
}
