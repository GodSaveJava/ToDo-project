import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/app_tokens.dart';
import '../models/task.dart';

class EditableTaskDraft {
  const EditableTaskDraft({
    required this.id,
    required this.title,
    required this.kind,
    required this.selected,
  });

  final String id;
  final String title;
  final TaskKind kind;
  final bool selected;

  EditableTaskDraft copyWith({
    String? id,
    String? title,
    TaskKind? kind,
    bool? selected,
  }) {
    return EditableTaskDraft(
      id: id ?? this.id,
      title: title ?? this.title,
      kind: kind ?? this.kind,
      selected: selected ?? this.selected,
    );
  }
}

List<EditableTaskDraft> buildTaskDraftsFromSuggestions(
  List<TaskSuggestion> suggestions,
) {
  final merged = <TaskSuggestion>[];
  final seen = <String>{};
  final timestamp = DateTime.now().microsecondsSinceEpoch;

  for (final item in suggestions) {
    final title = normalizeTaskDraftTitle(item.title);
    if (title.isEmpty) continue;
    final key = _fingerprint(title);
    if (!seen.add(key)) continue;
    merged.add(TaskSuggestion(title: title, kind: item.kind));
    if (merged.length >= 8) break;
  }

  if (merged.isEmpty) {
    merged.add(
      const TaskSuggestion(title: '补充一个最小可执行动作', kind: TaskKind.mainline),
    );
  }

  return merged
      .take(8)
      .toList()
      .asMap()
      .entries
      .map(
        (entry) => EditableTaskDraft(
          id: '${timestamp}_${entry.key}',
          title: entry.value.title,
          kind: entry.value.kind,
          selected: true,
        ),
      )
      .toList();
}

String normalizeTaskDraftTitle(String raw) {
  var value = raw.replaceAll('\r\n', '\n').trim();
  if (value.isEmpty) return '';
  value = value.replaceAll(RegExp(r'\s+'), ' ').trim();
  value = value.replaceFirst(
    RegExp(
      r'^(我要|我想|我需要|帮我|请你|麻烦你|然后|接着|再|先|先把|先去|今天|现在)\s*',
      caseSensitive: false,
    ),
    '',
  );
  value = value.trim().replaceAll(RegExp(r'^[，。；;:：]+|[，。；;:：]+$'), '');
  if (value.length > 64) {
    value = value.substring(0, 64).trim();
  }
  return value;
}

String _fingerprint(String raw) {
  return raw
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), '')
      .replaceAll(RegExp(r'[^\w\u4e00-\u9fff]'), '');
}

class TaskDraftDialog extends StatefulWidget {
  const TaskDraftDialog({super.key, required this.initialDrafts});

  final List<EditableTaskDraft> initialDrafts;

  @override
  State<TaskDraftDialog> createState() => _TaskDraftDialogState();
}

class _TaskDraftDialogState extends State<TaskDraftDialog> {
  late List<EditableTaskDraft> _drafts;

  @override
  void initState() {
    super.initState();
    _drafts = List.from(widget.initialDrafts);
  }

  @override
  Widget build(BuildContext context) {
    final selectedCount =
        _drafts.where((d) => d.selected && d.title.trim().isNotEmpty).length;

    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Center(
          child: AnimatedPadding(
            duration: AppTokens.dFast,
            curve: AppTokens.curve,
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Container(
                width: MediaQuery.sizeOf(context).width * 0.92,
                height: MediaQuery.sizeOf(context).height * 0.72,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTokens.bg2,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTokens.ink, width: 1.0),
                ),
                child: Column(
                  children: [
                    const Text(
                      '确认并编辑任务',
                      style: TextStyle(
                        fontFamily: 'Noto Serif SC',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppTokens.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '可逐条编辑、勾选或删除。建议改成短句动作词。',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTokens.inkMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Expanded(
                      child: ListView.separated(
                        itemCount: _drafts.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final draft = _drafts[index];
                          return Container(
                            padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
                            decoration: BoxDecoration(
                              color: AppTokens.bg0,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: AppTokens.ink.withValues(alpha: 0.15),
                                width: 0.8,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    GestureDetector(
                                      onTap: () {
                                        HapticFeedback.lightImpact();
                                        setState(() {
                                          _drafts[index] = draft.copyWith(
                                            selected: !draft.selected,
                                          );
                                        });
                                      },
                                      child: AnimatedContainer(
                                        duration: AppTokens.dFast,
                                        width: 20,
                                        height: 20,
                                        decoration: BoxDecoration(
                                          color: draft.selected
                                              ? AppTokens.ink
                                              : Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                          border: Border.all(
                                            color: AppTokens.ink,
                                            width: 1.0,
                                          ),
                                        ),
                                        child: draft.selected
                                            ? const Icon(
                                                Icons.check,
                                                color: Colors.white,
                                                size: 12,
                                              )
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    _TaskKindChip(kind: draft.kind),
                                    const Spacer(),
                                    IconButton(
                                      onPressed: _drafts.length <= 1
                                          ? null
                                          : () {
                                              HapticFeedback.mediumImpact();
                                              setState(
                                                () => _drafts.removeAt(index),
                                              );
                                            },
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 18,
                                      ),
                                      color: AppTokens.inkMuted,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    border: Border.all(
                                      color: AppTokens.ink.withValues(
                                        alpha: 0.1,
                                      ),
                                      width: 0.8,
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: TextFormField(
                                    key: ValueKey(draft.id),
                                    initialValue: draft.title,
                                    minLines: 1,
                                    maxLines: 3,
                                    onChanged: (value) {
                                      _drafts[index] = draft.copyWith(
                                        title: value,
                                      );
                                    },
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      contentPadding: EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                    ),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppTokens.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _DialogButton(
                            text: '取消',
                            primary: false,
                            onTap: () => Navigator.of(context).pop(),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _DialogButton(
                            text: '加入任务 ($selectedCount)',
                            primary: true,
                            disabled: selectedCount == 0,
                            onTap: () {
                              HapticFeedback.heavyImpact();
                              Navigator.of(context).pop(_drafts);
                            },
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
    );
  }
}

class _TaskKindChip extends StatelessWidget {
  const _TaskKindChip({required this.kind});

  final TaskKind kind;

  @override
  Widget build(BuildContext context) {
    late final IconData icon;
    late final String label;
    switch (kind) {
      case TaskKind.mainline:
        icon = Icons.flag;
        label = '主线';
        break;
      case TaskKind.bait:
        icon = Icons.bolt;
        label = '启动';
        break;
      case TaskKind.recovery:
        icon = Icons.self_improvement;
        label = '恢复';
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        color: Colors.white,
        border: Border.all(color: AppTokens.ink, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: AppTokens.inkMuted),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              color: AppTokens.inkMuted,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _DialogButton extends StatelessWidget {
  const _DialogButton({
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
      onTap: disabled ? null : onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: disabled
              ? AppTokens.bg1
              : (primary ? AppTokens.ink : Colors.white),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: disabled
                ? AppTokens.ink.withValues(alpha: 0.15)
                : AppTokens.ink,
            width: 1.0,
          ),
        ),
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              color: disabled
                  ? AppTokens.inkMuted
                  : (primary ? Colors.white : AppTokens.ink),
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
