import 'package:flutter/material.dart';

class AppTokens {
  AppTokens._();

  static const Color bg0 = Color(0xFFF6F1EC);
  static const Color bg1 = Color(0xFFF8F4F1);
  static const Color bg2 = Color(0xFFFFFFFF);
  static const Color bgCard = Color(0xCCFFFFFF);

  static const Color ink = Color(0xFF1E2230);
  static const Color inkMuted = Color(0xFF6F7280);

  static const Color accentBlue = Color(0xFF8F63BF);
  static const Color accentIndigo = Color(0xFFC4B0E8);
  static const Color accentPink = Color(0xFFE8A8B6);
  static const Color accentMint = Color(0xFFAFC7C7);
  static const Color accentSoftRose = Color(0xFFF3E3E6);
  static const Color accentWarm = Color(0xFFD9B49B);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFB78BD8), Color(0xFF9A73C6)],
  );

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF8F4EE), Color(0xFFF3EEF8)],
  );

  static const LinearGradient cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xDFFFFFFF), Color(0xBFFBF7FC)],
  );

  static const double rSmall = 14;
  static const double rBubble = 22;
  static const double rCard = 24;
  static const double rLarge = 32;

  static Border appBorder([double alpha = 0.11]) =>
      Border.all(color: Colors.white.withValues(alpha: alpha), width: 1.1);

  static const BoxShadow cardShadow = BoxShadow(
    color: Color(0x26000000),
    blurRadius: 30,
    offset: Offset(0, 15),
  );

  static const BoxShadow softShadow = BoxShadow(
    color: Color(0x16000000),
    blurRadius: 14,
    offset: Offset(0, 6),
  );

  static const Duration dFast = Duration(milliseconds: 200);
  static const Duration dBase = Duration(milliseconds: 280);
  static const Duration dSlow = Duration(milliseconds: 850);

  static const Curve curve = Curves.easeOutCubic;
}
