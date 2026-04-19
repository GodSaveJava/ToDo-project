import 'dart:math';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../voice_providers.dart';

/// 长按说话按钮（语音第一的核心入口）
/// - 长按开始听写、松手停止
/// - 监听中：呼吸光晕 + 星星微动画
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
    _breath =
        CurvedAnimation(parent: _breathController, curve: Curves.easeInOut);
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
        // 监听提示：出现/消失都要轻柔（不抢注意力）
        AnimatedOpacity(
          duration: const Duration(milliseconds: 250),
          opacity: isListening ? 1 : 0.0,
          child: Text(
            '我在听，你就随便说说～',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.white70,
                ),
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
            // 华为/部分系统会在“长按拖拽增强”等场景触发 cancel；
            // 对刚按下就 cancel 的情况做去抖，避免录音立刻结束。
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
            // 尽量 salvage：用 stop 而不是 cancel，避免丢掉已录音片段
            service.stopListening();
          },
          child: AnimatedBuilder(
            animation: _breath,
            builder: (context, _) {
              final glow = 12 + 18 * _breath.value;
              final spread = 0.5 + 1.2 * _breath.value;
              final scale = isListening ? 1.0 + 0.06 * _breath.value : 1.0;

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
    // 监听中轻微放大：手感更“按住正在进行”
    final size = isListening ? 96.0 : 84.0;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 呼吸光晕（外圈）
          if (isListening)
            Container(
              width: size + 24,
              height: size + 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF87F5FF).withAlpha(61),
                    blurRadius: glow,
                    spreadRadius: spread,
                  ),
                  BoxShadow(
                    color: const Color(0xFFFF8AD9).withAlpha(46),
                    blurRadius: glow * 0.9,
                    spreadRadius: spread * 0.8,
                  ),
                ],
              ),
            ),

          // 星星微动画（轻量：少量点缀）
          if (isListening) const _OrbitingSparks(),

          // 主按钮
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFF7B8CFF), Color(0xFFFF8AD9)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                // 外发光：轻多巴胺，不要过爆
                BoxShadow(
                  color: Colors.blueAccent.withAlpha(153),
                  blurRadius: 24,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // 内圈：监听时出现一点“抱抱感”
                AnimatedScale(
                  duration: const Duration(milliseconds: 280),
                  scale: isListening ? 1.0 : 0.0,
                  child: Container(
                    width: size - 18,
                    height: size - 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withAlpha(46),
                    ),
                  ),
                ),
                Icon(
                  isListening ? Icons.mic : Icons.mic_none,
                  color: Colors.white,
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
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value * 2 * pi;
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
        color: const Color(0xFF87F5FF)
            .withAlpha((opacity * 255).round().clamp(0, 255)),
      ),
    );
  }
}
