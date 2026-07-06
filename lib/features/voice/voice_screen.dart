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
  String _autoSubmittedText = '';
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
    final latest = service.lastFinalText.trim();
    if (latest.isNotEmpty && latest != _lastSyncedText) {
      _lastSyncedText = latest;
      _autoSubmittedText = latest;
      _editController.text = latest;
    }
    final alreadyAutoSubmitted = _autoSubmittedText.isNotEmpty &&
        _editController.text.trim() == _autoSubmittedText;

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
                        border: Border.all(color: AppTokens.ink, width: 1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          const SizedBox(height: 8),
                          const Text(
                            'Voice input',
                            style: TextStyle(
                              fontFamily: 'Noto Serif SC',
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: AppTokens.ink,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            service.isListening
                                ? 'Listening - tap again to finish'
                                : 'Tap the square to start speaking',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppTokens.inkMuted,
                            ),
                          ),
                          if (service.errorMessage.trim().isNotEmpty) ...[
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
                          const Spacer(),
                          _PressToTalkButton(service: service),
                          const Spacer(),
                          _VoiceEditorBar(
                            service: service,
                            controller: _editController,
                            onSendToChat: _sendToChat,
                            onSendAndReview: _sendToChatAndExplain,
                            isSendingToChat: _isSendingToChat,
                            alreadyAutoSubmitted: alreadyAutoSubmitted,
                            onEdited: () {
                              if (_autoSubmittedText.isNotEmpty) {
                                setState(() => _autoSubmittedText = '');
                              }
                            },
                          ),
                        ],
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
      successMessage:
          'Sent to chat. You can continue organizing it on the Chat page.',
      requestReply: false,
    );
  }

  Future<void> _sendToChatAndExplain() async {
    await _submitTranscript(
      successMessage:
          'Sent to AI for organizing. Open Chat to see the reply and next step.',
      requestReply: true,
    );
  }

  Future<void> _submitTranscript({
    required String successMessage,
    required bool requestReply,
  }) async {
    final text = _editController.text.trim();
    if (text.isEmpty || _isSendingToChat) return;

    setState(() => _isSendingToChat = true);
    try {
      final actions = ref.read(chatActionsProvider);
      if (requestReply) {
        await actions.addUserMessageAndReply(text);
      } else {
        await actions.addUserMessageOnly(text);
      }
      if (!mounted) return;
      _lastSyncedText = ref.read(voiceServiceProvider).lastFinalText.trim();
      _autoSubmittedText = '';
      _editController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(successMessage),
          action: SnackBarAction(
            label: 'Open Chat',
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
        const SnackBar(content: Text('Send failed. Please try again later.')),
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
                  'Voice assistant',
                  style: TextStyle(
                    fontFamily: 'Noto Serif SC',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Listen, capture, clarify',
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 1,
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

class _VoiceEditorBar extends StatelessWidget {
  const _VoiceEditorBar({
    required this.service,
    required this.controller,
    required this.onSendToChat,
    required this.onSendAndReview,
    required this.isSendingToChat,
    required this.alreadyAutoSubmitted,
    required this.onEdited,
  });

  final VoiceServiceBase service;
  final TextEditingController controller;
  final Future<void> Function() onSendToChat;
  final Future<void> Function() onSendAndReview;
  final bool isSendingToChat;
  final bool alreadyAutoSubmitted;
  final VoidCallback onEdited;

  @override
  Widget build(BuildContext context) {
    final transcript = service.isListening
        ? service.currentText.trim()
        : service.lastFinalText.trim();
    final subtitle = service.isListening
        ? 'Listening - live transcript'
        : 'Transcript text - editable';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTokens.bg0,
        border: Border.all(color: AppTokens.ink, width: 1),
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
          TextField(
            controller: controller,
            onChanged: (_) => onEdited(),
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: transcript.isEmpty
                  ? 'Speak softly, edit freely...'
                  : transcript,
              hintStyle: const TextStyle(
                color: AppTokens.inkMuted,
                fontSize: 14,
              ),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(
                  color: AppTokens.ink.withValues(alpha: 0.15),
                  width: 0.8,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(
                  color: AppTokens.ink.withValues(alpha: 0.15),
                  width: 0.8,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: AppTokens.ink, width: 1),
              ),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 10,
              ),
            ),
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppTokens.ink,
            ),
          ),
          const SizedBox(height: 12),
          if (alreadyAutoSubmitted) ...[
            const Text(
              'Already sent to Chat and AI is organizing it.',
              style: TextStyle(
                color: AppTokens.inkMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  text: 'Send to chat',
                  primary: false,
                  disabled: isSendingToChat || alreadyAutoSubmitted,
                  onTap: onSendToChat,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActionButton(
                  text: isSendingToChat ? 'Organizing...' : 'Send and organize',
                  primary: true,
                  disabled: isSendingToChat || alreadyAutoSubmitted,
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

class _PressToTalkButton extends StatelessWidget {
  const _PressToTalkButton({required this.service});

  final VoiceServiceBase service;

  @override
  Widget build(BuildContext context) {
    final active = service.isListening;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        HapticFeedback.mediumImpact();
        if (active) {
          await service.stopListening();
        } else {
          await service.startListening();
        }
      },
      child: AnimatedContainer(
        duration: AppTokens.dFast,
        curve: AppTokens.curve,
        width: 112,
        height: 112,
        decoration: BoxDecoration(
          color: active ? AppTokens.ink : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTokens.ink, width: active ? 2 : 1.5),
        ),
        child: Icon(
          active ? Icons.mic : Icons.mic_none,
          color: active ? Colors.white : AppTokens.ink,
          size: 36,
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
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: disabled
              ? AppTokens.bg1
              : (primary ? AppTokens.ink : Colors.white),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: disabled
                ? AppTokens.ink.withValues(alpha: 0.15)
                : AppTokens.ink,
            width: 1,
          ),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: disabled
                ? AppTokens.inkMuted
                : (primary ? Colors.white : AppTokens.ink),
            fontSize: 13,
            fontWeight: FontWeight.w700,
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
        border: Border.all(color: AppTokens.ink, width: 1),
      ),
      child: Icon(icon, color: AppTokens.ink, size: 20),
    );
  }
}
