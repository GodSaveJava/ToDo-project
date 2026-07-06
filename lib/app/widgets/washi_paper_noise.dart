import 'dart:math' as math;
import 'package:flutter/material.dart';

class WashiPaperNoise extends StatelessWidget {
  const WashiPaperNoise({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: const _WashiNoisePainter(),
      child: child,
    );
  }
}

class _WashiNoisePainter extends CustomPainter {
  const _WashiNoisePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(
      42,
    ); // Seeded random for consistent paper pattern

    // Draw micro washi fiber strokes
    final fiberPaint = Paint()
      ..color = const Color(0xFF121212).withValues(alpha: 0.012)
      ..strokeWidth = 0.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final fiberCount = (size.width * size.height / 1500).round();
    for (var i = 0; i < fiberCount; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      final len = 3.0 + random.nextDouble() * 6.0;
      final angle = random.nextDouble() * math.pi * 2;

      canvas.drawLine(
        Offset(x, y),
        Offset(x + math.cos(angle) * len, y + math.sin(angle) * len),
        fiberPaint,
      );
    }

    // Draw micro noise dust particles
    final dotPaint = Paint()
      ..color = const Color(0xFF121212).withValues(alpha: 0.016)
      ..style = PaintingStyle.fill;

    final dotCount = (size.width * size.height / 800).round();
    for (var i = 0; i < dotCount; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      canvas.drawCircle(Offset(x, y), 0.5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _WashiNoisePainter oldDelegate) => false;
}
