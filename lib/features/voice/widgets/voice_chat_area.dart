import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_tokens.dart';
import '../../chat/chat_providers.dart';
import '../../chat/models/message.dart';
import '../voice_providers.dart';
import 'chat_bubble.dart';

class VoiceChatArea extends ConsumerWidget {
  const VoiceChatArea({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final voice = ref.watch(voiceServiceProvider);
    final chat = ref.watch(chatControllerProvider);

    final error = voice.errorMessage;
    final messages = chat.messages;
    final typing = voice.currentText.trim();
    final showTyping = typing.isNotEmpty && voice.isListening;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: AppTokens.bgCard,
        borderRadius: BorderRadius.circular(AppTokens.rCard),
        border: AppTokens.appBorder(),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (error.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: ChatBubble(
                isUser: false,
                text: error,
                accentColor: Colors.orangeAccent,
              ),
            ),
          if (messages.isEmpty && !showTyping)
            const Align(
              alignment: Alignment.centerLeft,
              child: ChatBubble(
                isUser: false,
                text: '你可以先说一件最小的事，比如“先打开文档”。',
                accentColor: AppTokens.accentMint,
              ),
            )
          else
            Flexible(
              child: ListView.separated(
                reverse: true,
                padding: const EdgeInsets.only(top: 8, bottom: 8),
                itemCount: messages.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final msg = messages[messages.length - 1 - index];
                  final isUser = msg.role == ChatRole.user;
                  final accent =
                      isUser ? AppTokens.accentBlue : AppTokens.accentMint;
                  return Align(
                    alignment:
                        isUser ? Alignment.centerRight : Alignment.centerLeft,
                    child: ChatBubble(
                      isUser: isUser,
                      text: msg.text,
                      accentColor: accent,
                    ),
                  );
                },
              ),
            ),
          if (showTyping) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: ChatBubble(
                isUser: true,
                text: typing,
                accentColor: AppTokens.accentBlue,
              ),
            ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
