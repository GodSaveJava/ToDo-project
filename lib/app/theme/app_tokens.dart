import 'package:flutter/material.dart';

/// 设计 Tokens（单一真相来源）
/// - 颜色、圆角、阴影、动效时长
class AppTokens {
  AppTokens._();

  // ===== Colors =====
  static const Color bg0 = Color(0xFF050815);
  static const Color bg1 = Color(0xFF101428);
  static const Color bg2 = Color(0xFF1B1230);

  static const Color accentBlue = Color(0xFF87F5FF);
  static const Color accentPink = Color(0xFFFF8AD9);
  static const Color accentIndigo = Color(0xFF7B8CFF);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accentIndigo, accentPink],
  );

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [bg1, bg2],
  );

  // ===== Radius =====
  static const double rSmall = 12;
  static const double rBubble = 22;
  static const double rCard = 20;

  // ===== Motion =====
  static const Duration dFast = Duration(milliseconds: 200);
  static const Duration dBase = Duration(milliseconds: 280);
  static const Duration dSlow = Duration(milliseconds: 850);

  static const Curve curve = Curves.easeOutCubic;
}

