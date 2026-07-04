import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_tab_scope.dart';
import '../../../app/theme/app_tokens.dart';
import '../../tasks/models/task.dart';
import '../../tasks/task_providers.dart';
import '../../tasks/widgets/task_draft_dialog.dart';
import '../chat_controller.dart';
import '../chat_providers.dart';
import '../coaching_api.dart';
import '../models/message.dart';

class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key});

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    await ref.read(chatActionsProvider).addUserMessageAndReply(text);
  }

  Future<void> _openTaskDraft(List<TaskSuggestion> tasks) async {
    final selectedDrafts = await showDialog<List<EditableTaskDraft>>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.28),
      builder: (_) => TaskDraftDialog(
        initialDrafts: buildTaskDraftsFromSuggestions(tasks),
      ),
    );
    if (!mounted || selectedDrafts == null || selectedDrafts.isEmpty) return;

    final cleaned = selectedDrafts
        .where((draft) => draft.selected)
        .map(
          (draft) => draft.copyWith(
            title: normalizeTaskDraftTitle(draft.title),
          ),
        )
        .where((draft) => draft.title.isNotEmpty)
        .toList();
    if (cleaned.isEmpty) return;

    final taskCtrl = ref.read(taskControllerProvider);
    for (final draft in cleaned) {
      taskCtrl.addTask(draft.title, kind: draft.kind);
    }
    ref.read(chatControllerProvider).clearTaskSuggestions();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(
      SnackBar(
        content: Text('已加入 ${cleaned.length} 条任务'),
        action: SnackBarAction(
          label: '查看任务',
          onPressed: () =>
              AppTabScope.maybeOf(context)?.selectTab(AppTabs.tasks),
        ),
      ),
    );
  }

  Future<void> _handleAction(CoachingAction action, ChatController chat) async {
    switch (action) {
      case CoachingAction.joinPlan:
        await _openTaskDraft(chat.taskSuggestions);
        break;
      case CoachingAction.makeLighter:
        await chat.makeSuggestionsLighter();
        break;
      case CoachingAction.wrongGoal:
        chat.correctWrongGoal();
        break;
      case CoachingAction.keepTalking:
        chat.keepTalking();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(chatControllerProvider);
    final messages = chat.messages;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            const _TopBar(),
            const SizedBox(height: 10),
            const _HeroCard(),
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                children: [
                  if (messages.isEmpty)
                    const _AiBubble(
                      text: '好，我们一步一步来。先从一件最小的事开始。',
                      time: '--:--',
                    )
                  else
                    ...messages.map((message) {
                      if (message.role == ChatRole.user) {
                        return _UserBubble(
                          text: message.text,
                          time: _hm(message.createdAt),
                        );
                      }
                      return _AiBubble(
                        text: message.text,
                        time: _hm(message.createdAt),
                      );
                    }),
                  if (chat.taskSuggestions.isNotEmpty &&
                      chat.pendingActions.isNotEmpty)
                    _TaskConfirmCard(
                      tasks: chat.taskSuggestions,
                      stage: chat.currentStage,
                      panelHint: chat.currentPanelHint,
                      actions: chat.pendingActions,
                      onAction: (action) => _handleAction(action, chat),
                    ),
                ],
              ),
            ),
            if (chat.isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: LinearProgressIndicator(
                  minHeight: 3,
                  borderRadius: BorderRadius.all(Radius.circular(999)),
                  color: AppTokens.accentBlue,
                ),
              ),
            if (chat.errorMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  chat.errorMessage,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
            _Composer(controller: _controller, onSend: _send),
          ],
        ),
      ),
    );
  }

  static String _hm(DateTime t) {
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          const _WabiSquareIcon(icon: Icons.menu),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              children: [
                Text(
                  '自救手册',
                  style: TextStyle(
                    fontFamily: 'Noto Serif SC',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.0,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'WABI · SABI',
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 1.5,
                    color: AppTokens.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTokens.bg2,
              borderRadius: BorderRadius.circular(AppTokens.rSmall),
              border: Border.all(color: AppTokens.ink, width: 1.0),
            ),
            child: const Icon(Icons.person, color: AppTokens.ink),
          ),
        ],
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTokens.bg2,
          borderRadius: BorderRadius.circular(AppTokens.rCard),
          border: Border.all(color: AppTokens.ink, width: 1.0),
        ),
        child: Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.spa_outlined,
                        color: AppTokens.inkMuted,
                        size: 14,
                      ),
                      SizedBox(width: 6),
                      Text(
                        '专注当下',
                        style: TextStyle(
                          color: AppTokens.inkMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 6),
                  Text(
                    '先做一件最小的事',
                    style: TextStyle(
                      fontFamily: 'Noto Serif SC',
                      fontSize: 20,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    '小步开始，就是推进。',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTokens.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppTokens.bg0,
                borderRadius: BorderRadius.circular(AppTokens.rSmall),
                border: Border.all(color: AppTokens.ink, width: 1.0),
              ),
              child: const Center(
                child: Text(
                  '侘',
                  style: TextStyle(
                    fontFamily: 'Noto Serif SC',
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppTokens.ink,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UserBubble extends StatelessWidget {
  const _UserBubble({required this.text, required this.time});

  final String text;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(top: 16, left: 90),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          color: AppTokens.bg2,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(AppTokens.rBubble),
            topRight: Radius.circular(4),
            bottomLeft: Radius.circular(AppTokens.rBubble),
            bottomRight: Radius.circular(AppTokens.rBubble),
          ),
          border: Border.all(
            color: AppTokens.ink.withValues(alpha: 0.25),
            width: 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              text,
              style: const TextStyle(
                fontSize: 15,
                height: 1.5,
                fontWeight: FontWeight.w500,
                color: AppTokens.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              time,
              style: const TextStyle(
                color: AppTokens.inkMuted,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AiBubble extends StatelessWidget {
  const _AiBubble({required this.text, required this.time});

  final String text;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const Padding(
          padding: EdgeInsets.only(right: 10, bottom: 2),
          child: _WabiSquareIcon(icon: Icons.spa, size: 16),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.only(top: 16, right: 44),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            decoration: BoxDecoration(
              color: AppTokens.bg2,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(AppTokens.rBubble),
                bottomLeft: Radius.circular(AppTokens.rBubble),
                bottomRight: Radius.circular(AppTokens.rBubble),
              ),
              border: Border.all(color: AppTokens.ink, width: 1.0),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '整理 · 缓释',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppTokens.inkMuted,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  text,
                  style: const TextStyle(
                    fontFamily: 'Noto Serif SC',
                    fontSize: 15.5,
                    height: 1.7,
                    fontWeight: FontWeight.w600,
                    color: AppTokens.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    time,
                    style: const TextStyle(
                      color: AppTokens.inkMuted,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TaskConfirmCard extends StatelessWidget {
  const _TaskConfirmCard({
    required this.tasks,
    required this.stage,
    required this.panelHint,
    required this.actions,
    required this.onAction,
  });

  final List<TaskSuggestion> tasks;
  final CoachingStage? stage;
  final String panelHint;
  final List<CoachingAction> actions;
  final ValueChanged<CoachingAction> onAction;

  @override
  Widget build(BuildContext context) {
    final cleaned =
        tasks.where((it) => it.title.trim().isNotEmpty).take(6).toList();
    if (cleaned.isEmpty) return const SizedBox.shrink();

    final hasJoinPlan = actions.contains(CoachingAction.joinPlan);
    final extraActions =
        actions.where((a) => a != CoachingAction.joinPlan).toList();

    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTokens.bg2,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTokens.ink, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            panelHint.trim().isNotEmpty
                ? panelHint.trim()
                : _titleForStage(stage),
            style: const TextStyle(
              fontFamily: 'Noto Serif SC',
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: AppTokens.ink,
            ),
          ),
          const SizedBox(height: 12),
          ...cleaned.map(
            (task) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppTokens.bg0,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppTokens.ink.withValues(alpha: 0.12),
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  _TaskKindBadge(kind: task.kind),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      task.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTokens.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (hasJoinPlan) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _ActionButton(
                    text: '继续聊',
                    primary: false,
                    onTap: () => onAction(CoachingAction.keepTalking),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ActionButton(
                    text: '加入计划',
                    primary: true,
                    onTap: () => onAction(CoachingAction.joinPlan),
                  ),
                ),
              ],
            ),
          ],
          if (extraActions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: extraActions.map((action) {
                final label = switch (action) {
                  CoachingAction.joinPlan => '加入计划',
                  CoachingAction.makeLighter => '改轻一点',
                  CoachingAction.wrongGoal => '不是这个意思',
                  CoachingAction.keepTalking => '继续聊',
                };
                return InkWell(
                  onTap: () => onAction(action),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(
                        color: AppTokens.ink.withValues(alpha: 0.15),
                        width: 0.8,
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppTokens.inkMuted,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  static String _titleForStage(CoachingStage? stage) {
    return switch (stage) {
      CoachingStage.refineOnly => '我先帮你理出了几步，我们先继续顺一顺。',
      CoachingStage.softRefineWithJoinAvailable => '我先帮你收成了几步，你看看这样对不对。',
      CoachingStage.planReady => '这几步已经比较清楚了，可以整理进计划。',
      null => '我先帮你理出了几步，我们先继续顺一顺。',
    };
  }
}

class _TaskKindBadge extends StatelessWidget {
  const _TaskKindBadge({required this.kind});

  final TaskKind kind;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (kind) {
      TaskKind.mainline => ('主线', const Color(0xFF5B6EAE)),
      TaskKind.bait => ('起步', const Color(0xFF8F63BF)),
      TaskKind.recovery => ('恢复', const Color(0xFF3D9B7A)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppTokens.ink, width: 0.8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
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
  });

  final String text;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: primary ? AppTokens.ink : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTokens.ink, width: 1.0),
        ),
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              color: primary ? Colors.white : AppTokens.ink,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({required this.controller, required this.onSend});

  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: AppTokens.bg2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTokens.ink, width: 1.0),
        ),
        child: Row(
          children: [
            const _WabiSquareIcon(icon: Icons.add, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: controller,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                decoration: const InputDecoration(
                  hintText: '输入消息...',
                  hintStyle: TextStyle(
                    color: AppTokens.inkMuted,
                    fontSize: 14.5,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(vertical: 8),
                ),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: AppTokens.ink,
                ),
              ),
            ),
            const SizedBox(width: 10),
            InkWell(
              onTap: onSend,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppTokens.ink,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.mic, color: Colors.white, size: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WabiSquareIcon extends StatelessWidget {
  const _WabiSquareIcon({required this.icon, this.size = 20});

  final IconData icon;
  final double size;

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
      child: Icon(icon, color: AppTokens.ink, size: size),
    );
  }
}
