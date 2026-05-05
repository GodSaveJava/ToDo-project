import 'package:flutter/material.dart';

/// 设计 Tokens（单一真相来源）
/// - 颜色、圆角、阴影、动效时长
class AppTokens {
  AppTokens._();

  // ===== Colors =====
  static const Color bg0 = Color(0xFF0B1220);
  static const Color bg1 = Color(0xFF121B2E);
  static const Color bg2 = Color(0xFF1A2840);
  static const Color bgCard = Color(0xFF162238);

  static const Color accentBlue = Color(0xFF3BC9DB);
  static const Color accentPink = Color(0xFFFF7A59);
  static const Color accentIndigo = Color(0xFF4C9AFF);
  static const Color accentMint = Color(0xFF55E6C1);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accentBlue, accentMint],
  );

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [bg1, bg0],
  );

  // ===== Radius =====
  static const double rSmall = 14;
  static const double rBubble = 20;
  static const double rCard = 18;
  static const double rLarge = 26;

  // ===== Border / Shadow =====
  static Border appBorder([double alpha = 0.18]) =>
      Border.all(color: Colors.white.withValues(alpha: alpha), width: 1);

  static const BoxShadow cardShadow = BoxShadow(
    color: Color(0x4D000000),
    blurRadius: 24,
    offset: Offset(0, 10),
  );

  // ===== Motion =====
  static const Duration dFast = Duration(milliseconds: 200);
  static const Duration dBase = Duration(milliseconds: 280);
  static const Duration dSlow = Duration(milliseconds: 850);

  static const Curve curve = Curves.easeOutCubic;
}

