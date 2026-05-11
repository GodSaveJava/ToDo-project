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
  bool _isAnalyzingTasks = false;
  String _lastSubmitFingerprint = '';
  DateTime? _lastSubmitAt;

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
                                isAnalyzingTasks: _isAnalyzingTasks,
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

  Future<void> _addTask() async {
    final text = _editController.text.trim();
    if (text.isEmpty) return;
    if (_isAnalyzingTasks) return;
    setState(() => _isAnalyzingTasks = true);
    try {
      final analyze = await ref.read(coachingApiProvider).analyze(text);
      final suggestions = analyze?.suggestions ?? const <TaskSuggestion>[];
      final drafts = suggestions.isEmpty
          ? <_EditableTaskDraft>[
              _EditableTaskDraft(
                id: 'fallback',
                title: _normalizeTitle(text),
                kind: TaskKind.mainline,
                selected: true,
              ),
            ]
          : suggestions
              .asMap()
              .entries
              .map((entry) => _EditableTaskDraft(
                    id: '${entry.key}_${DateTime.now().millisecondsSinceEpoch}',
                    title: _normalizeTitle(entry.value.title),
                    kind: entry.value.kind,
                    selected: true,
                  ))
              .toList();

      if (!mounted) return;
      final selected = await showModalBottomSheet<List<_EditableTaskDraft>>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => _TaskConfirmSheet(initialDrafts: drafts),
      );
      if (selected == null || selected.isEmpty) return;

      final cleaned = selected
          .where((draft) => draft.selected)
          .map((draft) => draft.copyWith(title: _normalizeTitle(draft.title)))
          .where((draft) => draft.title.isNotEmpty)
          .toList();
      if (cleaned.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('至少选择 1 条有效任务')),
          );
        }
        return;
      }

      final fingerprint = _fingerprint(
        cleaned.map((draft) => '${draft.kind.name}:${draft.title}').join('|'),
      );
      final now = DateTime.now();
      if (_lastSubmitFingerprint == fingerprint &&
          _lastSubmitAt != null &&
          now.difference(_lastSubmitAt!) < const Duration(seconds: 10)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('这批任务刚刚已添加')),
          );
        }
        return;
      }

      final taskCtrl = ref.read(taskControllerProvider);
      for (final draft in cleaned) {
        taskCtrl.addTask(draft.title, kind: draft.kind);
      }
      _lastSubmitFingerprint = fingerprint;
      _lastSubmitAt = now;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已添加 ${cleaned.length} 条任务')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('任务分析失败，请稍后重试')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isAnalyzingTasks = false);
      }
    }
  }

  String _normalizeTitle(String raw) {
    final compact = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (compact.length <= 36) return compact;
    return compact.substring(0, 36).trim();
  }

  String _fingerprint(String raw) {
    return raw.toLowerCase().replaceAll(RegExp(r'\s+'), '');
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
    required this.isAnalyzingTasks,
  });

  final VoiceServiceBase service;
  final TextEditingController controller;
  final VoidCallback onSendToChat;
  final Future<void> Function() onAddTask;
  final bool isAnalyzingTasks;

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
                  onPressed: isAnalyzingTasks ? null : onAddTask,
                  icon: isAnalyzingTasks
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.checklist),
                  label: Text(isAnalyzingTasks ? '分析中...' : '加入任务'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EditableTaskDraft {
  const _EditableTaskDraft({
    required this.id,
    required this.title,
    required this.kind,
    required this.selected,
  });

  final String id;
  final String title;
  final TaskKind kind;
  final bool selected;

  _EditableTaskDraft copyWith({
    String? id,
    String? title,
    TaskKind? kind,
    bool? selected,
  }) {
    return _EditableTaskDraft(
      id: id ?? this.id,
      title: title ?? this.title,
      kind: kind ?? this.kind,
      selected: selected ?? this.selected,
    );
  }
}

class _TaskConfirmSheet extends StatefulWidget {
  const _TaskConfirmSheet({required this.initialDrafts});

  final List<_EditableTaskDraft> initialDrafts;

  @override
  State<_TaskConfirmSheet> createState() => _TaskConfirmSheetState();
}

class _TaskConfirmSheetState extends State<_TaskConfirmSheet> {
  late List<_EditableTaskDraft> _drafts;

  @override
  void initState() {
    super.initState();
    _drafts = widget.initialDrafts;
  }

  @override
  Widget build(BuildContext context) {
    final selectedCount = _drafts.where((draft) => draft.selected && draft.title.trim().isNotEmpty).length;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 12,
          right: 12,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 12,
          top: 12,
        ),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('确认并编辑任务', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _drafts.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final draft = _drafts[index];
                      return Row(
                        children: [
                          Checkbox(
                            value: draft.selected,
                            onChanged: (value) => setState(() {
                              _drafts[index] = draft.copyWith(selected: value ?? false);
                            }),
                          ),
                          Expanded(
                            child: TextFormField(
                              initialValue: draft.title,
                              onChanged: (value) => _drafts[index] = draft.copyWith(title: value),
                              decoration: InputDecoration(
                                isDense: true,
                                prefixIcon: _kindIcon(draft.kind),
                                hintText: '任务标题',
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: _drafts.length <= 1
                                ? null
                                : () => setState(() {
                                      _drafts.removeAt(index);
                                    }),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('取消'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: selectedCount == 0
                            ? null
                            : () => Navigator.of(context).pop(_drafts),
                        child: Text('加入任务 ($selectedCount)'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _kindIcon(TaskKind kind) {
    switch (kind) {
      case TaskKind.mainline:
        return const Icon(Icons.flag, size: 16);
      case TaskKind.bait:
        return const Icon(Icons.bolt, size: 16);
      case TaskKind.recovery:
        return const Icon(Icons.self_improvement, size: 16);
    }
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
