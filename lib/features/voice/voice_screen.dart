import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_tab_scope.dart';
import '../../app/theme/app_tokens.dart';
import '../chat/chat_providers.dart';
import 'voice_providers.dart';
import 'voice_service_base.dart';
import 'widgets/celebration_overlay.dart';

class VoiceScreen extends ConsumerStatefulWidget {
  const VoiceScreen({super.key});

  @override
  ConsumerState<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends ConsumerState<VoiceScreen> {
  late final TextEditingController _editController;
  String _lastSyncedText = '';
  bool _isSendingToChat = false;

  @override
  void initState() {
    super.initState();
    _editController = TextEditingController();
  }

  @override
  void dispose() {
    _editController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(voiceServiceProvider);
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    final latest = service.lastFinalText.trim();
    if (latest.isNotEmpty && latest != _lastSyncedText) {
      _lastSyncedText = latest;
      _editController.text = latest;
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                const _VoiceTopBar(),
                const SizedBox(height: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                      decoration: BoxDecoration(
                        color: AppTokens.bg2,
                        border: Border.all(color: AppTokens.ink, width: 1.0),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          return AnimatedPadding(
                            duration: AppTokens.dFast,
                            curve: AppTokens.curve,
                            padding: EdgeInsets.only(
                              bottom: MediaQuery.viewInsetsOf(context).bottom,
                            ),
                            child: SingleChildScrollView(
                              physics: const BouncingScrollPhysics(),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight,
                                ),
                                child: Column(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      children: [
                                        const SizedBox(height: 14),
                                        _MicHalo(
                                          isListening: service.isListening,
                                          compact: keyboardVisible,
                                        ),
                                        const SizedBox(height: 20),
                                        Text(
                                          '语音输入',
                                          style: TextStyle(
                                            fontFamily: 'Noto Serif SC',
                                            fontSize: keyboardVisible ? 22 : 26,
                                            fontWeight: FontWeight.w700,
                                            color: AppTokens.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          service.isListening
                                              ? '正在倾听中 · 再次点击结束'
                                              : '点击方块开始说话',
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                            color: AppTokens.inkMuted,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                        if (service.errorMessage
                                            .trim()
                                            .isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            service.errorMessage,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              color: Colors.redAccent,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 20),
                                    _VoiceEditorBar(
                                      service: service,
                                      controller: _editController,
                                      onSendToChat: _sendToChat,
                                      onSendAndReview: _sendToChatAndExplain,
                                      isSendingToChat: _isSendingToChat,
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
            CelebrationOverlay(nonce: service.celebrationNonce),
          ],
        ),
      ),
    );
  }

  Future<void> _sendToChat() async {
    await _submitTranscript(
      successMessage: '已发送到聊天，你可以去聊天页继续整理。',
    );
  }

  Future<void> _sendToChatAndExplain() async {
    await _submitTranscript(
      successMessage: '已发送给 AI 开始整理，去聊天页就能看到回复和下一步建议。',
    );
  }

  Future<void> _submitTranscript({
    required String successMessage,
  }) async {
    final text = _editController.text.trim();
    if (text.isEmpty || _isSendingToChat) return;

    setState(() => _isSendingToChat = true);
    try {
      await ref.read(chatActionsProvider).addUserMessageAndReply(text);
      if (!mounted) return;
      _lastSyncedText = ref.read(voiceServiceProvider).lastFinalText.trim();
      _editController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(successMessage),
          action: SnackBarAction(
            label: '去聊天',
            onPressed: () =>
                AppTabScope.maybeOf(context)?.selectTab(AppTabs.chat),
          ),
        ),
      );
    } catch (error) {
      if (kDebugMode) {
        debugPrint('VoiceScreen send transcript failed: $error');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('发送失败了，稍后再试一次吧。')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSendingToChat = false);
      }
    }
  }
}

class _VoiceTopBar extends StatelessWidget {
  const _VoiceTopBar();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          _WabiSquareIcon(icon: Icons.menu),
          Expanded(
            child: Column(
              children: [
                Text(
                  '语音助手',
                  style: TextStyle(
                    fontFamily: 'Noto Serif SC',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.0,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  '听风写意 · 静心叙事',
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 1.5,
                    color: AppTokens.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          _WabiSquareIcon(icon: Icons.history),
        ],
      ),
    );
  }
}

class _MicHalo extends StatefulWidget {
  const _MicHalo({required this.isListening, required this.compact});

  final bool isListening;
  final bool compact;

  @override
  State<_MicHalo> createState() => _MicHaloState();
}

class _MicHaloState extends State<_MicHalo> with TickerProviderStateMixin {
  late AnimationController _controller;
  late AnimationController _breathingController;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    // 4 seconds cycle for slower, calmer, Zen-like ripples
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();

    // 12 seconds cycle for healing 4-3-5 breathing pace
    _breathingController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOutCubic,
    );

    if (widget.isListening) {
      _fadeController.value = 1.0;
    }
  }

  double get _breathingProgress {
    final t = _breathingController.value;
    if (t < 4 / 12) {
      // Inhale 4s: 0.0 -> 1.0
      return Curves.easeInOutCubic.transform(t / (4 / 12));
    } else if (t < 7 / 12) {
      // Hold 3s: stays 1.0
      return 1.0;
    } else {
      // Exhale 5s: 1.0 -> 0.0
      final scale = (t - 7 / 12) / (5 / 12);
      return Curves.easeInOutCubic.transform(1.0 - scale);
    }
  }

  @override
  void didUpdateWidget(covariant _MicHalo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isListening) {
      _fadeController.forward();
    } else {
      _fadeController.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _breathingController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.compact ? 120.0 : 160.0;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: Listenable.merge(
                [_controller, _fadeAnimation, _breathingController]),
            builder: (context, child) {
              return CustomPaint(
                size: Size(size, size),
                painter: _KaresansuiRipplePainter(
                  progress: _controller.value,
                  opacity: _fadeAnimation.value,
                  breathingProgress: _breathingProgress,
                ),
              );
            },
          ),
          const _PressToTalkOrb(),
        ],
      ),
    );
  }
}

class _KaresansuiRipplePainter extends CustomPainter {
  _KaresansuiRipplePainter({
    required this.progress,
    required this.opacity,
    required this.breathingProgress,
  });

  final double progress;
  final double opacity;
  final double breathingProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const baseRadius = 50.0; // Half of core 100x100 square orb
    final maxRadius = size.width / 2;

    // 1. Draw Active listening ripples (when listening / opacity > 0)
    if (opacity > 0.0) {
      for (int i = 0; i < 4; i++) {
        // Offset each layer so they ripple sequentially
        final p = (progress + i / 4.0) % 1.0;
        final radius = baseRadius + p * (maxRadius - baseRadius);

        // Ink dispersion exponential decay on washi paper
        final decay = exp(-3.0 * p);
        final alpha = (opacity * decay * 0.35).clamp(0.0, 1.0);

        paint
          ..color = AppTokens.ink.withValues(alpha: alpha)
          ..strokeWidth = 1.2 - p * 0.5;

        _drawOrganicRing(canvas, center, radius, paint);
      }
    }

    // 2. Draw Idle Breathing Guide Halo (when idle / opacity < 1.0)
    if (opacity < 1.0) {
      final breathingOpacity =
          (1.0 - opacity) * 0.12 * (0.3 + breathingProgress * 0.7);
      if (breathingOpacity > 0.0) {
        // Extremely soft organic breathing ring expanding from radius 50 to 72
        final radius = baseRadius + breathingProgress * 22.0;
        paint
          ..color = AppTokens.ink.withValues(alpha: breathingOpacity)
          ..strokeWidth = 1.0;
        _drawOrganicRing(canvas, center, radius, paint);
      }
    }
  }

  void _drawOrganicRing(
      Canvas canvas, Offset center, double radius, Paint paint) {
    final path = Path();
    const int segments = 72;
    for (int i = 0; i <= segments; i++) {
      final theta = (i * 2 * pi) / segments;
      // 6-fold rake lines with very subtle organic perturbation
      final wave = sin(theta * 6) * 1.5 + cos(theta * 3) * 0.6;
      final r = radius + wave;
      final x = center.dx + r * cos(theta);
      final y = center.dy + r * sin(theta);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _KaresansuiRipplePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.opacity != opacity ||
      oldDelegate.breathingProgress != breathingProgress;
}

class _VoiceEditorBar extends StatelessWidget {
  const _VoiceEditorBar({
    required this.service,
    required this.controller,
    required this.onSendToChat,
    required this.onSendAndReview,
    required this.isSendingToChat,
  });

  final VoiceServiceBase service;
  final TextEditingController controller;
  final Future<void> Function() onSendToChat;
  final Future<void> Function() onSendAndReview;
  final bool isSendingToChat;

  @override
  Widget build(BuildContext context) {
    final transcript = service.isListening
        ? service.currentText.trim()
        : service.lastFinalText.trim();
    final subtitle = service.isListening ? '倾听中 · 实时纸页转写' : '转写文本 · 可直接修改';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTokens.bg0,
        border: Border.all(color: AppTokens.ink, width: 1.0),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            subtitle,
            style: const TextStyle(
              fontFamily: 'Noto Serif SC',
              color: AppTokens.inkMuted,
              fontWeight: FontWeight.w700,
              fontSize: 11.5,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(
                  color: AppTokens.ink.withValues(alpha: 0.15), width: 0.8),
              borderRadius: BorderRadius.circular(8),
            ),
            child: TextField(
              controller: controller,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: transcript.isEmpty ? '静候心声写录...' : transcript,
                hintStyle:
                    const TextStyle(color: AppTokens.inkMuted, fontSize: 14),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppTokens.ink,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  text: '发送到聊天',
                  primary: false,
                  disabled: isSendingToChat,
                  onTap: onSendToChat,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActionButton(
                  text: isSendingToChat ? '整理中…' : '发送并整理',
                  primary: true,
                  disabled: isSendingToChat,
                  onTap: onSendAndReview,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PressToTalkOrb extends ConsumerWidget {
  const _PressToTalkOrb();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(voiceServiceProvider);
    final active = service.isListening;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        HapticFeedback.mediumImpact();
        if (service.isListening) {
          await service.stopListening();
        } else {
          await service.startListening();
        }
      },
      child: AnimatedContainer(
        duration: AppTokens.dFast,
        curve: AppTokens.curve,
        width: 100,
        height: 100,
        decoration: BoxDecoration(
          color: active ? AppTokens.ink : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTokens.ink, width: active ? 2.0 : 1.5),
        ),
        child: Icon(
          active ? Icons.mic : Icons.mic_none,
          color: active ? Colors.white : AppTokens.ink,
          size: 34,
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.text,
    required this.primary,
    required this.onTap,
    this.disabled = false,
  });

  final String text;
  final bool primary;
  final VoidCallback onTap;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: disabled
          ? null
          : () {
              HapticFeedback.lightImpact();
              onTap();
            },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: disabled
              ? AppTokens.bg1
              : (primary ? AppTokens.ink : Colors.white),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: disabled
                ? AppTokens.ink.withValues(alpha: 0.15)
                : AppTokens.ink,
            width: 1.0,
          ),
        ),
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              color: disabled
                  ? AppTokens.inkMuted
                  : (primary ? Colors.white : AppTokens.ink),
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _WabiSquareIcon extends StatelessWidget {
  const _WabiSquareIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AppTokens.bg2,
        borderRadius: BorderRadius.circular(AppTokens.rSmall),
        border: Border.all(color: AppTokens.ink, width: 1.0),
      ),
      child: Icon(icon, color: AppTokens.ink, size: 20),
    );
  }
}
