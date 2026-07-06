import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_tokens.dart';
import '../voice_providers.dart';

class HoldToTalkButton extends ConsumerStatefulWidget {
  const HoldToTalkButton({super.key});

  @override
  ConsumerState<HoldToTalkButton> createState() => _HoldToTalkButtonState();
}

class _HoldToTalkButtonState extends ConsumerState<HoldToTalkButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breathController;
  late final Animation<double> _breath;

  DateTime? _pressStartAt;
  Timer? _autoStopTimer;

  @override
  void initState() {
    super.initState();
    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _breath = CurvedAnimation(
      parent: _breathController,
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _autoStopTimer?.cancel();
    _breathController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(voiceServiceProvider);
    final isListening = service.isListening;

    if (isListening) {
      _breathController.repeat(reverse: true);
    } else {
      _breathController.stop();
      _breathController.value = 0;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedOpacity(
          duration: const Duration(milliseconds: 250),
          opacity: isListening ? 1 : 0,
          child: Text(
            '正在录音，松开后会自动发送',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppTokens.inkMuted),
          ),
        ),
        const SizedBox(height: 8),
        Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) {
            _pressStartAt = DateTime.now();
            debugPrint(
              'HoldToTalk DOWN listening=${service.isListening} at=${_pressStartAt!.toIso8601String()}',
            );
            _autoStopTimer?.cancel();
            _autoStopTimer = Timer(const Duration(seconds: 25), () {
              if (service.isListening) {
                debugPrint('HoldToTalk AUTO_STOP');
                service.stopListening();
              }
            });
            service.startListening();
          },
          onPointerUp: (_) {
            debugPrint(
              'HoldToTalk UP deltaMs=${_pressStartAt == null ? -1 : DateTime.now().difference(_pressStartAt!).inMilliseconds}',
            );
            _autoStopTimer?.cancel();
            _autoStopTimer = null;
            service.stopListening();
          },
          onPointerCancel: (_) {
            debugPrint(
              'HoldToTalk CANCEL deltaMs=${_pressStartAt == null ? -1 : DateTime.now().difference(_pressStartAt!).inMilliseconds}',
            );
            final start = _pressStartAt;
            if (start != null &&
                DateTime.now().difference(start) <
                    const Duration(milliseconds: 260)) {
              return;
            }
            _autoStopTimer?.cancel();
            _autoStopTimer = null;
            service.stopListening();
          },
          child: AnimatedBuilder(
            animation: _breath,
            builder: (context, _) {
              final glow = 12 + 18 * _breath.value;
              final spread = 0.5 + 1.2 * _breath.value;
              final scale = isListening ? 1 + 0.06 * _breath.value : 1.0;
              return Transform.scale(
                scale: scale,
                child: _MicButtonShell(
                  isListening: isListening,
                  glow: glow,
                  spread: spread,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MicButtonShell extends StatelessWidget {
  const _MicButtonShell({
    required this.isListening,
    required this.glow,
    required this.spread,
  });

  final bool isListening;
  final double glow;
  final double spread;

  @override
  Widget build(BuildContext context) {
    final size = isListening ? 96.0 : 84.0;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (isListening)
            Container(
              width: size + 24,
              height: size + 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppTokens.accentBlue.withAlpha(61),
                    blurRadius: glow,
                    spreadRadius: spread,
                  ),
                  BoxShadow(
                    color: AppTokens.accentPink.withAlpha(46),
                    blurRadius: glow * 0.9,
                    spreadRadius: spread * 0.8,
                  ),
                ],
              ),
            ),
          if (isListening) const _OrbitingSparks(),
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppTokens.primaryGradient,
              boxShadow: [
                BoxShadow(
                  color: AppTokens.accentBlue.withAlpha(122),
                  blurRadius: 24,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedScale(
                  duration: const Duration(milliseconds: 280),
                  scale: isListening ? 1 : 0,
                  child: Container(
                    width: size - 18,
                    height: size - 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withAlpha(36),
                    ),
                  ),
                ),
                Icon(
                  isListening ? Icons.mic : Icons.mic_none,
                  color: AppTokens.bg2,
                  size: 40,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OrbitingSparks extends StatefulWidget {
  const _OrbitingSparks();

  @override
  State<_OrbitingSparks> createState() => _OrbitingSparksState();
}

class _OrbitingSparksState extends State<_OrbitingSparks>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value * 2 * pi;
        return Stack(
          alignment: Alignment.center,
          children: [
            _spark(angle: t, radius: 54, size: 6, opacity: 0.85),
            _spark(angle: t + 1.9, radius: 48, size: 4.8, opacity: 0.75),
            _spark(angle: t + 3.6, radius: 58, size: 4.2, opacity: 0.7),
          ],
        );
      },
    );
  }

  Widget _spark({
    required double angle,
    required double radius,
    required double size,
    required double opacity,
  }) {
    final dx = cos(angle) * radius;
    final dy = sin(angle) * radius;
    return Transform.translate(
      offset: Offset(dx, dy),
      child: Icon(
        Icons.star_rounded,
        size: size,
        color: AppTokens.accentBlue.withAlpha((opacity * 255).round()),
      ),
    );
  }
}
