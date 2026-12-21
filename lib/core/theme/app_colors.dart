import 'package:flutter/material.dart';

/// DRIVONIX Brand Color System for Car Driver Customer app.
class AppColors {
  AppColors._();

  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF111111);
  static const Color border = Color(0xFFDEE2E6);
  static const Color borderLight = Color(0xFFDEE2E6);

  // DRIVONIX Primary & Secondary Brand Colors
  static const Color primary = Color(0xFFF58220); // Primary Orange
  static const Color primaryLight = Color(0xFFFFF3E8); // Light Orange
  static const Color primaryDark = Color(0xFFDC6B10); // Dark Orange
  static const Color lightOrange = Color(0xFFFFF3E8);
  static const Color darkOrange = Color(0xFFDC6B10);
  static const Color primaryGlow = Color(0x55F58220);
  static const Color gold = Color(0xFFD4A64A); // Premium Gold
  static const Color premiumGold = Color(0xFFD4A64A);

  static const Color secondary = Color(0xFF159447); // Secondary Green
  static const Color lightGreen = Color(0xFFE9F8EF);
  static const Color darkGreen = Color(0xFF117B3A);
  static const Color secondaryDark = Color(0xFF117B3A);
  static const Color cyanGlow = Color(0x44159447);
  static const Color surgeOrange = Color(0xFFDC6B10);

  // Dark Neutral Tokens (mapped cleanly to DRIVONIX brand)
  static const Color backgroundDark = Color(0xFF111111);
  static const Color surfaceDark = Color(0xFF1A1D20);
  static const Color surfaceElevatedDark = Color(0xFF22262A);
  static const Color cardDark = Color(0xFF1E2226);
  static const Color cardBorderDark = Color(0xFF343A40);
  static const Color glassFillDark = Color(0xCC1A1D20);
  static const Color glassBorderDark = Color(0x33FFFFFF);
  static const Color inputFillDark = Color(0xFF1A1D20);
  static const Color inputBorderDark = Color(0xFF343A40);
  static const Color dividerDark = Color(0xFF343A40);

  // DRIVONIX Light Surfaces & Backgrounds
  static const Color background = Color(0xFFF8F9FA);
  static const Color card = Color(0xFFFFFFFF);
  static const Color backgroundLight = Color(0xFFF8F9FA);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceElevatedLight = Color(0xFFF8F9FA);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color cardBorderLight = Color(0xFFDEE2E6);
  static const Color glassFillLight = Color(0xEEFFFFFF);
  static const Color glassBorderLight = Color(0x40111111);
  static const Color inputFillLight = Color(0xFFFFFFFF);
  static const Color inputBorderLight = Color(0xFFDEE2E6);
  static const Color dividerLight = Color(0xFFDEE2E6);

  // Typography Tokens
  static const Color textPrimary = Color(0xFF111111);
  static const Color textSecondary = Color(0xFF343A40);
  static const Color hint = Color(0xFF6C757D);

  static const Color textPrimaryDark = Color(0xFFFFFFFF);
  static const Color textSecondaryDark = Color(0xFFDEE2E6);
  static const Color textTertiaryDark = Color(0xFF6C757D);
  static const Color textDisabledDark = Color(0xFF343A40);

  static const Color textPrimaryLight = Color(0xFF111111);
  static const Color textSecondaryLight = Color(0xFF343A40);
  static const Color textTertiaryLight = Color(0xFF6C757D);
  static const Color textDisabledLight = Color(0xFFDEE2E6);

  // State & Status
  static const Color success = Color(0xFF159447);
  static const Color warning = Color(0xFFF5A623);
  static const Color error = Color(0xFFD93636);
  static const Color info = Color(0xFF2878D0);

  // Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFFF58220), Color(0xFFDC6B10)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient luxuryMetallicGradient = LinearGradient(
    colors: [Color(0xFF343A40), Color(0xFF111111)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient cardGlassGradientDark = LinearGradient(
    colors: [Color(0xEE1E2226), Color(0xDD111111)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient badgeGradient = LinearGradient(
    colors: [Color(0xFFF58220), Color(0xFFDC6B10)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient surgeBadgeGradient = LinearGradient(
    colors: [Color(0xFFF58220), Color(0xFFD4A64A)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
}
