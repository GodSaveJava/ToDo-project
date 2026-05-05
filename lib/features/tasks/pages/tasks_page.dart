import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_tokens.dart';
import '../models/task.dart';
import '../task_controller.dart';
import '../task_providers.dart';

class TasksPage extends ConsumerWidget {
  const TasksPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(taskControllerProvider);
    final pending = ctrl.tasks.where((t) => !t.isDone).toList();
    final done = ctrl.tasks.where((t) => t.isDone).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('任务清单'),
      ),
      body: ctrl.tasks.isEmpty
          ? const _EmptyState()
          : ListView(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
              children: [
                _SummaryCard(total: ctrl.tasks.length, done: done.length),
                const SizedBox(height: 12),
                if (pending.isNotEmpty) ...[
                  const _SectionTitle('待完成'),
                  ...pending.map((t) => _TaskTile(task: t, ctrl: ctrl)),
                  const SizedBox(height: 10),
                ],
                if (done.isNotEmpty) ...[
                  const _SectionTitle('已完成'),
                  ...done.map((t) => _TaskTile(task: t, ctrl: ctrl)),
                ],
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTokens.accentBlue,
        foregroundColor: AppTokens.bg0,
        icon: const Icon(Icons.add),
        label: const Text('新增任务'),
        onPressed: () => _showAddDialog(context, ref),
      ),
    );
  }

  void _showAddDialog(BuildContext context, WidgetRef ref) {
    final textCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTokens.bg1,
        title: const Text('新建任务', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: textCtrl,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: '输入任务标题',
            hintStyle: const TextStyle(color: Colors.white54),
            filled: true,
            fillColor: AppTokens.bg2,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
          onSubmitted: (v) {
            if (v.trim().isNotEmpty) ref.read(taskControllerProvider).addTask(v.trim());
            Navigator.pop(ctx);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTokens.accentIndigo,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              if (textCtrl.text.trim().isNotEmpty) {
                ref.read(taskControllerProvider).addTask(textCtrl.text.trim());
              }
              Navigator.pop(ctx);
            },
            child: const Text('添加'),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.total, required this.done});

  final int total;
  final int done;

  @override
  Widget build(BuildContext context) {
    final int pending = total - done;
    final double progress = total == 0 ? 0 : done / total;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1B2C47), Color(0xFF183359)],
        ),
        borderRadius: BorderRadius.circular(AppTokens.rCard),
        border: AppTokens.appBorder(0.15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '今天的进度',
            style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            '$done / $total 已完成，剩余 $pending 项',
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            borderRadius: const BorderRadius.all(Radius.circular(999)),
            backgroundColor: Colors.white.withValues(alpha: 0.16),
            color: AppTokens.accentMint,
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white70,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.task, required this.ctrl});
  final TaskItem task;
  final TaskController ctrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppTokens.bgCard.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(14),
        border: AppTokens.appBorder(0.14),
      ),
      child: ListTile(
        onTap: () => ctrl.markDone(task.id),
        leading: AnimatedContainer(
          duration: AppTokens.dFast,
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: task.isDone
                ? const LinearGradient(
                    colors: [AppTokens.accentBlue, AppTokens.accentMint],
                  )
                : null,
            border: task.isDone ? null : Border.all(color: AppTokens.accentBlue, width: 2),
          ),
          child: task.isDone ? const Icon(Icons.check, color: Colors.white, size: 14) : null,
        ),
        title: Text(
          task.title,
          style: TextStyle(
            color: task.isDone ? Colors.white54 : Colors.white,
            decoration: task.isDone ? TextDecoration.lineThrough : null,
            fontSize: 15,
          ),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.close, color: Colors.white38, size: 18),
          onPressed: () => ctrl.removeTask(task.id),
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
          color: AppTokens.bgCard.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(AppTokens.rLarge),
          border: AppTokens.appBorder(0.16),
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.task_alt, size: 42, color: AppTokens.accentMint),
            SizedBox(height: 14),
            Text(
              '先加一个最小任务开始吧',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 8),
            Text(
              '你可以点右下角新增，或在聊天里让 AI 帮你拆任务。',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}
