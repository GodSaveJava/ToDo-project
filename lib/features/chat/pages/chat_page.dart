import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../chat/chat_providers.dart';
import '../../chat/models/message.dart';
import '../../tasks/task_providers.dart';
import '../../../app/theme/app_tokens.dart';

class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key});

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    final chat = ref.read(chatControllerProvider);
    chat.addUserMessage(text);
    _controller.clear();
    chat.requestAiReply();
    Future.delayed(const Duration(milliseconds: 100), _scrollToBottom);
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: AppTokens.dBase,
        curve: AppTokens.curve,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(chatControllerProvider);
    final messages = chat.messages;

    return Scaffold(
      backgroundColor: AppTokens.bg0,
      appBar: AppBar(
        backgroundColor: AppTokens.bg1,
        title: const Text('和 AI 聊聊', style: TextStyle(color: Colors.white, fontSize: 18)),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.white54),
            onPressed: () => ref.read(chatControllerProvider).clearHistory(),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: messages.isEmpty
                ? const _EmptyState()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    itemCount: messages.length,
                    itemBuilder: (context, i) => _BubbleItem(message: messages[i]),
                  ),
          ),
          if (chat.isLoading)
            const LinearProgressIndicator(color: AppTokens.accentBlue, minHeight: 2),
          if (chat.errorMessage.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(chat.errorMessage,
                  style: const TextStyle(color: AppTokens.accentPink, fontSize: 13)),
            ),
          if (chat.taskSuggestions.isNotEmpty)
            _TaskSuggestionBar(suggestions: chat.taskSuggestions),
          _InputBar(controller: _controller, onSend: _send),
        ],
      ),
    );
  }
}

class _TaskSuggestionBar extends ConsumerWidget {
  const _TaskSuggestionBar({required this.suggestions});

  final List<String> suggestions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final taskCtrl = ref.watch(taskControllerProvider);
    final existingTitles = taskCtrl.tasks.map((t) => t.title.trim()).toSet();
    final List<String> unique = suggestions
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty && !existingTitles.contains(s))
        .toList();

    final title = unique.isEmpty
        ? '\u6ca1\u6709\u65b0\u7684\u4efb\u52a1\u9700\u8981\u52a0\u5165'
        : '\u68c0\u6d4b\u5230\u4efb\u52a1\u5efa\u8bae\uff0c\u8981\u52a0\u5165\u4efb\u52a1\u6e05\u5355\u5417\uff1f';

    final List<String> preview = unique.isEmpty ? suggestions : unique;
    final int previewCount = preview.length > 5 ? 5 : preview.length;
    final int hiddenCount = preview.length - previewCount;
    final String previewText = preview.take(previewCount).join('\u3001');
    final String suffix = hiddenCount > 0 ? ' +$hiddenCount' : '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      color: AppTokens.bg1,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 6),
                Text(
                  '$previewText$suffix',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white54, fontSize: 12, height: 1.3),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () => ref.read(chatControllerProvider).clearTaskSuggestions(),
            child: const Text(
              '\u4e0d\u7528',
              style: TextStyle(color: Colors.white54, fontSize: 13),
            ),
          ),
          const SizedBox(width: 4),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTokens.accentIndigo,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: unique.isEmpty
                ? null
                : () {
                    for (final t in unique) {
                      taskCtrl.addTask(t);
                    }
                    ref.read(chatControllerProvider).clearTaskSuggestions();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('\u5df2\u52a0\u5165 ${unique.length} \u4e2a\u4efb\u52a1'),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
            child: const Text('\u52a0\u5165'),
          ),
        ],
      ),
    );
  }
}

class _BubbleItem extends StatelessWidget {
  const _BubbleItem({required this.message});
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == ChatRole.user;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          gradient: isUser
              ? AppTokens.primaryGradient
              : const LinearGradient(colors: [Color(0xFF1E1A35), Color(0xFF1E1A35)]),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(AppTokens.rBubble),
            topRight: const Radius.circular(AppTokens.rBubble),
            bottomLeft: Radius.circular(isUser ? AppTokens.rBubble : 4),
            bottomRight: Radius.circular(isUser ? 4 : AppTokens.rBubble),
          ),
        ),
        child: Text(
          message.text,
          style: TextStyle(
            color: isUser ? Colors.white : Colors.white.withAlpha(230),
            fontSize: 15,
            height: 1.5,
          ),
        ),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({required this.controller, required this.onSend});
  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      color: AppTokens.bg1,
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: '说点什么吧～',
                hintStyle: TextStyle(color: Colors.white.withAlpha(102)),
                filled: true,
                fillColor: AppTokens.bg2,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppTokens.rBubble),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              onSubmitted: (_) => onSend(),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onSend,
            child: Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                gradient: AppTokens.primaryGradient,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('✨', style: TextStyle(fontSize: 48)),
          SizedBox(height: 16),
          Text('嘿，今天想聊点什么？', style: TextStyle(color: Colors.white54, fontSize: 16)),
          SizedBox(height: 8),
          Text('说说你在想的事情，我来帮你整理～',
              style: TextStyle(color: Colors.white38, fontSize: 13)),
        ],
      ),
    );
  }
}
