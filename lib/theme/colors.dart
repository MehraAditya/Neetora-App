import 'package:flutter/material.dart';

/// BYD Education palette. Mirrors byd-prep/src/app/globals.css so the app and
/// the website read as one product.
abstract final class BrandColors {
  // Maroon scale (700 is the primary button colour)
  static const brand50 = Color(0xFFFAF4F3);
  static const brand100 = Color(0xFFF3E5E5);
  static const brand200 = Color(0xFFE7CBCD);
  static const brand300 = Color(0xFFD4A3A9);
  static const brand400 = Color(0xFFB66A77);
  static const brand500 = Color(0xFF954051);
  static const brand600 = Color(0xFF782236);
  static const brand700 = Color(0xFF5A0F22);
  static const brand800 = Color(0xFF47091A);
  static const brand900 = Color(0xFF340711);
  static const accent = Color(0xFF8C1D38);

  static const wine = Color(0xFF521B27);
  static const forest = Color(0xFF263027);
  static const cream50 = Color(0xFFFBF8F3);
  static const cream200 = Color(0xFFF5EFEA);
  static const canvas = Color(0xFFF6F1EB);
  static const gold = Color(0xFFA39A22);
  static const sage = Color(0xFF8BB295);

  static const ink = Color(0xFF1F1A18);
  static const muted = Color(0xFF6A625C);
  static const line = Color(0xFFE7E0D7);

  // Feedback
  static const correct = Color(0xFF15803D);
  static const correctBg = Color(0xFFEAF6EE);
  static const wrong = Color(0xFFB91C1C);
  static const wrongBg = Color(0xFFFCEDED);
  static const warnBg = Color(0xFFFFF7E6);
  static const warnLine = Color(0xFFF2D49B);
  static const warnText = Color(0xFF7A4B06);

  // NTA-style question palette
  static const qNotVisited = Color(0xFFE5E7EB);
  static const qNotAnswered = Color(0xFFEF4444);
  static const qAnswered = Color(0xFF16A34A);
  static const qMarked = Color(0xFF7C3AED);
}
