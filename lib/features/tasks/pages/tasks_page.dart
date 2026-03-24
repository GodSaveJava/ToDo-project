import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_tokens.dart';
import '../task_controller.dart';
import '../task_providers.dart';
import '../models/task.dart';

class TasksPage extends ConsumerWidget {
  const TasksPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(taskControllerProvider);
    final pending = ctrl.tasks.where((t) => !t.isDone).toList();
    final done = ctrl.tasks.where((t) => t.isDone).toList();

    return Scaffold(
      backgroundColor: AppTokens.bg0,
      appBar: AppBar(
        backgroundColor: AppTokens.bg1,
        title: const Text('任务清单', style: TextStyle(color: Colors.white, fontSize: 18)),
        elevation: 0,
      ),
      body: ctrl.tasks.isEmpty
          ? const _EmptyState()
          : ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              children: [
                if (pending.isNotEmpty) ..._buildSection('待完成', pending, ctrl, ref),
                if (done.isNotEmpty) ..._buildSection('已完成 ✓', done, ctrl, ref),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppTokens.accentIndigo,
        child: const Icon(Icons.add, color: Colors.white),
        onPressed: () => _showAddDialog(context, ref),
      ),
    );
  }

  List<Widget> _buildSection(String title, List<TaskItem> tasks, TaskController ctrl, WidgetRef ref) {
    return [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(title, style: const TextStyle(color: Colors.white54, fontSize: 13, fontWeight: FontWeight.w600)),
      ),
      ...tasks.map((t) => _TaskTile(task: t, ctrl: ctrl)),
    ];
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
            hintText: '任务名称',
            hintStyle: TextStyle(color: Colors.white.withOpacity(0.4)),
            enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: AppTokens.accentIndigo)),
            focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: AppTokens.accentBlue)),
          ),
          onSubmitted: (v) {
            if (v.trim().isNotEmpty) ref.read(taskControllerProvider).addTask(v.trim());
            Navigator.pop(ctx);
          },
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消', style: TextStyle(color: Colors.white54))),
          TextButton(
            onPressed: () {
              if (textCtrl.text.trim().isNotEmpty) ref.read(taskControllerProvider).addTask(textCtrl.text.trim());
              Navigator.pop(ctx);
            },
            child: const Text('添加', style: TextStyle(color: AppTokens.accentBlue)),
          ),
        ],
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
        color: AppTokens.bg1,
        borderRadius: BorderRadius.circular(AppTokens.rCard),
      ),
      child: ListTile(
        leading: GestureDetector(
          onTap: () => ctrl.markDone(task.id),
          child: AnimatedContainer(
            duration: AppTokens.dFast,
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: task.isDone ? AppTokens.primaryGradient : null,
              border: task.isDone ? null : Border.all(color: AppTokens.accentIndigo, width: 2),
            ),
            child: task.isDone ? const Icon(Icons.check, color: Colors.white, size: 14) : null,
          ),
        ),
        title: Text(
          task.title,
          style: TextStyle(
            color: task.isDone ? Colors.white38 : Colors.white,
            decoration: task.isDone ? TextDecoration.lineThrough : null,
            fontSize: 15,
          ),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.close, color: Colors.white24, size: 18),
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
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('📋', style: TextStyle(fontSize: 48)),
          SizedBox(height: 16),
          Text('还没有任务', style: TextStyle(color: Colors.white54, fontSize: 16)),
          SizedBox(height: 8),
          Text('和 AI 聊聊，或者点 + 手动添加', style: TextStyle(color: Colors.white38, fontSize: 13)),
        ],
      ),
    );
  }
}
