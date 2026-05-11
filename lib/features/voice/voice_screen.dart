import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_tokens.dart';
import '../chat/chat_providers.dart';
import '../tasks/models/task.dart';
import '../tasks/task_providers.dart';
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
  String _lastSynced = '';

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
    if (latest.isNotEmpty && latest != _lastSynced) {
      _lastSynced = latest;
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
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(36),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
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
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              return AnimatedPadding(
                                duration: const Duration(milliseconds: 180),
                                curve: Curves.easeOut,
                                padding: EdgeInsets.only(
                                  bottom: MediaQuery.viewInsetsOf(context).bottom,
                                ),
                                child: SingleChildScrollView(
                                  physics: const BouncingScrollPhysics(),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const SizedBox(height: 14),
                                        _MicHalo(compact: keyboardVisible),
                                        const SizedBox(height: 12),
                                        Text(
                                          '语音输入',
                                          style: TextStyle(
                                            fontSize: keyboardVisible ? 24 : 30,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          service.isListening ? '正在聆听…再次点击结束' : '点击麦克风开始',
                                          style: const TextStyle(fontSize: 18, color: AppTokens.inkMuted),
                                        ),
                                        if (service.errorMessage.trim().isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            service.errorMessage,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(fontSize: 14, color: Colors.redAccent),
                                          ),
                                        ],
                                        const SizedBox(height: 10),
                                        _VoiceEditorBar(
                                          service: service,
                                          controller: _editController,
                                          onSendToChat: _sendToChat,
                                          onAddTask: _addTask,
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

  void _sendToChat() {
    final text = _editController.text.trim();
    if (text.isEmpty) return;
    ref.read(chatActionsProvider).addUserMessageAndReply(text);
  }

  void _addTask() {
    final text = _editController.text.trim();
    if (text.isEmpty) return;
    ref.read(taskControllerProvider).addTask(text, kind: TaskKind.mainline);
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
                Text('点击开始，点击结束', style: TextStyle(color: AppTokens.inkMuted, fontSize: 18)),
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
  const _MicHalo({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 128.0 : 200.0;
    return Container(
      width: size,
      height: size,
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

class _VoiceEditorBar extends StatelessWidget {
  const _VoiceEditorBar({
    required this.service,
    required this.controller,
    required this.onSendToChat,
    required this.onAddTask,
  });

  final VoiceServiceBase service;
  final TextEditingController controller;
  final VoidCallback onSendToChat;
  final VoidCallback onAddTask;

  @override
  Widget build(BuildContext context) {
    final transcript =
        service.isListening ? service.currentText.trim() : service.lastFinalText.trim();
    final subtitle = service.isListening ? '识别中（实时文本）' : '识别后可修改再发送';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        gradient: AppTokens.cardGradient,
        border: AppTokens.appBorder(0.32),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(subtitle, style: const TextStyle(color: AppTokens.inkMuted, fontSize: 13)),
          const SizedBox(height: 8),
          TextField(
            controller: controller,
            minLines: 2,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: transcript.isEmpty ? '等待识别结果…' : transcript,
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.72),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onSendToChat,
                  icon: const Icon(Icons.send),
                  label: const Text('发送到聊天'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: onAddTask,
                  icon: const Icon(Icons.checklist),
                  label: const Text('加入任务'),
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
        if (service.isListening) {
          await service.stopListening();
        } else {
          await service.startListening();
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: active ? 128 : 118,
        height: active ? 128 : 118,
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
