import 'package:flutter/material.dart';

class AppColors {
  // Brand Mint / Teal FinTech Palette
  static const Color primary = Color(0xFF0D9488);       // Deep Teal
  static const Color primaryLight = Color(0xFF14B8A6);  // Bright Teal
  static const Color primaryDark = Color(0xFF065F46);   // Deep Emerald
  static const Color secondary = Color(0xFF2DD4BF);     // Cyan-Mint Accent
  static const Color mintTint = Color(0xFFE6F7F5);      // Active Icon Pill
  static const Color mintSoft = Color(0xFFD1FAE5);      // Timeline Box Tint

  // Semantic Financial Colors (Ring & Status)
  static const Color expenseRed = Color(0xFFEF4444);    // Red: Expenses
  static const Color debtRed = Color(0xFFE11D48);       // High-APR Coral
  static const Color debtBlue = Color(0xFF3B82F6);      // Blue: Debt Pay
  static const Color savingGreen = Color(0xFF10B981);   // Green: Saving
  static const Color surplusGreen = Color(0xFF10B981);
  static const Color warningOrange = Color(0xFFD97706);

  // Light Mode Surfaces (Default Day Mode — Crisp High-Contrast Typography)
  static const Color lightBackground = Color(0xFFF2F7F6);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFCBD5E1);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF334155);
  static const Color lightTextMuted = Color(0xFF475569);

  // Dark Mode Surfaces
  static const Color darkBackground = Color(0xFF0F172A);
  static const Color darkSurface = Color(0xFF1E293B);
  static const Color darkBorder = Color(0xFF334155);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFF94A3B8);
  static const Color darkTextMuted = Color(0xFF64748B);

  // Gradients (Unified Dark Slate-Teal Identity Card Tone)
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0F172A), Color(0xFF115E59), Color(0xFF0D9488)],
  );

  static const LinearGradient idCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0F172A), Color(0xFF115E59), Color(0xFF0D9488)],
  );

  // Theme-aware helpers
  static Color bg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkBackground
          : lightBackground;

  static Color card(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkSurface
          : lightSurface;

  static Color border(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkBorder
          : lightBorder;

  static Color textPrimary(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkTextPrimary
          : lightTextPrimary;

  static Color textSecondary(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkTextSecondary
          : lightTextSecondary;
}
