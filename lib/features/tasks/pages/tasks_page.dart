import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_tokens.dart';
import '../models/task.dart';
import '../task_controller.dart';
import '../task_providers.dart';
import '../widgets/wabi_sabi_journal_dialog.dart';

class TasksPage extends ConsumerWidget {
  const TasksPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(taskControllerProvider);
    final pending = ctrl.tasks.where((task) => !task.isDone).toList();
    final done = ctrl.tasks.where((task) => task.isDone).toList();
    final doneToday = ctrl.todayDoneTasks;
    final summary = ctrl.todayDoneSummary;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(onAdd: () => _showAddDialog(context, ref)),
            const SizedBox(height: 12),
            _ProgressCard(total: 3, done: doneToday.length),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  const _SectionTitle('当前任务'),
                  if (pending.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 24,
                        horizontal: 16,
                      ),
                      decoration: BoxDecoration(
                        color: AppTokens.bg2,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTokens.ink.withValues(alpha: 0.15),
                          width: 0.8,
                        ),
                      ),
                      child: const Center(
                        child: Text(
                          '心无杂念，当下无事。',
                          style: TextStyle(
                            fontFamily: 'Noto Serif SC',
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: AppTokens.inkMuted,
                          ),
                        ),
                      ),
                    )
                  else
                    ...pending.map((task) => _TaskRow(task: task, ctrl: ctrl)),
                  if (done.isNotEmpty) ...[
                    const _SectionTitle('已完成'),
                    ...done
                        .take(6)
                        .map((task) => _TaskRow(task: task, ctrl: ctrl)),
                  ],
                  const SizedBox(height: 16),
                  if (summary.isNotEmpty) ...[
                    _DoneSummaryCard(summary: summary, doneTasks: doneToday),
                    const SizedBox(height: 12),
                  ],
                  _RewardCard(done: doneToday.length, total: 3),
                  if (ctrl.streakMilestone > 0) ...[
                    const SizedBox(height: 12),
                    _StreakCard(milestone: ctrl.streakMilestone),
                  ],
                  const SizedBox(height: 24),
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
        backgroundColor: AppTokens.bg2,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppTokens.ink, width: 1.0),
        ),
        title: const Text(
          '新增任务',
          style: TextStyle(
            fontFamily: 'Noto Serif SC',
            fontWeight: FontWeight.w700,
            color: AppTokens.ink,
          ),
        ),
        content: TextField(
          controller: textCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '输入任务内容...',
            hintStyle: TextStyle(color: AppTokens.inkMuted),
            border: UnderlineInputBorder(
              borderSide: BorderSide(color: AppTokens.ink, width: 1.0),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: AppTokens.ink, width: 1.5),
            ),
          ),
          style: const TextStyle(
            color: AppTokens.ink,
            fontWeight: FontWeight.w500,
          ),
          onSubmitted: (_) => _submitTask(ctx, ref, textCtrl),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              '取消',
              style: TextStyle(
                color: AppTokens.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => _submitTask(ctx, ref, textCtrl),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTokens.ink,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
                side: const BorderSide(color: AppTokens.ink),
              ),
            ),
            child: const Text(
              '添加',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submitTask(
    BuildContext context,
    WidgetRef ref,
    TextEditingController ctrl,
  ) async {
    final title = ctrl.text.trim();
    if (title.isNotEmpty) {
      await ref.read(taskControllerProvider).addTask(title);
    }
    if (context.mounted) {
      Navigator.pop(context);
    }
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
          const _WabiSquareIcon(icon: Icons.menu),
          const Expanded(
            child: Column(
              children: [
                Text(
                  '我的任务',
                  style: TextStyle(
                    fontFamily: 'Noto Serif SC',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.0,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  '专注当下 · 简而归一',
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 1.5,
                    color: AppTokens.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          InkWell(
            onTap: onAdd,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppTokens.ink,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTokens.ink, width: 1.0),
              ),
              child: const Icon(Icons.add, color: Colors.white, size: 20),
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
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTokens.bg2,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTokens.ink, width: 1.0),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 72,
              height: 72,
              child: CustomPaint(
                painter: _RingPainter(progress: ratio),
                child: Center(
                  child: Text(
                    '$percent%',
                    style: const TextStyle(
                      fontFamily: 'Noto Serif SC',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTokens.ink,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '今日进程',
                    style: TextStyle(
                      fontFamily: 'Noto Serif SC',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTokens.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$done/$total 今日小成',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppTokens.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskRow extends StatefulWidget {
  const _TaskRow({required this.task, required this.ctrl});
  final TaskItem task;
  final TaskController ctrl;

  @override
  State<_TaskRow> createState() => _TaskRowState();
}

class _TaskRowState extends State<_TaskRow> with TickerProviderStateMixin {
  late AnimationController _animController;
  late AnimationController _rippleController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: AppTokens.dFast,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.9).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );

    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    _rippleController.dispose();
    super.dispose();
  }

  Future<void> _handleTap() async {
    HapticFeedback.mediumImpact();
    if (widget.task.isDone) {
      await widget.ctrl.undoDone(widget.task.id);
      return;
    }
    _rippleController.forward(from: 0.0);
    // Elegant springy haptic-like animation on checking
    await _animController.forward();
    await _animController.reverse();
    if (!mounted) return;
    await widget.ctrl.markDone(widget.task.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('已完成：${widget.task.title}'),
        action: SnackBarAction(
          label: '撤销',
          onPressed: () {
            widget.ctrl.undoDone(widget.task.id);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppTokens.bg2,
                  border: Border.all(
                    color: AppTokens.ink.withValues(
                      alpha: widget.task.isDone ? 0.15 : 0.4,
                    ),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: _handleTap,
                      child: AnimatedContainer(
                        duration: AppTokens.dFast,
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color:
                              widget.task.isDone ? AppTokens.ink : Colors.white,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: AppTokens.ink, width: 1.0),
                        ),
                        child: widget.task.isDone
                            ? const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 14,
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.task.title,
                            style: TextStyle(
                              color: widget.task.isDone
                                  ? AppTokens.inkMuted
                                  : AppTokens.ink,
                              fontSize: 15,
                              fontWeight: widget.task.isDone
                                  ? FontWeight.w400
                                  : FontWeight.w600,
                              decoration: widget.task.isDone
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _TaskKindPill(kind: widget.task.kind),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () async {
                        HapticFeedback.lightImpact();
                        await widget.ctrl.removeTask(widget.task.id);
                      },
                      icon: const Icon(
                        Icons.close,
                        size: 16,
                        color: AppTokens.inkMuted,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _rippleController,
                    builder: (context, child) {
                      return CustomPaint(
                        painter: _DoneRipplePainter(
                          progress: _rippleController.value,
                          isDone: widget.task.isDone,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DoneRipplePainter extends CustomPainter {
  _DoneRipplePainter({required this.progress, required this.isDone});

  final double progress;
  final bool isDone;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress == 0.0 || progress == 1.0 || !isDone) return;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Checkbox center is approximately at x: 25.0, y: 23.0 in the container coordinate system
    const center = Offset(25, 23);

    // Wave expands outwards
    final maxRadius = size.width;
    final radius = 10.0 + progress * (maxRadius - 10.0);

    // Exponential opacity decay: e^(-4.5 * progress)
    final decay = math.exp(-4.5 * progress);
    final alpha = (decay * 0.22).clamp(0.0, 1.0);

    if (alpha > 0.0) {
      paint
        ..color = AppTokens.ink.withValues(alpha: alpha)
        ..strokeWidth = 1.0;

      // Draw a single organic perturbation wave centered at the checkbox
      final path = Path();
      const int segments = 60;
      for (int i = 0; i <= segments; i++) {
        final theta = (i * 2 * math.pi) / segments;
        final wave = math.sin(theta * 6) * 1.2 + math.cos(theta * 3) * 0.5;
        final r = radius + wave;
        final x = center.dx + r * math.cos(theta);
        final y = center.dy + r * math.sin(theta);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DoneRipplePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.isDone != isDone;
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

class _DoneSummaryCard extends StatelessWidget {
  const _DoneSummaryCard({required this.summary, required this.doneTasks});

  final String summary;
  final List<TaskItem> doneTasks;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTokens.bg2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTokens.ink, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Done 日总结',
            style: TextStyle(
              fontFamily: 'Noto Serif SC',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppTokens.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            summary,
            style: const TextStyle(
              fontSize: 13,
              color: AppTokens.inkMuted,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  showDialog(
                    context: context,
                    builder: (_) => WabiSabiJournalDialog(doneTasks: doneTasks),
                  );
                },
                icon: const Icon(
                  Icons.palette_outlined,
                  size: 14,
                  color: AppTokens.ink,
                ),
                label: const Text(
                  '静心卡片',
                  style: TextStyle(
                    color: AppTokens.ink,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                    side: const BorderSide(color: AppTokens.ink, width: 0.8),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: () async {
                  HapticFeedback.lightImpact();
                  await Clipboard.setData(ClipboardData(text: summary));
                  if (context.mounted) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(const SnackBar(content: Text('已复制日总结')));
                  }
                },
                icon: const Icon(Icons.copy, size: 14, color: AppTokens.ink),
                label: const Text(
                  '复制',
                  style: TextStyle(
                    color: AppTokens.ink,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                    side: const BorderSide(color: AppTokens.ink, width: 0.8),
                  ),
                ),
              ),
            ],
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
        color: AppTokens.bg2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTokens.ink, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.card_giftcard, color: AppTokens.ink, size: 18),
              const SizedBox(width: 8),
              Text(
                done >= 3 ? '达成今日小成，奖励触发！' : '完成3个任务以触发奖励',
                style: const TextStyle(
                  fontFamily: 'Noto Serif SC',
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: AppTokens.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              minHeight: 8,
              value: progress.clamp(0.0, 1.0),
              backgroundColor: AppTokens.bg0,
              color: AppTokens.ink,
            ),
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
        color: AppTokens.bg2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTokens.ink, width: 1.0),
      ),
      child: Row(
        children: [
          const Icon(Icons.star_border, color: AppTokens.ink, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '连续成就已达 $milestone 步，静水流深，继续保持。',
              style: const TextStyle(
                fontFamily: 'Noto Serif SC',
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: AppTokens.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WabiSquareIcon extends StatelessWidget {
  const _WabiSquareIcon({required this.icon});

  final IconData icon;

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
      child: Icon(icon, color: AppTokens.ink, size: 20),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 14),
      child: Text(
        title,
        style: const TextStyle(
          fontFamily: 'Noto Serif SC',
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: AppTokens.inkMuted,
          letterSpacing: 1.0,
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 6.0;
    final center = size.center(Offset.zero);
    final radius = (size.width - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square
      ..strokeWidth = stroke
      ..color = AppTokens.bg0;
    canvas.drawArc(rect, 0, 2 * math.pi, false, bg);

    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square
      ..strokeWidth = stroke
      ..color = AppTokens.ink;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      fg,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
