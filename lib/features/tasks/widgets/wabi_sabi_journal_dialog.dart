import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../app/theme/app_tokens.dart';
import '../models/task.dart';

class WabiSabiJournalDialog extends StatelessWidget {
  const WabiSabiJournalDialog({super.key, required this.doneTasks});

  final List<TaskItem> doneTasks;

  // Traditional Chinese number mappings for high-end Wabi-Sabi typography
  static const _chineseNumbers = [
    '〇',
    '一',
    '二',
    '三',
    '四',
    '五',
    '六',
    '七',
    '八',
    '九',
  ];
  static const _chineseMonths = [
    '一月',
    '二月',
    '三月',
    '四月',
    '五月',
    '六月',
    '七月',
    '八月',
    '九月',
    '十月',
    '十一月',
    '十二月',
  ];

  String _formatToTraditionalChineseDate(DateTime date) {
    final yearStr = date.year.toString();
    final yearChinese = yearStr.split('').map((char) {
      final val = int.tryParse(char);
      return val != null ? _chineseNumbers[val] : char;
    }).join();

    final monthChinese = _chineseMonths[date.month - 1];

    final day = date.day;
    String dayChinese;
    if (day <= 10) {
      dayChinese = '初${_chineseNumbers[day]}';
      if (day == 10) dayChinese = '初十';
    } else if (day < 20) {
      dayChinese = '十${_chineseNumbers[day % 10]}';
    } else if (day == 20) {
      dayChinese = '二十';
    } else if (day < 30) {
      dayChinese = '二十${_chineseNumbers[day % 10]}';
    } else if (day == 30) {
      dayChinese = '三十';
    } else {
      dayChinese = '三十一';
    }

    return '$yearChinese年 · $monthChinese · $dayChinese';
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = _formatToTraditionalChineseDate(DateTime.now());
    final count = doneTasks.length;

    // Build the formatted markdown-style journal for clipboard copy
    final copyBuffer = StringBuffer()
      ..writeln('【听风写意 · 静心叙事】')
      ..writeln(dateStr)
      ..writeln('---')
      ..writeln('今日尘埃落定，完成了 $count 件事：');
    for (var i = 0; i < doneTasks.length; i++) {
      copyBuffer.writeln('${i + 1}. ${doneTasks[i].title}');
    }
    copyBuffer
      ..writeln('---')
      ..writeln('今日风止沙静，你安稳完成了这 $count 件事。继续保持对当下的觉察。');

    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Container(
              width: MediaQuery.sizeOf(context).width * 0.88,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFFFBF9F5), // Soothing warm paper cream
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTokens.ink, width: 1.2),
              ),
              child: Stack(
                children: [
                  // Organic background sand waves
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(painter: _SandJournalPainter()),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header tagline
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            '听风写意 · 静心叙事',
                            style: TextStyle(
                              fontFamily: 'Noto Serif SC',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.0,
                              color: AppTokens.inkMuted,
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              Navigator.of(context).pop();
                            },
                            icon: const Icon(Icons.close, size: 16),
                            color: AppTokens.inkMuted,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        dateStr,
                        style: const TextStyle(
                          fontFamily: 'Noto Serif SC',
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTokens.ink,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        height: 0.8,
                        color: AppTokens.ink.withValues(alpha: 0.8),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        '今日小成：',
                        style: TextStyle(
                          fontFamily: 'Noto Serif SC',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTokens.inkMuted,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Done Tasks list
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          physics: const BouncingScrollPhysics(),
                          itemCount: doneTasks.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Custom hollow circle bullet
                                Container(
                                  margin: const EdgeInsets.only(top: 6),
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppTokens.ink,
                                      width: 1.0,
                                    ),
                                    color: Colors.transparent,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    doneTasks[index].title,
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                      height: 1.45,
                                      color: AppTokens.ink,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        height: 0.8,
                        color: AppTokens.ink.withValues(alpha: 0.8),
                      ),
                      const SizedBox(height: 12),
                      // Encouraging mindfulness reflection
                      Text(
                        '今日风止沙静，你沉稳完成了这 $count 件事。\n静水流深，继续保持对当下的觉察。',
                        style: const TextStyle(
                          fontFamily: 'Noto Serif SC',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.6,
                          color: AppTokens.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Actions row
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                HapticFeedback.mediumImpact();
                                await Clipboard.setData(
                                  ClipboardData(text: copyBuffer.toString()),
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('已复制今日静心日记！')),
                                  );
                                }
                              },
                              icon: const Icon(
                                Icons.copy,
                                size: 14,
                                color: AppTokens.ink,
                              ),
                              label: const Text(
                                '复制静心文本',
                                style: TextStyle(
                                  color: AppTokens.ink,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                side: const BorderSide(
                                  color: AppTokens.ink,
                                  width: 1.0,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SandJournalPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppTokens.ink
          .withValues(alpha: 0.035) // Low stimulation off-black sand sweep
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final path = Path();
    // Render 5 parallel raked sand sweeps centered on bottom-right
    for (int y = 0; y < 5; y++) {
      final startY = size.height * 0.72 + y * 8.0;
      path.moveTo(0, startY);
      for (double x = 0; x <= size.width; x += 10) {
        final sinWave = math.sin((x / size.width) * 4 * math.pi) * 4.0;
        path.lineTo(x, startY + sinWave);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SandJournalPainter oldDelegate) => false;
}
