import '../chat/models/message.dart';
import 'models/task.dart';

/// 任务提取引擎
///
/// 策略（MVP）：规则匹配 AI 回复中的行动建议
/// - 识别"下一步"、"试试"、"可以…"、"先…"等中文行动短语
/// - 每次最多提取 3 条，避免 overload
/// - 不对用户消息提取（减少压迫感，只从 AI 建议里拿）
class TaskExtractionEngine {
  const TaskExtractionEngine();

  static const _maxSuggestions = 3;

  // 触发提取的关键词模式（从 AI 回复里找行动建议）
  static final _actionPatterns = [
    RegExp(r'(?:先|首先|第一步)[：:，,]?\s*(.{4,30})[。？！\n]'),
    RegExp(r'(?:试试|可以试着|不如试试)[：:，,]?\s*(.{4,30})[。？！\n]'),
    RegExp(r'(?:下一步|接下来)[：:，,]?\s*(.{4,30})[。？！\n]'),
    RegExp(r'(?:要不|不如|我们)[：:，,]?\s*(.{4,30})[？。！\n]'),
    RegExp(r'[\*\-•]\s*(.{4,30})[。？！\n$]', multiLine: true),
    RegExp(r'(?:\d+[.、])\s*(.{4,30})[。？！\n]'),
  ];

  /// 从最新一条 AI 回复中提取任务建议
  /// 只取最后一条 AI 消息，避免重复提取历史
  List<String> extractFromLatestAiReply(List<ChatMessage> messages) {
    final aiMessages = messages
        .where((m) => m.role == ChatRole.ai)
        .toList();
    if (aiMessages.isEmpty) return const [];

    final latest = aiMessages.last.text;
    return _extractFromText(latest);
  }

  List<String> _extractFromText(String text) {
    final results = <String>{};

    for (final pattern in _actionPatterns) {
      for (final match in pattern.allMatches(text)) {
        final captured = match.group(1)?.trim();
        if (captured != null && captured.length >= 4) {
          // 清理：去掉末尾标点
          final cleaned = captured.replaceAll(RegExp(r'[。？！,.!?]+$'), '').trim();
          if (cleaned.isNotEmpty) results.add(cleaned);
        }
        if (results.length >= _maxSuggestions) break;
      }
      if (results.length >= _maxSuggestions) break;
    }

    return results.take(_maxSuggestions).toList();
  }

  /// 兼容旧接口（保留骨架签名）
  List<TaskItem> suggestTasksFromMessages(List<ChatMessage> messages) {
    final titles = extractFromLatestAiReply(messages);
    return titles
        .map(
          (t) => TaskItem(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            title: t,
            createdAt: DateTime.now(),
          ),
        )
        .toList();
  }
}
