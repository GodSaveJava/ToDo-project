import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../chat/chat_providers.dart';
import '../../chat/models/message.dart';
import '../voice_providers.dart';
import 'chat_bubble.dart';

/// 聊天区域：
/// - 展示历史“用户消息”（右侧）
/// - 展示实时转写（底部一条临时气泡）
/// - 展示错误（左侧 AI 气泡接住）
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

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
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
                accentColor: Colors.redAccent.withOpacity(0.8),
              ),
            ),
          if (messages.isEmpty && !showTyping)
            Align(
              alignment: Alignment.centerLeft,
              child: ChatBubble(
                isUser: false,
                text: '今天想从哪一件小事开始呢？随便跟我说说～',
                accentColor: const Color(0xFFFFB4E6),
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
                  final accent = isUser
                      ? const Color(0xFF87F5FF)
                      : const Color(0xFFFFB4E6);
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
                accentColor: const Color(0xFF87F5FF),
              ),
            ),
          ],
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
