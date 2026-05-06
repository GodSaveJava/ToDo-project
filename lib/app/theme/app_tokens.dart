import 'package:flutter/material.dart';

class AppTokens {
  AppTokens._();

  static const Color bg0 = Color(0xFFF6F1EC);
  static const Color bg1 = Color(0xFFECE7F3);
  static const Color bg2 = Color(0xFFFFFFFF);
  static const Color bgCard = Color(0xCCFFFFFF);

  static const Color ink = Color(0xFF2F2F36);
  static const Color inkMuted = Color(0xFF6B6B76);

  static const Color accentBlue = Color(0xFF8C618C);
  static const Color accentIndigo = Color(0xFF556574);
  static const Color accentPink = Color(0xFFFF8E6E);
  static const Color accentMint = Color(0xFFC8C0D3);
  static const Color accentSoftRose = Color(0xFFF3E3E6);
  static const Color accentWarm = Color(0xFFD9B49B);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF9E7AA0), Color(0xFF8C618C)],
  );

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF6F1EC), Color(0xFFECE7F3)],
  );

  static const LinearGradient cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xB3FFFFFF), Color(0x99FFFDFC)],
  );

  static const double rSmall = 14;
  static const double rBubble = 22;
  static const double rCard = 24;
  static const double rLarge = 32;

  static Border appBorder([double alpha = 0.30]) =>
      Border.all(color: Colors.white.withValues(alpha: alpha), width: 1.1);

  static const BoxShadow cardShadow = BoxShadow(
    color: Color(0x16000000),
    blurRadius: 22,
    offset: Offset(0, 10),
  );

  static const BoxShadow softShadow = BoxShadow(
    color: Color(0x12000000),
    blurRadius: 10,
    offset: Offset(0, 4),
  );

  static const Duration dFast = Duration(milliseconds: 200);
  static const Duration dBase = Duration(milliseconds: 280);
  static const Duration dSlow = Duration(milliseconds: 850);

  static const Curve curve = Curves.easeOutCubic;
}
