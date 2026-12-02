import 'package:flutter/material.dart';

/// Layout tokens for the premium studio UI.
abstract final class AppDesign {
  static const double radiusXs = 6;
  static const double radiusSm = 10;
  static const double radiusMd = 14;
  static const double radiusLg = 18;
  static const double radiusXl = 22;

  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double spaceXl = 32;

  static const EdgeInsets screenPadding =
      EdgeInsets.symmetric(horizontal: 20);

  static const double bottomNavHeight = 68;
  static const double fabSize = 48;

  static TextStyle sectionLabel(Color color) => TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.1,
        color: color,
      );

  static TextStyle displayTitle(Color color) => TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        height: 1.12,
        color: color,
      );

  static TextStyle subtitle(Color color) => TextStyle(
        fontSize: 14,
        height: 1.45,
        fontWeight: FontWeight.w500,
        color: color,
      );

  static BoxDecoration premiumCard({
    required Color background,
    required Color border,
    Color? shadow,
  }) {
    return BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(radiusMd),
      border: Border.all(color: border),
      boxShadow: [
        BoxShadow(
          color: shadow ?? const Color(0x33000000),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    );
  }

  static BoxDecoration accentBarCard({
    required Color background,
    required Color accent,
    Color? border,
  }) {
    return BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(radiusMd),
      border: Border.all(color: border ?? accent.withValues(alpha: 0.22)),
      boxShadow: [
        BoxShadow(
          color: accent.withValues(alpha: 0.08),
          blurRadius: 14,
          offset: const Offset(0, 6),
        ),
      ],
    );
  }

  static BoxDecoration heroCardDecoration({
    required List<Color> gradient,
    double radius = radiusLg,
  }) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gradient,
      ),
      boxShadow: [
        BoxShadow(
          color: gradient.last.withValues(alpha: 0.28),
          blurRadius: 20,
          offset: const Offset(0, 10),
        ),
      ],
    );
  }
}
