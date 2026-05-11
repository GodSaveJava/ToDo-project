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
  String _lastSyncedText = '';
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
    if (latest.isNotEmpty && latest != _lastSyncedText) {
      _lastSyncedText = latest;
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
                                          service.isListening
                                              ? '正在聆听中，点击麦克风结束'
                                              : '点击麦克风开始说话',
                                          style: const TextStyle(
                                            fontSize: 18,
                                            color: AppTokens.inkMuted,
                                          ),
                                        ),
                                        if (service.errorMessage.trim().isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            service.errorMessage,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              color: Colors.redAccent,
                                            ),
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
    if (text.isEmpty || _isAnalyzingTasks) return;

    setState(() => _isAnalyzingTasks = true);
    try {
      final analyze = await ref.read(coachingApiProvider).analyze(text);
      final suggestions = analyze?.suggestions ?? const <TaskSuggestion>[];
      final drafts = _buildDraftsFromAnalyze(text, suggestions);

      if (!mounted) return;
      final selectedDrafts = await showDialog<List<_EditableTaskDraft>>(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black.withValues(alpha: 0.28),
        builder: (_) => _TaskConfirmDialog(initialDrafts: drafts),
      );
      if (selectedDrafts == null || selectedDrafts.isEmpty) return;

      final cleaned = selectedDrafts
          .where((draft) => draft.selected)
          .map((draft) => draft.copyWith(title: _normalizeTitle(draft.title)))
          .where((draft) => draft.title.isNotEmpty)
          .toList();
      if (cleaned.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('请至少选择 1 条有效任务')),
        );
        return;
      }

      final fingerprint = _fingerprint(
        cleaned.map((draft) => '${draft.kind.name}:${draft.title}').join('|'),
      );
      final now = DateTime.now();
      if (_lastSubmitFingerprint == fingerprint &&
          _lastSubmitAt != null &&
          now.difference(_lastSubmitAt!) < const Duration(seconds: 10)) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('这批任务刚刚已添加，请勿重复提交')),
        );
        return;
      }

      final taskCtrl = ref.read(taskControllerProvider);
      for (final draft in cleaned) {
        taskCtrl.addTask(draft.title, kind: draft.kind);
      }
      _lastSubmitFingerprint = fingerprint;
      _lastSubmitAt = now;

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已添加 ${cleaned.length} 条任务')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('任务分析失败，请稍后重试')),
      );
    } finally {
      if (mounted) setState(() => _isAnalyzingTasks = false);
    }
  }

  List<_EditableTaskDraft> _buildDraftsFromAnalyze(
    String rawText,
    List<TaskSuggestion> suggestions,
  ) {
    final normalizedSuggestions = suggestions
        .map(
          (suggestion) => TaskSuggestion(
            title: _normalizeTitle(suggestion.title),
            kind: suggestion.kind,
          ),
        )
        .where((suggestion) => suggestion.title.isNotEmpty)
        .toList();

    final fallbackSuggestions = _splitRawTasks(rawText)
        .asMap()
        .entries
        .map(
          (entry) => TaskSuggestion(
            title: entry.value,
            kind: entry.key == 0 ? TaskKind.mainline : TaskKind.bait,
          ),
        )
        .toList();

    final merged = <TaskSuggestion>[];
    final seen = <String>{};
    void append(TaskSuggestion item) {
      final normalized = _normalizeTitle(item.title);
      if (normalized.isEmpty) return;
      final key = _fingerprint(normalized);
      if (!seen.add(key)) return;
      merged.add(TaskSuggestion(title: normalized, kind: item.kind));
    }

    for (final item in normalizedSuggestions) {
      append(item);
    }
    for (final item in fallbackSuggestions) {
      append(item);
    }

    if (merged.isEmpty) {
      merged.add(TaskSuggestion(title: _normalizeTitle(rawText), kind: TaskKind.mainline));
    }

    final source = merged.take(8).toList();
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    return source
        .asMap()
        .entries
        .map(
          (entry) => _EditableTaskDraft(
            id: '${timestamp}_${entry.key}',
            title: entry.value.title,
            kind: entry.value.kind,
            selected: true,
          ),
        )
        .toList();
  }

  List<String> _splitRawTasks(String rawText) {
    final text = rawText.replaceAll('\r\n', '\n').trim();
    if (text.isEmpty) return const <String>[];

    final byStepLabel = RegExp(
      r'(?:第\s*[一二三四五六七八九十0-9]+\s*[步项件]?[\s:：、.)）]?)\s*([^，,。；;\n]+)',
      caseSensitive: false,
    )
        .allMatches(text)
        .map((match) => _normalizeTitle(match.group(1) ?? ''))
        .where((item) => item.isNotEmpty)
        .toList();
    if (byStepLabel.length >= 2) return byStepLabel.take(8).toList();

    final byNumberedLine = RegExp(
      r'(?:^|[\n。；;])\s*(?:[0-9]+[、.)）]|[一二三四五六七八九十]+[、.)）])\s*([^\n。；;]+)',
      multiLine: true,
      caseSensitive: false,
    )
        .allMatches(text)
        .map((match) => _normalizeTitle(match.group(1) ?? ''))
        .where((item) => item.isNotEmpty)
        .toList();
    if (byNumberedLine.length >= 2) return byNumberedLine.take(8).toList();

    final chunks = text
        .split(
          RegExp(
            r'(?:\r?\n+|[，,、。；;]|然后|接着|再做|再去|并且|并|以及|同时|最后|其次|and then|then|and)',
            caseSensitive: false,
          ),
        )
        .map(_normalizeTitle)
        .where((item) => item.isNotEmpty)
        .toList();
    if (chunks.length >= 2) return chunks.take(8).toList();

    final single = _normalizeTitle(text);
    if (single.isEmpty) return const <String>[];
    return <String>[single];
  }

  String _normalizeTitle(String raw) {
    var compact = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (compact.isEmpty) return '';

    compact = compact
        .replaceAll(RegExp(r'^[\-\*\u2022\(\[【「]+'), '')
        .replaceAll(RegExp(r'[\)\]】」]+$'), '')
        .trim();

    compact = compact.replaceFirst(
      RegExp(r'^(我要|我想|我需要|帮我|请你|麻烦你|然后|接着|再|先|先把|先去|今天|现在)\s*'),
      '',
    );

    compact = compact
        .replaceFirst(RegExp(r'^(把|将)\s*'), '')
        .replaceAll(RegExp(r'[，,。；;：:]+$'), '')
        .trim();

    if (compact.length <= 64) return compact;
    return compact.substring(0, 64).trim();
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
                Text('点击开始，再点一次结束', style: TextStyle(color: AppTokens.inkMuted, fontSize: 18)),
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
          BoxShadow(
            color: AppTokens.accentIndigo.withValues(alpha: 0.33),
            blurRadius: 50,
          ),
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
    final transcript = service.isListening ? service.currentText.trim() : service.lastFinalText.trim();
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
            maxLines: 3,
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
                  label: Text(isAnalyzingTasks ? '分析中…' : '加入任务'),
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

class _TaskConfirmDialog extends StatefulWidget {
  const _TaskConfirmDialog({required this.initialDrafts});

  final List<_EditableTaskDraft> initialDrafts;

  @override
  State<_TaskConfirmDialog> createState() => _TaskConfirmDialogState();
}

class _TaskConfirmDialogState extends State<_TaskConfirmDialog> {
  late List<_EditableTaskDraft> _drafts;

  @override
  void initState() {
    super.initState();
    _drafts = widget.initialDrafts;
  }

  @override
  Widget build(BuildContext context) {
    final selectedCount = _drafts.where((d) => d.selected && d.title.trim().isNotEmpty).length;

    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Center(
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 150),
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    width: MediaQuery.sizeOf(context).width * 0.92,
                    height: MediaQuery.sizeOf(context).height * 0.72,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white.withValues(alpha: 0.78),
                          Colors.white.withValues(alpha: 0.68),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.70)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 24,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        const Text(
                          '确认并编辑任务',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '可逐条编辑、勾选或删除。建议把任务改成短句动作词，识别精度会更高。',
                          style: TextStyle(color: Colors.black.withValues(alpha: 0.62)),
                        ),
                        const SizedBox(height: 12),
                        Expanded(
                          child: ListView.separated(
                            itemCount: _drafts.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final draft = _drafts[index];
                              return Container(
                                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.72),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.86)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Checkbox(
                                          value: draft.selected,
                                          onChanged: (value) {
                                            setState(() {
                                              _drafts[index] = draft.copyWith(selected: value ?? false);
                                            });
                                          },
                                        ),
                                        _kindChip(draft.kind),
                                        const Spacer(),
                                        IconButton(
                                          onPressed: _drafts.length <= 1
                                              ? null
                                              : () {
                                                  setState(() => _drafts.removeAt(index));
                                                },
                                          icon: const Icon(Icons.delete_outline),
                                        ),
                                      ],
                                    ),
                                    TextFormField(
                                      key: ValueKey(draft.id),
                                      initialValue: draft.title,
                                      minLines: 2,
                                      maxLines: 4,
                                      onChanged: (value) {
                                        _drafts[index] = draft.copyWith(title: value);
                                      },
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        hintText: '任务标题（可编辑）',
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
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
                                onPressed: selectedCount == 0 ? null : () => Navigator.of(context).pop(_drafts),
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
            ),
          ),
        ),
      ),
    );
  }

  Widget _kindChip(TaskKind kind) {
    late final IconData icon;
    late final String label;
    switch (kind) {
      case TaskKind.mainline:
        icon = Icons.flag;
        label = '主线';
        break;
      case TaskKind.bait:
        icon = Icons.bolt;
        label = '诱饵';
        break;
      case TaskKind.recovery:
        icon = Icons.self_improvement;
        label = '恢复';
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: Colors.white.withValues(alpha: 0.72),
        border: Border.all(color: Colors.white.withValues(alpha: 0.88)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppTokens.inkMuted),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontSize: 12, color: AppTokens.inkMuted)),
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
