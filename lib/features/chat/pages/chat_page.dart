import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_tokens.dart';
import '../../chat/chat_providers.dart';
import '../../chat/models/message.dart';
import '../../tasks/task_providers.dart';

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
    Future.delayed(const Duration(milliseconds: 120), _scrollToBottom);
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: AppTokens.dBase,
      curve: AppTokens.curve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(chatControllerProvider);
    final messages = chat.messages;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('AI 对话'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: '清空对话',
            onPressed: () => ref.read(chatControllerProvider).clearHistory(),
          ),
        ],
      ),
      body: Column(
        children: [
          const _TopHint(),
          Expanded(
            child: messages.isEmpty
                ? const _EmptyState()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
                    itemCount: messages.length,
                    itemBuilder: (context, i) => _BubbleItem(message: messages[i]),
                  ),
          ),
          if (chat.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: LinearProgressIndicator(
                color: AppTokens.accentBlue,
                minHeight: 3,
                borderRadius: BorderRadius.all(Radius.circular(999)),
              ),
            ),
          if (chat.errorMessage.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: _InfoChip(
                color: AppTokens.accentPink,
                text: chat.errorMessage,
              ),
            ),
          if (chat.taskSuggestions.isNotEmpty)
            _TaskSuggestionBar(suggestions: chat.taskSuggestions),
          _InputBar(controller: _controller, onSend: _send),
        ],
      ),
    );
  }
}

class _TopHint extends StatelessWidget {
  const _TopHint();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppTokens.bgCard.withValues(alpha: 0.86),
          borderRadius: BorderRadius.circular(14),
          border: AppTokens.appBorder(0.14),
        ),
        child: const Row(
          children: [
            Icon(Icons.auto_awesome, size: 16, color: AppTokens.accentMint),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                '告诉我你现在卡住的点，我会帮你拆成下一步。',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Colors.white, fontSize: 12),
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
        content: Text('已加入 $count 个任务'),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: '撤销',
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
  Widget build(BuildContext context) {
    final taskCtrl = ref.watch(taskControllerProvider);
    final existingTitles = taskCtrl.tasks.map((t) => t.title.trim()).toSet();
    final List<String> unique = widget.suggestions
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty && !existingTitles.contains(s))
        .toList();
    _syncSelection(unique);

    final List<String> preview = unique.isEmpty ? widget.suggestions : unique;
    final int previewCount = preview.length > 5 ? 5 : preview.length;
    final int hiddenCount = preview.length - previewCount;
    final String previewText = preview.take(previewCount).join('、');
    final String suffix = hiddenCount > 0 ? ' +$hiddenCount' : '';
    final List<String> recommended = unique.take(3).toList();
    final List<String> selectedTitles =
        unique.where((String t) => _selected.contains(t)).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: AppTokens.bgCard.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(14),
          border: AppTokens.appBorder(0.18),
          boxShadow: const [AppTokens.cardShadow],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.task_alt, size: 16, color: AppTokens.accentMint),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    unique.isEmpty ? '没有新的任务建议' : '我帮你拆好了下一步，要加入任务清单吗？',
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '$previewText$suffix',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white60, fontSize: 12, height: 1.3),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                TextButton(
                  onPressed: () => ref.read(chatControllerProvider).clearTaskSuggestions(),
                  child: const Text('不用'),
                ),
                const Spacer(),
                TextButton(
                  onPressed: unique.isEmpty
                      ? null
                      : () => setState(() => _expanded = !_expanded),
                  child: Text(_expanded ? '收起精细选择' : '查看更多/精细选择'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTokens.accentIndigo,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: unique.isEmpty
                      ? null
                      : () => _addTitles(context: context, titles: recommended),
                  child: const Text('一键加入（推荐）'),
                ),
              ],
            ),
            if (_expanded && unique.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTokens.bg2,
                  borderRadius: BorderRadius.circular(12),
                  border: AppTokens.appBorder(0.12),
                ),
                child: Column(
                  children: [
                    for (final String task in unique)
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: _selected.contains(task),
                        activeColor: AppTokens.accentBlue,
                        checkColor: Colors.white,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(
                          task,
                          style: const TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                        onChanged: (bool? value) {
                          setState(() {
                            if (value == true) {
                              _selected.add(task);
                            } else {
                              _selected.remove(task);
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
                          foregroundColor: AppTokens.bg0,
                        ),
                        onPressed: selectedTitles.isEmpty
                            ? null
                            : () => _addTitles(context: context, titles: selectedTitles),
                        child: Text('加入已选（${selectedTitles.length}）'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BubbleItem extends StatelessWidget {
  const _BubbleItem({required this.message});
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final bool isUser = message.role == ChatRole.user;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        decoration: BoxDecoration(
          gradient: isUser
              ? const LinearGradient(
                  colors: [AppTokens.accentIndigo, AppTokens.accentBlue],
                )
              : null,
          color: isUser ? null : AppTokens.bgCard,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(AppTokens.rBubble),
            topRight: const Radius.circular(AppTokens.rBubble),
            bottomLeft: Radius.circular(isUser ? AppTokens.rBubble : 6),
            bottomRight: Radius.circular(isUser ? 6 : AppTokens.rBubble),
          ),
          border: isUser ? null : AppTokens.appBorder(0.16),
        ),
        child: Text(
          message.text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            height: 1.45,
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        decoration: BoxDecoration(
          color: AppTokens.bgCard.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(22),
          border: AppTokens.appBorder(0.15),
          boxShadow: const [AppTokens.cardShadow],
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  hintText: '说说你现在在想什么…',
                  hintStyle: TextStyle(color: Colors.white54),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                ),
                onSubmitted: (_) => onSend(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: onSend,
              style: IconButton.styleFrom(
                backgroundColor: AppTokens.accentBlue,
                foregroundColor: AppTokens.bg0,
              ),
              icon: const Icon(Icons.send_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(20),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppTokens.bgCard.withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(AppTokens.rLarge),
          border: AppTokens.appBorder(0.16),
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.forum_rounded, size: 42, color: AppTokens.accentMint),
            SizedBox(height: 14),
            Text(
              '开始今天的第一轮对话',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 8),
            Text(
              '你不用一次说清全部，我会帮你整理出下一步。',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}
