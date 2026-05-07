import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    final pending = ctrl.tasks.where((task) => !task.isDone).toList();
    final done = ctrl.tasks.where((task) => task.isDone).toList();
    final summary = ctrl.buildTodayDoneSummary();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(onAdd: () => _showAddDialog(context, ref)),
            const SizedBox(height: 12),
            _ProgressCard(total: ctrl.tasks.length, done: done.length),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  const _SectionTitle('当前任务'),
                  ...pending.map((task) => _TaskRow(task: task, ctrl: ctrl)),
                  if (done.isNotEmpty) const _SectionTitle('已完成'),
                  ...done.take(6).map((task) => _TaskRow(task: task, ctrl: ctrl)),
                  const SizedBox(height: 12),
                  _DoneSummaryCard(summary: summary),
                  const SizedBox(height: 12),
                  _RewardCard(done: done.length, total: ctrl.tasks.length),
                  if (ctrl.streakMilestone > 0) ...[
                    const SizedBox(height: 12),
                    _StreakCard(milestone: ctrl.streakMilestone),
                  ],
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddDialog(BuildContext context, WidgetRef ref) {
    final textCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('新增任务'),
        content: TextField(
          controller: textCtrl,
          decoration: const InputDecoration(hintText: '输入任务内容'),
          onSubmitted: (_) => _submitTask(ctx, ref, textCtrl),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(onPressed: () => _submitTask(ctx, ref, textCtrl), child: const Text('添加')),
        ],
      ),
    );
  }

  void _submitTask(BuildContext context, WidgetRef ref, TextEditingController ctrl) {
    final title = ctrl.text.trim();
    if (title.isNotEmpty) {
      ref.read(taskControllerProvider).addTask(title);
    }
    Navigator.pop(context);
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          const _CircleIcon(icon: Icons.menu),
          const Expanded(
            child: Column(
              children: [
                Text('我的任务', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700)),
                SizedBox(height: 4),
                Text('专注当下，完成更多', style: TextStyle(fontSize: 16, color: AppTokens.inkMuted)),
              ],
            ),
          ),
          InkWell(
            onTap: onAdd,
            borderRadius: BorderRadius.circular(999),
            child: Ink(
              width: 46,
              height: 46,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppTokens.primaryGradient),
              child: const Icon(Icons.add, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.total, required this.done});
  final int total;
  final int done;

  @override
  Widget build(BuildContext context) {
    final ratio = total == 0 ? 0.0 : (done / total);
    final percent = (ratio * 100).round();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: AppTokens.cardGradient,
              borderRadius: BorderRadius.circular(24),
              border: AppTokens.appBorder(0.33),
              boxShadow: const [AppTokens.cardShadow],
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 72,
                  height: 72,
                  child: CustomPaint(
                    painter: _RingPainter(progress: ratio),
                    child: Center(
                      child: Text('$percent%', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text('$done/$total 已完成', style: const TextStyle(fontSize: 16, color: AppTokens.inkMuted)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task, required this.ctrl});
  final TaskItem task;
  final TaskController ctrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(18),
        border: AppTokens.appBorder(0.33),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: () => ctrl.markDone(task.id),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: task.isDone ? AppTokens.primaryGradient : null,
                border: task.isDone ? null : Border.all(color: AppTokens.inkMuted),
              ),
              child: task.isDone ? const Icon(Icons.check, color: Colors.white, size: 14) : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  style: TextStyle(
                    color: AppTokens.ink,
                    fontSize: 16,
                    decoration: task.isDone ? TextDecoration.lineThrough : null,
                  ),
                ),
                const SizedBox(height: 4),
                _TaskKindPill(kind: task.kind),
              ],
            ),
          ),
          IconButton(
            onPressed: () => ctrl.removeTask(task.id),
            icon: const Icon(Icons.close, size: 16, color: AppTokens.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _TaskKindPill extends StatelessWidget {
  const _TaskKindPill({required this.kind});
  final TaskKind kind;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (kind) {
      TaskKind.mainline => ('主线', const Color(0xFF5B6EAE)),
      TaskKind.bait => ('诱饵', const Color(0xFF8F63BF)),
      TaskKind.recovery => ('恢复', const Color(0xFF3D9B7A)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
    );
  }
}

class _DoneSummaryCard extends StatelessWidget {
  const _DoneSummaryCard({required this.summary});
  final String summary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(18),
        border: AppTokens.appBorder(0.3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Done 日总结', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(summary, style: const TextStyle(fontSize: 13, color: AppTokens.inkMuted, height: 1.4)),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () async => Clipboard.setData(ClipboardData(text: summary)),
              icon: const Icon(Icons.copy, size: 14),
              label: const Text('复制'),
            ),
          ),
        ],
      ),
    );
  }
}

class _RewardCard extends StatelessWidget {
  const _RewardCard({required this.done, required this.total});
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final progress = total == 0 ? 0.0 : done / total;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFFFE3DB), Color(0xFFFFF0EC)]),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFFD0C3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.card_giftcard, color: Color(0xFFDD7F7F)),
              SizedBox(width: 8),
              Text('完成3个任务，获得奖励！', style: TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            minHeight: 8,
            value: progress,
            borderRadius: const BorderRadius.all(Radius.circular(999)),
            backgroundColor: Colors.white.withValues(alpha: 0.8),
            color: const Color(0xFFEE9393),
          ),
        ],
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.milestone});
  final int milestone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFFFECE9), Color(0xFFFFF5F2)]),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFFD8CF)),
      ),
      child: Text('连续成就已达 $milestone 步，继续保持。', style: const TextStyle(fontWeight: FontWeight.w600)),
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

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 6),
      child: Text(
        title,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppTokens.inkMuted),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 7.0;
    final center = size.center(Offset.zero);
    final radius = (size.width - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke
      ..color = const Color(0xFFE8DFEE);
    canvas.drawArc(rect, 0, 2 * math.pi, false, bg);

    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke
      ..shader = const LinearGradient(
        colors: [Color(0xFFCBAEEA), Color(0xFF8F63BF)],
      ).createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * progress.clamp(0.0, 1.0), false, fg);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) => oldDelegate.progress != progress;
}
