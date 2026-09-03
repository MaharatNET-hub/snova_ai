import 'package:flutter/material.dart';

/// Design tokens ported from `src/styles.css`.
/// Primary: Royal Blue #1565FF. Secondary/success: #12B76A.
class AppColors {
  static const brand50 = Color(0xFFEEF4FF);
  static const brand100 = Color(0xFFD9E5FF);
  static const brand300 = Color(0xFF6E9BFF);
  static const brand500 = Color(0xFF1565FF);
  static const brand700 = Color(0xFF0B45C4);

  static const background = Color(0xFFF9FAFB);
  static const foreground = Color(0xFF0C111D);
  static const card = Color(0xFFFFFFFF);
  static const primary = Color(0xFF1565FF);
  static const secondary = Color(0xFF12B76A);
  static const success = Color(0xFF12B76A);
  static const muted = Color(0xFFF2F4F7);
  static const mutedForeground = Color(0xFF667085);
  static const border = Color(0xFFE4E7EC);
  static const destructive = Color(0xFFE5484D);

  static const slate50 = Color(0xFFF8FAFC);
  static const slate100 = Color(0xFFF1F5F9);
  static const slate200 = Color(0xFFE2E8F0);
  static const slate400 = Color(0xFF94A3B8);
  static const slate500 = Color(0xFF64748B);
  static const slate600 = Color(0xFF475569);
  static const slate700 = Color(0xFF334155);
  static const slate900 = Color(0xFF0F172A);
  static const slate950 = Color(0xFF020617);

  static const driverBg = Color(0xFFF3F5F9);
  static const indigo600 = Color(0xFF4F46E5);
  static const emerald500 = Color(0xFF10B981);
  static const amber500 = Color(0xFFF59E0B);
  static const sky500 = Color(0xFF0EA5E9);
  static const sky600 = Color(0xFF0284C7);
  static const sky50 = Color(0xFFF0F9FF);
  static const sky100 = Color(0xFFE0F2FE);
}

/// 20px premium corner radius (`--radius: 1.25rem`).
const double kRadius = 20;
const BorderRadius kCardRadius = BorderRadius.all(Radius.circular(kRadius));

/// Mobile-first shell width — the web app caps every portal at 480px.
const double kShellMaxWidth = 480;

/// `--shadow-ios`
const List<BoxShadow> kShadowIos = [
  BoxShadow(color: Color(0x0A101828), blurRadius: 2, offset: Offset(0, 1)),
  BoxShadow(color: Color(0x1A101828), blurRadius: 24, offset: Offset(0, 8), spreadRadius: -8),
];

/// `--shadow-soft`
const List<BoxShadow> kShadowSoft = [
  BoxShadow(color: Color(0x0A101828), blurRadius: 2, offset: Offset(0, 1)),
  BoxShadow(color: Color(0x14101828), blurRadius: 16, offset: Offset(0, 6), spreadRadius: -8),
];

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    // Bundled so Latin and Arabic text render identically without a CDN fetch.
    fontFamily: 'Cairo',
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      secondary: AppColors.secondary,
      surface: AppColors.card,
      error: AppColors.destructive,
    ),
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: 'Cairo',
      bodyColor: AppColors.foreground,
      displayColor: AppColors.foreground,
    ),
    cardTheme: CardThemeData(
      color: AppColors.card,
      elevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: kCardRadius),
      margin: EdgeInsets.zero,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
      ),
      hintStyle: const TextStyle(color: AppColors.mutedForeground, fontSize: 13),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.border, thickness: 1, space: 1),
  );
}
