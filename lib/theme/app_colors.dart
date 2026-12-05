import 'package:flutter/material.dart';

/// Colour tokens aligned with the Orioni Gas website (`modern.css` / Blade UI).
class AppColors {
  AppColors._();

  /// Website `--orion-green`
  static const Color primary = Color(0xFF1A8C44);

  /// Hover / gradient end used on the web (`#146c35`)
  static const Color primaryDark = Color(0xFF146C35);

  /// Deep forest for hero planes
  static const Color primaryDeep = Color(0xFF0F4F28);

  /// Soft green wash (`--orion-green-soft` / `#e8f5ee`)
  static const Color primarySoft = Color(0xFFE8F5EE);

  /// Selected route / success wash (`#f0faf4`)
  static const Color primaryWash = Color(0xFFF0FAF4);

  /// Website `--orion-ink`
  static const Color ink = Color(0xFF3D4750);

  /// Near-black for display type
  static const Color inkStrong = Color(0xFF1F2933);

  /// Muted body copy (`#686e7d`)
  static const Color muted = Color(0xFF686E7D);

  /// Secondary grey text (`#888`)
  static const Color subtle = Color(0xFF888888);

  /// Website `--orion-border`
  static const Color border = Color(0xFFEEEEEE);

  /// Page / card soft backgrounds
  static const Color surfaceSoft = Color(0xFFF4F7F5);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceElevated = Color(0xFFFFFFFF);

  /// Occasional web accent (orange CTAs)
  static const Color accent = Color(0xFFEA580C);

  static const Color danger = Color(0xFFFF4D4D);
  static const Color dangerDark = Color(0xFFCC0000);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, primaryDark],
  );

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryDeep, primaryDark, primary],
    stops: [0.0, 0.45, 1.0],
  );

  static const LinearGradient buttonGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [primaryDark, primary, Color(0xFF2ECC71)],
  );

  static const LinearGradient mistGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFE8F5EE), Color(0xFFF4F7F5), Color(0xFFFFFFFF)],
  );

  static List<BoxShadow> get softShadow => [
        BoxShadow(
          color: primaryDark.withOpacity(0.08),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
        BoxShadow(
          color: Colors.black.withOpacity(0.04),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ];

  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ];
}
