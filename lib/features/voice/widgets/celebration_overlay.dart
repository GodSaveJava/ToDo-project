import 'dart:math';

import 'package:flutter/material.dart';

/// 一次性小庆祝层（星星/彩带感）
/// - 轻量：只在触发时显示，持续 700–900ms
/// - 不遮挡底部麦克风按钮（只做点缀）
class CelebrationOverlay extends StatefulWidget {
  const CelebrationOverlay({
    super.key,
    required this.nonce,
    this.duration = const Duration(milliseconds: 850),
    this.intensity = 1.0,
  });

  /// 触发用的递增值：每变一次就播一次庆祝
  final int nonce;
  final Duration duration;
  final double intensity;

  @override
  State<CelebrationOverlay> createState() => _CelebrationOverlayState();
}

class _CelebrationOverlayState extends State<CelebrationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _t;
  late final List<_Spark> _sparks;
  int _lastNonce = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _t = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _sparks = _makeSparks(widget.intensity);
    _lastNonce = widget.nonce;
  }

  @override
  void didUpdateWidget(covariant CelebrationOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.nonce != _lastNonce) {
      _lastNonce = widget.nonce;
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller.isDismissed && widget.nonce == 0) {
      return const SizedBox.shrink();
    }

    return IgnorePointer(
      ignoring: true,
      child: AnimatedBuilder(
        animation: _t,
        builder: (context, _) {
          if (_controller.isDismissed) return const SizedBox.shrink();
          return CustomPaint(
            painter: _CelebrationPainter(t: _t.value, sparks: _sparks),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
  }

  List<_Spark> _makeSparks(double intensity) {
    final rnd = Random(20260311);
    final count = (18 * intensity).clamp(10, 28).round();
    return List.generate(count, (_) {
      final angle = rnd.nextDouble() * pi * 2;
      final radius = 60 + rnd.nextDouble() * 120;
      final size = 3.5 + rnd.nextDouble() * 4.5;
      final hue = rnd.nextDouble();
      final color = HSVColor.fromAHSV(1, 210 + 90 * hue, 0.55, 1.0).toColor();
      return _Spark(
        angle: angle,
        radius: radius,
        size: size,
        color: color,
        wobble: rnd.nextDouble() * 0.8 + 0.2,
      );
    });
  }
}

class _Spark {
  const _Spark({
    required this.angle,
    required this.radius,
    required this.size,
    required this.color,
    required this.wobble,
  });

  final double angle;
  final double radius;
  final double size;
  final Color color;
  final double wobble;
}

class _CelebrationPainter extends CustomPainter {
  _CelebrationPainter({required this.t, required this.sparks});

  final double t;
  final List<_Spark> sparks;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.78);
    final eased = t;
    final alpha = (1.0 - eased).clamp(0.0, 1.0);

    for (final s in sparks) {
      final r = s.radius * (0.25 + 0.85 * eased);
      final wobble = sin((eased * 10 + s.angle) * s.wobble) * 10;
      final pos = center + Offset(cos(s.angle), sin(s.angle)) * (r + wobble);

      final paint = Paint()
        ..color = s.color.withAlpha(
          ((0.95 * alpha) * 255).round().clamp(0, 255),
        )
        ..style = PaintingStyle.fill;

      _drawStar(canvas, pos, s.size, paint, rotation: s.angle + eased * 2.2);
    }
  }

  void _drawStar(
    Canvas canvas,
    Offset c,
    double r,
    Paint paint, {
    required double rotation,
  }) {
    final path = Path();
    const points = 5;
    final inner = r * 0.45;
    for (var i = 0; i < points * 2; i++) {
      final isOuter = i.isEven;
      final rr = isOuter ? r : inner;
      final a = rotation + (pi / points) * i;
      final p = c + Offset(cos(a), sin(a)) * rr;
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CelebrationPainter oldDelegate) {
    return oldDelegate.t != t || oldDelegate.sparks != sparks;
  }
}

