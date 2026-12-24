import 'package:flutter/material.dart';

class AppTheme {
  // Brand tokens selaras tema Web SIMRT Modern (Medical Cerulean / Cyan-Blue)
  static const Color brandPrimary = Color(0xFF1682AB);
  static const Color brandAccent = Color(0xFF229EC4);
  static const Color brandDark = Color(0xFF126D90);
  static const Color brandSoft = Color(0xFFEAF6FA);
  static const Color brandBorder = Color(0xFFCDE2E8);
  static const Color onBrandMuted = Color(0xFFD9F0F7);
  static const Color onBrandBorder = Color(0x8CFFFFFF);

  // Neutral surface & text tokens (Ice-Blue / Slate)
  static const Color surfaceBg = Color(0xFFF0F6FA);
  static const Color surfaceCard = Color(0xFFFFFFFF);
  static const Color neutralSoft = Color(0xFFEFF6F8);
  static const Color borderColor = Color(0xFFDCEBF3);
  static const Color borderStrong = Color(0xFFBBD4E2);
  static const Color textPrimary = Color(0xFF102A3C);
  static const Color textSecondary = Color(0xFF3F5B69);
  static const Color textMuted = Color(0xFF5A7482);

  // Semantic status tokens (kontras >= 5.2:1 pada soft surface, tone kalem tanpa neon)
  static const Color successPrimary = Color(0xFF11694D);
  static const Color successSoft = Color(0xFFE8F7F2);
  static const Color successBorder = Color(0xFFCBECE1);

  static const Color warningPrimary = Color(0xFF92400E);
  static const Color warningSoft = Color(0xFFFEF3C7);
  static const Color warningBorder = Color(0xFFF5DFA0);

  static const Color dangerPrimary = Color(0xFFB91C1C);
  static const Color dangerSoft = Color(0xFFFEE2E2);
  static const Color dangerBorder = Color(0xFFF7CACA);

  static const double maxContentWidth = 760.0;

  /// Angka selebar sama (tabular-nums) untuk KPI, tanggal, jam, dan stempel waktu.
  static const List<FontFeature> tabularNums = [FontFeature.tabularFigures()];

  /// Skala tipografi nyaman di layar HP (lebih besar & tegas, proporsional):
  /// 3 bobot (400, 600, 700), line-height unitless per peran.
  static const TextTheme _textTheme = TextTheme(
    headlineSmall: TextStyle(
      fontSize: 26,
      fontWeight: FontWeight.w700,
      height: 1.25,
      letterSpacing: -0.3,
      color: textPrimary,
    ),
    titleLarge: TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w700,
      height: 1.25,
      letterSpacing: -0.2,
      color: textPrimary,
    ),
    titleMedium: TextStyle(
      fontSize: 19,
      fontWeight: FontWeight.w700,
      height: 1.3,
      letterSpacing: -0.1,
      color: textPrimary,
    ),
    titleSmall: TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w600,
      height: 1.35,
      color: textPrimary,
    ),
    bodyLarge: TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: textPrimary,
    ),
    bodyMedium: TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: textPrimary,
    ),
    bodySmall: TextStyle(
      fontSize: 15.5,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: textSecondary,
    ),
    labelLarge: TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      height: 1.25,
      color: textPrimary,
    ),
    labelMedium: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.3,
      color: textSecondary,
    ),
    labelSmall: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.35,
      color: textSecondary,
    ),
  );

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: brandPrimary,
      brightness: Brightness.light,
    ).copyWith(
      primary: brandPrimary,
      onPrimary: Colors.white,
      primaryContainer: brandSoft,
      onPrimaryContainer: brandPrimary,
      secondary: textSecondary,
      onSecondary: Colors.white,
      secondaryContainer: neutralSoft,
      onSecondaryContainer: textPrimary,
      surface: surfaceCard,
      onSurface: textPrimary,
      onSurfaceVariant: textSecondary,
      surfaceContainerLowest: surfaceCard,
      surfaceContainerLow: surfaceBg,
      surfaceContainer: neutralSoft,
      surfaceContainerHigh: surfaceCard,
      surfaceContainerHighest: neutralSoft,
      outline: borderStrong,
      outlineVariant: borderColor,
      error: dangerPrimary,
      onError: Colors.white,
      errorContainer: dangerSoft,
      onErrorContainer: dangerPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      textTheme: _textTheme,
      scaffoldBackgroundColor: surfaceBg,
      dividerTheme: const DividerThemeData(
        color: borderColor,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: surfaceCard,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: _textTheme.titleLarge,
        shape: const Border(bottom: BorderSide(color: borderColor)),
      ),
      cardTheme: CardThemeData(
        color: surfaceCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: borderColor),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: borderColor),
        ),
        titleTextStyle: _textTheme.titleLarge,
        contentTextStyle: _textTheme.bodyMedium?.copyWith(color: textSecondary),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surfaceCard,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: borderStrong,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: textPrimary,
        contentTextStyle: _textTheme.bodyMedium?.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: surfaceCard,
        indicatorColor: brandSoft,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 13,
            height: 1.2,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected ? brandPrimary : textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 26,
            color: selected ? brandPrimary : textSecondary,
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: brandPrimary,
          foregroundColor: Colors.white,
          textStyle: _textTheme.labelLarge,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          textStyle: _textTheme.labelLarge,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: const BorderSide(color: borderColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: brandPrimary,
          textStyle: _textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceCard,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        labelStyle: _textTheme.bodyMedium?.copyWith(color: textSecondary),
        hintStyle: _textTheme.bodyMedium?.copyWith(color: textMuted),
        prefixIconColor: textSecondary,
        suffixIconColor: textSecondary,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: brandPrimary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: dangerPrimary),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: dangerPrimary, width: 1.5),
        ),
      ),
    );
  }
}
