import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'colors.dart';

/// Serif for headlines (Newsreader), Figtree for everything else, as on the web.
TextStyle serif({double size = 26, FontWeight weight = FontWeight.w500, Color color = BrandColors.ink, double? height}) =>
    GoogleFonts.newsreader(fontSize: size, fontWeight: weight, color: color, height: height, letterSpacing: -0.3);

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: BrandColors.brand700,
      primary: BrandColors.brand700,
      onPrimary: Colors.white,
      secondary: BrandColors.accent,
      surface: Colors.white,
      onSurface: BrandColors.ink,
      outline: BrandColors.line,
      outlineVariant: BrandColors.line,
    ),
    scaffoldBackgroundColor: BrandColors.canvas,
  );

  final text = GoogleFonts.figtreeTextTheme(base.textTheme).apply(bodyColor: BrandColors.ink, displayColor: BrandColors.ink);

  OutlineInputBorder border(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c, width: w));

  return base.copyWith(
    textTheme: text.copyWith(
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: BrandColors.brand900, fontSize: 18),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 16),
      bodyMedium: text.bodyMedium?.copyWith(fontSize: 14.5, height: 1.45),
      bodySmall: text.bodySmall?.copyWith(color: BrandColors.muted, fontSize: 12.5),
      labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 15),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: BrandColors.canvas,
      surfaceTintColor: Colors.transparent,
      foregroundColor: BrandColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      shadowColor: BrandColors.line,
      centerTitle: false,
      titleTextStyle: GoogleFonts.figtree(fontSize: 17, fontWeight: FontWeight.w700, color: BrandColors.ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: BrandColors.brand700,
        foregroundColor: Colors.white,
        disabledBackgroundColor: BrandColors.brand200,
        disabledForegroundColor: Colors.white,
        minimumSize: const Size(64, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: GoogleFonts.figtree(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: BrandColors.brand800,
        backgroundColor: Colors.white,
        minimumSize: const Size(64, 50),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        side: const BorderSide(color: BrandColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: GoogleFonts.figtree(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: BrandColors.brand700,
        textStyle: GoogleFonts.figtree(fontSize: 14, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      border: border(BrandColors.line),
      enabledBorder: border(BrandColors.line),
      focusedBorder: border(BrandColors.brand700, 1.6),
      errorBorder: border(BrandColors.wrong),
      focusedErrorBorder: border(BrandColors.wrong, 1.6),
      labelStyle: GoogleFonts.figtree(color: BrandColors.muted, fontSize: 14.5),
      floatingLabelStyle: GoogleFonts.figtree(color: BrandColors.brand700, fontWeight: FontWeight.w600),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: BrandColors.brand100,
      height: 66,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => GoogleFonts.figtree(
          fontSize: 11.5,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? BrandColors.brand800 : BrandColors.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? BrandColors.brand800 : BrandColors.muted, size: 23),
      ),
    ),
    dividerTheme: const DividerThemeData(color: BrandColors.line, thickness: 1, space: 1),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: BrandColors.ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    chipTheme: base.chipTheme.copyWith(
      side: const BorderSide(color: BrandColors.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      backgroundColor: Colors.white,
      selectedColor: BrandColors.brand700,
      labelStyle: GoogleFonts.figtree(fontSize: 13, fontWeight: FontWeight.w600, color: BrandColors.ink),
    ),
  );
}
