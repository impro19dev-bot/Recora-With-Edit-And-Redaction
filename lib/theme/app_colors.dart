import 'package:flutter/material.dart';

/// Premium dark studio palette — Recora With Edit And Redaction.
abstract final class AppColors {
  // Core brand (purple from app icon)
  static const Color primaryOrange = Color(0xFF6F1FBE);
  static const Color deepOrange = Color(0xFF350283);
  static const Color splashOrange = Color(0xFF350283);
  static const Color primaryOrangeLight = Color(0xFF8B4FD9);
  static const Color softOrange = Color(0xFFC4A8F0);

  // Dark surfaces (primary product look)
  static const Color vaultBgDark = Color(0xFF101114);
  static const Color vaultSurfaceDark = Color(0xFF1C1E23);
  static const Color vaultElevatedDark = Color(0xFF262A33);

  // Light surfaces (optional appearance)
  static const Color vaultBg = Color(0xFFF4F5F7);
  static const Color vaultSurface = Color(0xFFFFFFFF);
  static const Color vaultElevated = Color(0xFFEEEFF2);

  static const Color textPrimary = Color(0xFF12141A);
  static const Color textPrimaryDark = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF6B7080);
  static const Color textSecondaryDark = Color(0xFFA5A8B2);
  static const Color textMuted = Color(0xFF8B90A0);

  static const Color peachLight = Color(0xFFEDE6FA);
  static const Color orangeTint = Color(0xFF1A0F2E);

  // Privacy (distinct but on-brand)
  static const Color privacyNavy = Color(0xFF12141A);
  static const Color privacySurface = Color(0xFF1C1E23);
  static const Color privacyTeal = primaryOrange;
  static const Color privacyTealDark = deepOrange;

  static const Color linkBlue = Color(0xFF5AC8FA);
  static const Color greenAccent = Color(0xFF34C759);
  static const Color recordRed = Color(0xFFFF3B30);
  static const Color recordRedGlow = Color(0xFF8B4FD9);

  static const Color indicatorInactive = Color(0xFF3A3E48);
}
