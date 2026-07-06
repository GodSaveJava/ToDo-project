import 'package:flutter/material.dart';

class AppTokens {
  AppTokens._();

  static const Color bg0 = Color(
    0xFFF0F0F0,
  ); // Authentic warm off-white paper grey
  static const Color bg1 = Color(0xFFE8E8E8); // Textured page depth
  static const Color bg2 = Color(0xFFFAFAFA); // Crisp matte bone white
  static const Color bgCard = Color(0xFFFAFAFA);

  static const Color ink = Color(0xFF121212); // Pure high-contrast ink-black
  static const Color inkMuted = Color(0xFF6C757D); // Muted slate/wood grey

  static const Color accentBlue = Color(0xFF495057); // Subtle dark charcoal
  static const Color accentIndigo = Color(0xFF343A40); // Muted moss grey
  static const Color accentPink = Color(0xFF8E959D); // Low-saturation wood grey
  static const Color accentMint = Color(0xFF6B7280); // Soft slate stone
  static const Color accentSoftRose = Color(0xFFE5E7EB);
  static const Color accentWarm = Color(0xFF9CA3AF);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF121212),
      Color(0xFF343A40),
    ], // Flat high-contrast ink gradient
  );

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF0F0F0), Color(0xFFEAE8E4)],
  );

  static LinearGradient temporalBackgroundGradient() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 8) {
      // Dawn (清晨): soft mist rose & warm ash grey
      return const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFECEAE6), Color(0xFFE3DFE2)],
      );
    } else if (hour >= 8 && hour < 17) {
      // Daytime (日间): clean warm paper off-white
      return const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF0F0F0), Color(0xFFEAE8E4)],
      );
    } else if (hour >= 17 && hour < 19) {
      // Sunset (黄昏): soothing amber dusk grey & faded plum
      return const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFEFE8E2), Color(0xFFE2DAD6)],
      );
    } else {
      // Night (深夜): quiet ink-washed grey & paper depth
      return const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFE4E4E4), Color(0xFFD6D5D2)],
      );
    }
  }

  static const LinearGradient cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFAFAFA), Color(0xFFFBFBFB)],
  );

  static const LinearGradient glassGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFAFAFA), Color(0xFFFAFAFA)],
  );

  static Border glassBorder([double alpha = 0.15]) => Border.all(
        color: const Color(0xFF121212).withValues(alpha: alpha),
        width: 1.0,
      );

  static const BoxShadow glassShadow = BoxShadow(
    color: Colors.transparent,
    blurRadius: 0,
    offset: Offset.zero,
    spreadRadius: 0,
  );

  static const BoxShadow glassInnerGlow = BoxShadow(
    color: Colors.transparent,
    blurRadius: 0,
    offset: Offset.zero,
    spreadRadius: 0,
  );

  static const double rSmall = 6; // Structured editorial sharp corners
  static const double rBubble = 12;
  static const double rCard = 12;
  static const double rLarge = 14;

  static Border appBorder([double alpha = 0.15]) => Border.all(
        color: const Color(0xFF121212).withValues(alpha: alpha),
        width: 0.8,
      );

  static const BoxShadow cardShadow = BoxShadow(
    color: Colors.transparent,
    blurRadius: 0,
    offset: Offset.zero,
  );

  static const BoxShadow softShadow = BoxShadow(
    color: Colors.transparent,
    blurRadius: 0,
    offset: Offset.zero,
  );

  static const BoxShadow hoverShadow = BoxShadow(
    color: Colors.transparent,
    blurRadius: 0,
    offset: Offset.zero,
  );

  static const Duration dFast = Duration(milliseconds: 180);
  static const Duration dBase = Duration(milliseconds: 300);
  static const Duration dSlow = Duration(milliseconds: 600);

  static const Curve curve = Cubic(
    0.16,
    1.0,
    0.3,
    1.0,
  ); // Wabi-Sabi easeOutQuart transition
}
