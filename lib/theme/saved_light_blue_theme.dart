import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_theme.dart' show CardColorSpec;

/// Saved snapshot of the Professional Light-Blue Glassmorphism Theme
/// so it can be restored or reused at any time.
class SavedLightBlueTheme {
  static const Color paper = Color(0xFFF1F6FC);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color surfaceAlt = Color(0xFFE6EFF9);
  static const Color ink = Color(0xFF162A45);
  static const Color muted = Color(0xFF5A6E87);
  static const Color line = Color(0xFFD0DFEF);

  static const Color primaryBlue = Color(0xFF1E56A0);
  static const Color primaryBlueHover = Color(0xFF163E75);
  static const Color accentBlue = Color(0xFF3E6FA8);
  static const Color blueTint = Color(0xFFE5EFFA);

  static const Color secondarySlate = Color(0xFF4F7CAC);
  static const Color secondarySlateLight = Color(0xFFEBF2FA);
  static const Color secondarySlateBorder = Color(0xFFC9DBEE);

  static const Color gold = Color(0xFFB8862D);
  static const Color goldLight = Color(0xFFFAF4E8);
  static const Color blue = Color(0xFF2563EB);
  static const Color blueLight = Color(0xFFEDF4FE);
  static const Color danger = Color(0xFFC2413B);
  static const Color dangerLight = Color(0xFFFDF1F0);

  static const List<CardColorSpec> cardPalette = [
    CardColorSpec(
      tint: Color(0xFFDBEAFE),
      border: Color(0xFFBFDBFE),
      iconBg: Color(0xFFE0ECFF),
      iconColor: Color(0xFF1E56A0),
    ),
    CardColorSpec(
      tint: Color(0xFFE0E7FF),
      border: Color(0xFFC7D2FE),
      iconBg: Color(0xFFE6EBFF),
      iconColor: Color(0xFF3B5998),
    ),
    CardColorSpec(
      tint: Color(0xFFD9F0F4),
      border: Color(0xFFBBE3EA),
      iconBg: Color(0xFFE2F5F8),
      iconColor: Color(0xFF1D6F7A),
    ),
    CardColorSpec(
      tint: Color(0xFFE0F2FE),
      border: Color(0xFFBAE6FD),
      iconBg: Color(0xFFE6F5FE),
      iconColor: Color(0xFF1C6B9E),
    ),
    CardColorSpec(
      tint: Color(0xFFECE9FE),
      border: Color(0xFFD8D2FC),
      iconBg: Color(0xFFF1EFFE),
      iconColor: Color(0xFF534B9B),
    ),
    CardColorSpec(
      tint: Color(0xFFDDF3EC),
      border: Color(0xFFBDE6D8),
      iconBg: Color(0xFFE4F6F0),
      iconColor: Color(0xFF286E5C),
    ),
    CardColorSpec(
      tint: Color(0xFFF4EFE4),
      border: Color(0xFFE5DCC8),
      iconBg: Color(0xFFF7F3EA),
      iconColor: Color(0xFF7A6338),
    ),
    CardColorSpec(
      tint: Color(0xFFF5E8EE),
      border: Color(0xFFE7CED9),
      iconBg: Color(0xFFF8EEF2),
      iconColor: Color(0xFF8C465A),
    ),
  ];

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: paper,
      colorScheme: const ColorScheme.light(
        primary: primaryBlue,
        secondary: secondarySlate,
        surface: surfaceWhite,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: ink,
      ),
      fontFamily: GoogleFonts.dmSans().fontFamily,
      textTheme: TextTheme(
        displayLarge: GoogleFonts.dmSans(
          fontSize: 34,
          fontWeight: FontWeight.w800,
          color: ink,
          letterSpacing: -0.8,
          height: 1.15,
        ),
        displayMedium: GoogleFonts.dmSans(
          fontSize: 26,
          fontWeight: FontWeight.w800,
          color: ink,
          letterSpacing: -0.5,
          height: 1.25,
        ),
        titleLarge: GoogleFonts.dmSans(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: ink,
        ),
        titleMedium: GoogleFonts.dmSans(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
        bodyLarge: GoogleFonts.dmSans(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: ink,
          height: 1.55,
        ),
        bodyMedium: GoogleFonts.dmSans(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: ink,
          height: 1.45,
        ),
        bodySmall: GoogleFonts.dmSans(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: muted,
        ),
        labelLarge: GoogleFonts.dmSans(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: paper,
        foregroundColor: ink,
        elevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: GoogleFonts.dmSans(
          fontSize: 18.5,
          fontWeight: FontWeight.w800,
          color: ink,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceWhite.withValues(alpha: 0.50),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: line.withValues(alpha: 0.75), width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceWhite.withValues(alpha: 0.75),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: primaryBlue, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: danger),
        ),
        hintStyle: GoogleFonts.dmSans(
            color: muted, fontSize: 14, fontWeight: FontWeight.w500),
        labelStyle: GoogleFonts.dmSans(
            color: ink, fontSize: 14, fontWeight: FontWeight.w600),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          textStyle: GoogleFonts.dmSans(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryBlue,
          side: const BorderSide(color: Color(0xFFB5C7DE), width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          textStyle: GoogleFonts.dmSans(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: line,
        thickness: 1,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFFF5F9FE),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: line),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      ),
    );
  }
}
