import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Color tokens for the Forge Command dark technical interface.
abstract final class ForgeColors {
  static const Color canvas = Color(0xFF0A0D12);
  static const Color surface = Color(0xFF12161F);
  static const Color surfaceElevated = Color(0xFF181D28);
  static const Color border = Color(0x14FFFFFF);
  static const Color borderStrong = Color(0x24FFFFFF);

  static const Color textPrimary = Color(0xFFF4F6F9);
  static const Color textSecondary = Color(0xFF94A0B2);
  static const Color textMuted = Color(0xFF7D899C);

  static const Color accent = Color(0xFFE88642);
  static const Color accentSoft = Color(0x26E88642);

  static const Color buttonPrimaryBg = Color(0xFFF4F6F9);
  static const Color buttonPrimaryFg = Color(0xFF0A0D12);
  static const Color buttonPrimaryPressed = Color(0xFFE2E6EC);
}

/// Application theme configuration.
abstract final class ForgeTheme {
  static final ThemeData dark = _buildDarkTheme();

  static ThemeData _buildDarkTheme() {
    final base = ThemeData.dark(useMaterial3: true);
    final bodyTheme = GoogleFonts.dmSansTextTheme(base.textTheme);

    return base.copyWith(
      scaffoldBackgroundColor: ForgeColors.canvas,
      colorScheme: const ColorScheme.dark(
        surface: ForgeColors.surface,
        primary: ForgeColors.accent,
        onPrimary: ForgeColors.buttonPrimaryFg,
        onSurface: ForgeColors.textPrimary,
        outline: ForgeColors.border,
      ),
      textTheme: bodyTheme.copyWith(
        headlineMedium: GoogleFonts.plusJakartaSans(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          height: 1.2,
          color: ForgeColors.textPrimary,
        ),
        bodyMedium: GoogleFonts.dmSans(
          fontSize: 15,
          fontWeight: FontWeight.w400,
          height: 1.5,
          color: ForgeColors.textSecondary,
        ),
        labelLarge: GoogleFonts.plusJakartaSans(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
          color: ForgeColors.buttonPrimaryFg,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: ForgeColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
    );
  }
}
