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

class _TaskSuggestionBar extends ConsumerStatefulWidget {
  const _TaskSuggestionBar({required this.suggestions});

  final List<String> suggestions;

  @override
  ConsumerState<_TaskSuggestionBar> createState() => _TaskSuggestionBarState();
}

class _TaskSuggestionBarState extends ConsumerState<_TaskSuggestionBar> {
  bool _expanded = false;
  final Set<String> _selected = <String>{};

  void _syncSelection(List<String> unique) {
    if (_selected.isEmpty) {
      _selected.addAll(unique);
      return;
    }
    _selected.removeWhere((String t) => !unique.contains(t));
    if (_selected.isEmpty) {
      _selected.addAll(unique);
    }
  }

  void _showUndoSnackBar({
    required BuildContext context,
    required List<String> addedIds,
    required int count,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('\u5df2\u52a0\u5165 $count \u4e2a\u4efb\u52a1'),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: '\u64a4\u9500',
          onPressed: () {
            final taskCtrl = ref.read(taskControllerProvider);
            for (final String id in addedIds) {
              taskCtrl.removeTask(id);
            }
          },
        ),
      ),
    );
  }

  void _addTitles({
    required BuildContext context,
    required List<String> titles,
  }) {
    if (titles.isEmpty) return;
    final taskCtrl = ref.read(taskControllerProvider);
    final List<String> addedIds = <String>[];
    for (final String title in titles) {
      final String id = taskCtrl.addTask(title);
      if (id.isNotEmpty) {
        addedIds.add(id);
      }
    }
    ref.read(chatControllerProvider).clearTaskSuggestions();
    _showUndoSnackBar(context: context, addedIds: addedIds, count: addedIds.length);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final taskCtrl = ref.watch(taskControllerProvider);
    final existingTitles = taskCtrl.tasks.map((t) => t.title.trim()).toSet();
    final List<String> unique = widget.suggestions
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty && !existingTitles.contains(s))
        .toList();
    _syncSelection(unique);

    final title = unique.isEmpty
        ? '\u6ca1\u6709\u65b0\u7684\u4efb\u52a1\u9700\u8981\u52a0\u5165'
        : '\u68c0\u6d4b\u5230\u4efb\u52a1\u5efa\u8bae\uff0c\u8981\u52a0\u5165\u4efb\u52a1\u6e05\u5355\u5417\uff1f';

    final List<String> preview = unique.isEmpty ? widget.suggestions : unique;
    final int previewCount = preview.length > 5 ? 5 : preview.length;
    final int hiddenCount = preview.length - previewCount;
    final String previewText = preview.take(previewCount).join('\u3001');
    final String suffix = hiddenCount > 0 ? ' +$hiddenCount' : '';
    final List<String> recommended = unique.take(3).toList();
    final List<String> selectedTitles =
        unique.where((String t) => _selected.contains(t)).toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      color: AppTokens.bg1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTokens.accentIndigo,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: unique.isEmpty
                        ? null
                        : () => _addTitles(context: context, titles: recommended),
                    child: const Text('\u4e00\u952e\u52a0\u5165\uff08\u63a8\u8350\uff09'),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: unique.isEmpty
                        ? null
                        : () => setState(() => _expanded = !_expanded),
                    child: Text(
                      _expanded
                          ? '\u6536\u8d77\u7cbe\u7ec6\u9009\u62e9'
                          : '\u67e5\u770b\u66f4\u591a\u002f\u7cbe\u7ec6\u9009\u62e9',
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (_expanded && unique.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTokens.bg2,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  for (final String t in unique)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: _selected.contains(t),
                      activeColor: AppTokens.accentIndigo,
                      checkColor: Colors.white,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(
                        t,
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      onChanged: (bool? v) {
                        setState(() {
                          if (v == true) {
                            _selected.add(t);
                          } else {
                            _selected.remove(t);
                          }
                        });
                      },
                    ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTokens.accentBlue,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: selectedTitles.isEmpty
                          ? null
                          : () => _addTitles(
                                context: context,
                                titles: selectedTitles,
                              ),
                      child: Text(
                        '\u52a0\u5165\u5df2\u9009\uff08${selectedTitles.length}\uff09',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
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
