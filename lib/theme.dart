import 'package:flutter/material.dart';

/// Central palette and text styles for the volcanic "Heat Slide" look.
class HS {
  HS._();

  // Core volcanic palette.
  static const Color obsidian = Color(0xFF0B0A0E);
  static const Color obsidianSoft = Color(0xFF17131A);
  static const Color panel = Color(0xFF1C1519);
  static const Color lava = Color(0xFFFF6A00);
  static const Color lavaBright = Color(0xFFFF8A1E);
  static const Color ember = Color(0xFFFFB347);
  static const Color magma = Color(0xFFFF3B10);
  static const Color gold = Color(0xFFF6C453);
  static const Color danger = Color(0xFFFF4D4D);
  static const Color textDim = Color(0xFFCFC3BE);

  static const LinearGradient lavaGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFC24B), Color(0xFFFF7A18), Color(0xFFFF3B10)],
  );

  static const LinearGradient nightGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF120A10), Color(0xFF060406)],
  );

  static List<BoxShadow> glow(Color color, {double blur = 24, double spread = 0}) => [
        BoxShadow(
          color: color.withValues(alpha: 0.55),
          blurRadius: blur,
          spreadRadius: spread,
        ),
      ];

  static TextStyle heading(double size, {Color color = Colors.white, FontWeight weight = FontWeight.w800}) =>
      TextStyle(
        fontSize: size,
        color: color,
        fontWeight: weight,
        letterSpacing: 1.1,
        shadows: const [
          Shadow(color: Colors.black87, blurRadius: 8, offset: Offset(0, 2)),
        ],
      );

  static TextStyle body(double size, {Color color = textDim, FontWeight weight = FontWeight.w500}) =>
      TextStyle(
        fontSize: size,
        color: color,
        fontWeight: weight,
        letterSpacing: 0.3,
      );
}
