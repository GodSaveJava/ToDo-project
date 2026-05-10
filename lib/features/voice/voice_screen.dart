import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_tokens.dart';
import 'voice_providers.dart';
import 'voice_service_base.dart';
import 'widgets/celebration_overlay.dart';

class VoiceScreen extends ConsumerWidget {
  const VoiceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(voiceServiceProvider);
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
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(36),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(20, 30, 20, 20),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xE8F7F2F6), Color(0xDDF4EDF3)],
                            ),
                            border: AppTokens.appBorder(0.34),
                            borderRadius: BorderRadius.circular(36),
                            boxShadow: const [AppTokens.cardShadow],
                          ),
                          child: Column(
                            children: [
                              const SizedBox(height: 36),
                              const _MicHalo(),
                              const SizedBox(height: 28),
                              const Text('按住说话', style: TextStyle(fontSize: 40, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 8),
                              Text(
                                service.isListening ? '正在聆听…' : '松开后自动识别',
                                style: const TextStyle(fontSize: 22, color: AppTokens.inkMuted),
                              ),
                              const Spacer(),
                              _VoiceTranscriptBar(service: service),
                            ],
                          ),
                        ),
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
}

class _VoiceTopBar extends StatelessWidget {
  const _VoiceTopBar();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          _CircleIcon(icon: Icons.menu),
          Expanded(
            child: Column(
              children: [
                Text('语音助手', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700)),
                SizedBox(height: 3),
                Text('按住说话，释放发送', style: TextStyle(color: AppTokens.inkMuted, fontSize: 22)),
              ],
            ),
          ),
          _CircleIcon(icon: Icons.history),
        ],
      ),
    );
  }
}

class _MicHalo extends StatelessWidget {
  const _MicHalo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 210,
      height: 210,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: AppTokens.accentIndigo.withValues(alpha: 0.33), blurRadius: 50),
        ],
      ),
      child: const Center(child: _PressToTalkOrb()),
    );
  }
}

class _VoiceTranscriptBar extends StatelessWidget {
  const _VoiceTranscriptBar({required this.service});

  final VoiceServiceBase service;

  @override
  Widget build(BuildContext context) {
    final transcript = service.isListening
        ? service.currentText.trim()
        : service.lastFinalText.trim();
    final title = transcript.isEmpty ? '等待语音输入…' : transcript;
    final subtitle = service.isListening ? '识别中' : '最近一次识别结果';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        gradient: AppTokens.cardGradient,
        border: AppTokens.appBorder(0.32),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(subtitle, style: const TextStyle(color: AppTokens.inkMuted, fontSize: 15)),
              ],
            ),
          ),
          const Icon(Icons.graphic_eq, color: AppTokens.accentPink),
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
      onLongPressStart: (_) => service.startListening(),
      onLongPressEnd: (_) => service.stopListening(),
      onLongPressCancel: service.stopListening,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: active ? 130 : 120,
        height: active ? 130 : 120,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: AppTokens.primaryGradient,
          boxShadow: [
            BoxShadow(
              color: AppTokens.accentBlue.withValues(alpha: active ? 0.45 : 0.25),
              blurRadius: active ? 30 : 18,
              spreadRadius: active ? 3 : 1,
            ),
          ],
        ),
        child: Icon(active ? Icons.mic : Icons.mic_none, color: Colors.white, size: 50),
      ),
    );
  }
}

class _CircleIcon extends StatelessWidget {
  const _CircleIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.72),
        shape: BoxShape.circle,
        border: AppTokens.appBorder(0.4),
        boxShadow: const [AppTokens.softShadow],
      ),
      child: Icon(icon, color: AppTokens.ink, size: 21),
    );
  }
}
