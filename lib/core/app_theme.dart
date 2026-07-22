import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// ثيم مشترَك لجميع شاشات سند (خط Tajawal + هوية الهوّة بين العنابي والذهبي والبيج).
ThemeData sanadTheme() {
  const maroon = SanadColors.maroon;
  const beige = SanadColors.patternWarm;
  final baseScheme = ColorScheme.fromSeed(
    seedColor: maroon,
    secondary: SanadColors.gold,
    surface: beige,
    brightness: Brightness.light,
    primary: maroon,
    onPrimary: SanadColors.gold,
  );
  final baseText = ThemeData(brightness: Brightness.light).textTheme;
  return ThemeData(
    useMaterial3: true,
    colorScheme: baseScheme,
    scaffoldBackgroundColor: beige,
    textTheme: GoogleFonts.tajawalTextTheme(baseText).apply(
      bodyColor: SanadColors.deepGray,
      displayColor: maroon,
    ),
    appBarTheme: AppBarTheme(
      centerTitle: true,
      backgroundColor: maroon,
      foregroundColor: SanadColors.gold,
      titleTextStyle: GoogleFonts.tajawal(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: SanadColors.gold,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.88),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: SanadColors.gold, width: 1.4),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: SanadColors.gold, width: 1.2),
      ),
      labelStyle: GoogleFonts.tajawal(color: maroon.withValues(alpha: 0.9)),
      hintStyle:
          GoogleFonts.tajawal(color: SanadColors.deepGray.withValues(alpha: 0.55)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
  );
}
