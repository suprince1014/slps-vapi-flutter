import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Subtle, non-neon color specification for glassmorphic cards.
class CardColorSpec {
  final Color tint;
  final Color border;
  final Color iconBg;
  final Color iconColor;
  final List<Color>? gradientColors;

  const CardColorSpec({
    required this.tint,
    required this.border,
    required this.iconBg,
    required this.iconColor,
    this.gradientColors,
  });
}

/// Design tokens and ThemeData for the SLPS Vapi application:
/// Royal Blue Glassmorphism (Light) & True Black Obsidian (Dark).
class AppTheme {
  static const String _darkModePrefKey = 'slps_dark_mode_enabled';

  /// Reactive theme mode notifier listened to by [SlpsApp].
  static final ValueNotifier<ThemeMode> themeModeNotifier =
      ValueNotifier<ThemeMode>(ThemeMode.light);

  static bool get isDark => themeModeNotifier.value == ThemeMode.dark;

  static Future<void> loadSavedTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final darkEnabled = prefs.getBool(_darkModePrefKey) ?? false;
      themeModeNotifier.value = darkEnabled ? ThemeMode.dark : ThemeMode.light;
    } catch (_) {
      themeModeNotifier.value = ThemeMode.light;
    }
  }

  static Future<void> setDarkMode(bool enabled) async {
    themeModeNotifier.value = enabled ? ThemeMode.dark : ThemeMode.light;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_darkModePrefKey, enabled);
    } catch (_) {}
  }

  // ==========================================
  // 1. ADAPTIVE COLOR TOKENS (LIGHT + BLACK DARK)
  // ==========================================

  // Canvas background: Soft ice-blue in light, true pure black in dark
  static Color get paper =>
      isDark ? const Color(0xFF000000) : const Color(0xFFEEF4FC);

  // Elevated surface for cards, sheets & dialogs
  static Color get surfaceWhite =>
      isDark ? const Color(0xFF10131A) : const Color(0xFFFFFFFF);

  // Subtle alternating surface
  static Color get surfaceAlt =>
      isDark ? const Color(0xFF181C26) : const Color(0xFFE1ECFA);

  // Primary ink for crisp readability
  static Color get ink =>
      isDark ? const Color(0xFFF3F6FC) : const Color(0xFF0D2246);

  // Secondary muted text
  static Color get muted =>
      isDark ? const Color(0xFF9BA8BE) : const Color(0xFF4A6282);

  // Divider & border lines
  static Color get line =>
      isDark ? const Color(0xFF252C3B) : const Color(0xFFC5D7EE);

  // Primary Royal Blue
  static Color get primaryBlue =>
      isDark ? const Color(0xFF3B82F6) : const Color(0xFF0B3B8C);
  static Color get primaryBlueHover =>
      isDark ? const Color(0xFF2563EB) : const Color(0xFF072B6B);
  static const Color onPrimary = Colors.white;

  // Extended Royal Blue & Text Tokens
  static const Color deepNavy = Color(0xFF04183D);
  static const Color royalNavy = Color(0xFF08275E);
  static Color get royalBlue => primaryBlue;
  static const Color vibrantBlue = Color(0xFF1D5FD6);
  static const Color skyBlue = Color(0xFF60A5FA);
  static Color get iceBlue =>
      isDark ? const Color(0xFF17243A) : const Color(0xFFDBEAFE);
  static const Color cyan = Color(0xFF38BDF8);
  static const Color pureWhite = Colors.white;
  static const Color textWhite = Colors.white;
  static Color get textPrimary => ink;
  static Color get textSecondary => muted;

  static const LinearGradient royalBlueGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF1550B5),
      Color(0xFF1D64D8),
      Color(0xFF2E7DF0),
    ],
  );

  static List<Color> get skyBlueGradientColors => isDark
      ? const [Color(0xFF121824), Color(0xFF172133)]
      : const [Color(0xFFEFF6FF), Color(0xFFDBEAFE)];

  // Accent Vibrant Royal Blue
  static Color get accentBlue =>
      isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D5FD6);

  // Soft Royal-Sky tint for icon badges and highlights
  static Color get blueTint =>
      isDark ? const Color(0xFF132238) : const Color(0xFFE2EDFC);

  // Secondary Muted Royal-Slate
  static Color get secondarySlate =>
      isDark ? const Color(0xFF60A5FA) : const Color(0xFF2B5EA8);
  static Color get secondarySlateLight =>
      isDark ? const Color(0xFF141E2E) : const Color(0xFFE8F0FC);
  static Color get secondarySlateBorder =>
      isDark ? const Color(0xFF2A3B56) : const Color(0xFFBDD2F0);

  // Legacy Brand Aliases mapped to the Adaptive Blue Theme
  static Color get greenDark => primaryBlue;
  static Color get greenDarkHover => primaryBlueHover;
  static Color get green => accentBlue;
  static Color get greenLight => blueTint;

  static Color get terracotta => secondarySlate;
  static Color get terracottaLight => secondarySlateLight;
  static Color get terracottaBorder => secondarySlateBorder;

  // Muted Heritage Gold
  static Color get gold =>
      isDark ? const Color(0xFFFBBF24) : const Color(0xFFB8862D);
  static Color get goldLight =>
      isDark ? const Color(0xFF241D0D) : const Color(0xFFFAF4E8);

  // Info Blue
  static Color get blue =>
      isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
  static Color get blueLight =>
      isDark ? const Color(0xFF111C2E) : const Color(0xFFEDF4FE);

  // Alert Red
  static Color get danger =>
      isDark ? const Color(0xFFF87171) : const Color(0xFFC2413B);
  static Color get dangerLight =>
      isDark ? const Color(0xFF2A1416) : const Color(0xFFFDF1F0);

  // ==========================================
  // 2. DISTINCT LOW-CONTRAST CARD PALETTE
  // ==========================================
  static const List<CardColorSpec> _lightCardPalette = [
    // 0: Royal Cobalt
    CardColorSpec(
      tint: Color(0xFFD6E6FF),
      border: Color(0xFFB3CFFA),
      iconBg: Color(0xFFDCEBFF),
      iconColor: Color(0xFF0B3B8C),
    ),
    // 1: Royal Indigo
    CardColorSpec(
      tint: Color(0xFFDCE3FF),
      border: Color(0xFFBAC8FD),
      iconBg: Color(0xFFE3E9FF),
      iconColor: Color(0xFF1D4ED8),
    ),
    // 2: Soft Royal-Teal
    CardColorSpec(
      tint: Color(0xFFD5EFF4),
      border: Color(0xFFB2DFE8),
      iconBg: Color(0xFFDEF4F8),
      iconColor: Color(0xFF155E75),
    ),
    // 3: Powder Royal Sky
    CardColorSpec(
      tint: Color(0xFFD9EEFE),
      border: Color(0xFFB0DEFD),
      iconBg: Color(0xFFE2F3FE),
      iconColor: Color(0xFF0F4C81),
    ),
    // 4: Cool Sapphire-Lavender
    CardColorSpec(
      tint: Color(0xFFE7E4FE),
      border: Color(0xFFCFC8FC),
      iconBg: Color(0xFFEDEAFE),
      iconColor: Color(0xFF4338CA),
    ),
    // 5: Soft Emerald-Slate
    CardColorSpec(
      tint: Color(0xFFD7F2E9),
      border: Color(0xFFB0E4D3),
      iconBg: Color(0xFFE0F6EE),
      iconColor: Color(0xFF047857),
    ),
    // 6: Soft Champagne-Gold
    CardColorSpec(
      tint: Color(0xFFF4EFE4),
      border: Color(0xFFE5DCC8),
      iconBg: Color(0xFFF7F3EA),
      iconColor: Color(0xFF7A6338),
    ),
    // 7: Soft Rose-Slate
    CardColorSpec(
      tint: Color(0xFFF5E8EE),
      border: Color(0xFFE7CED9),
      iconBg: Color(0xFFF8EEF2),
      iconColor: Color(0xFF991B1B),
    ),
  ];

  static const List<CardColorSpec> _darkCardPalette = [
    // 0: Obsidian Cobalt
    CardColorSpec(
      tint: Color(0xFF101724),
      border: Color(0xFF23324D),
      iconBg: Color(0xFF18263E),
      iconColor: Color(0xFF60A5FA),
    ),
    // 1: Obsidian Indigo
    CardColorSpec(
      tint: Color(0xFF121626),
      border: Color(0xFF273052),
      iconBg: Color(0xFF1C2340),
      iconColor: Color(0xFF818CF8),
    ),
    // 2: Obsidian Teal
    CardColorSpec(
      tint: Color(0xFF0E1B20),
      border: Color(0xFF1F3842),
      iconBg: Color(0xFF152A33),
      iconColor: Color(0xFF38BDF8),
    ),
    // 3: Obsidian Sky
    CardColorSpec(
      tint: Color(0xFF0F1824),
      border: Color(0xFF21344D),
      iconBg: Color(0xFF17273D),
      iconColor: Color(0xFF60A5FA),
    ),
    // 4: Obsidian Lavender
    CardColorSpec(
      tint: Color(0xFF151424),
      border: Color(0xFF2E2A4D),
      iconBg: Color(0xFF211E3A),
      iconColor: Color(0xFFA78BFA),
    ),
    // 5: Obsidian Emerald
    CardColorSpec(
      tint: Color(0xFF0E1C18),
      border: Color(0xFF1E3B32),
      iconBg: Color(0xFF152D26),
      iconColor: Color(0xFF34D399),
    ),
    // 6: Obsidian Gold
    CardColorSpec(
      tint: Color(0xFF1C1810),
      border: Color(0xFF3B321E),
      iconBg: Color(0xFF2B2415),
      iconColor: Color(0xFFFBBF24),
    ),
    // 7: Obsidian Rose
    CardColorSpec(
      tint: Color(0xFF1E1216),
      border: Color(0xFF3D232B),
      iconBg: Color(0xFF2E1920),
      iconColor: Color(0xFFF87171),
    ),
  ];

  static List<CardColorSpec> get cardPalette =>
      isDark ? _darkCardPalette : _lightCardPalette;

  static CardColorSpec cardSpecAt(int index) =>
      cardPalette[index % cardPalette.length];

  // Convenience Aliases
  static Color get creamBackground => paper;
  static Color get softBorder => line;
  static Color get textCharcoal => ink;
  static Color get textMuted => muted;
  static Color get heritageOchre => primaryBlue;
  static Color get deepTerracotta => secondarySlate;
  static Color get urgentRed => danger;
  static Color get urgentRedBg => dangerLight;
  static Color get verifiedGreen => primaryBlue;
  static Color get verifiedGreenBg => blueTint;
  static Color get infoBlue => blue;
  static Color get infoBlueBg => blueLight;

  // ==========================================
  // 3. THEME DATA CONFIGURATION
  // ==========================================
  static ThemeData get lightTheme => _buildTheme(dark: false);
  static ThemeData get darkTheme => _buildTheme(dark: true);

  static ThemeData _buildTheme({required bool dark}) {
    final bg = dark ? const Color(0xFF000000) : const Color(0xFFEEF4FC);
    final surface = dark ? const Color(0xFF10131A) : const Color(0xFFFFFFFF);
    final textInk = dark ? const Color(0xFFF3F6FC) : const Color(0xFF0D2246);
    final textMutedColor =
        dark ? const Color(0xFF9BA8BE) : const Color(0xFF4A6282);
    final borderLine = dark ? const Color(0xFF252C3B) : const Color(0xFFC5D7EE);
    final primary = dark ? const Color(0xFF3B82F6) : const Color(0xFF0B3B8C);
    final secondary = dark ? const Color(0xFF60A5FA) : const Color(0xFF2B5EA8);
    final err = dark ? const Color(0xFFF87171) : const Color(0xFFC2413B);

    return ThemeData(
      useMaterial3: true,
      brightness: dark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: bg,
      canvasColor: surface,
      colorScheme: dark
          ? ColorScheme.dark(
              primary: primary,
              secondary: secondary,
              surface: surface,
              error: err,
              onPrimary: Colors.white,
              onSecondary: Colors.black,
              onSurface: textInk,
            )
          : ColorScheme.light(
              primary: primary,
              secondary: secondary,
              surface: surface,
              error: err,
              onPrimary: Colors.white,
              onSecondary: Colors.white,
              onSurface: textInk,
            ),
      fontFamily: GoogleFonts.dmSans().fontFamily,
      textTheme: TextTheme(
        displayLarge: GoogleFonts.dmSans(
          fontSize: 34,
          fontWeight: FontWeight.w800,
          color: textInk,
          letterSpacing: -0.8,
          height: 1.15,
        ),
        displayMedium: GoogleFonts.dmSans(
          fontSize: 26,
          fontWeight: FontWeight.w800,
          color: textInk,
          letterSpacing: -0.5,
          height: 1.25,
        ),
        titleLarge: GoogleFonts.dmSans(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: textInk,
        ),
        titleMedium: GoogleFonts.dmSans(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: textInk,
        ),
        bodyLarge: GoogleFonts.dmSans(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: textInk,
          height: 1.55,
        ),
        bodyMedium: GoogleFonts.dmSans(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: textInk,
          height: 1.45,
        ),
        bodySmall: GoogleFonts.dmSans(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: textMutedColor,
        ),
        labelLarge: GoogleFonts.dmSans(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: textInk,
        elevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: GoogleFonts.dmSans(
          fontSize: 18.5,
          fontWeight: FontWeight.w800,
          color: textInk,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface.withValues(alpha: dark ? 0.85 : 0.50),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderLine.withValues(alpha: 0.75), width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark
            ? const Color(0xFF141821)
            : surface.withValues(alpha: 0.75),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: borderLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: borderLine),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: err),
        ),
        hintStyle: GoogleFonts.dmSans(
          color: textMutedColor,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        labelStyle: GoogleFonts.dmSans(
          color: textInk,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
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
          foregroundColor: primary,
          side: BorderSide(
            color: dark ? borderLine : const Color(0xFFB5C7DE),
            width: 1.2,
          ),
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
      dividerTheme: DividerThemeData(
        color: borderLine,
        thickness: 1,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: dark ? const Color(0xFF10141D) : const Color(0xFFF5F9FE),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderLine),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderLine),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return textMutedColor;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return primary;
          return dark ? const Color(0xFF1F2633) : const Color(0xFFD5E2F3);
        }),
      ),
    );
  }
}
