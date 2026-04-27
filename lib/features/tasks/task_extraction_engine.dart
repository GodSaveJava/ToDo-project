import '../chat/models/message.dart';
import 'models/task.dart';

/// Extract actionable task suggestions from the latest AI reply.
///
/// MVP rules:
/// - Extract up to 3 items to avoid overload.
/// - Only parse AI messages, never user messages.
class TaskExtractionEngine {
  const TaskExtractionEngine();

  static const int _maxSuggestions = 3;

  static final List<RegExp> _fallbackPatterns = <RegExp>[
    RegExp(r'(?:先|首先|第一步)[：:\s]*([^\n。！？]{4,48})'),
    RegExp(r'(?:试试|可以试着|不如试试)[：:\s]*([^\n。！？]{4,48})'),
    RegExp(r'(?:下一步|接下来)[：:\s]*([^\n。！？]{4,48})'),
    RegExp(r'(?:要不|不如|我们)[：:\s]*([^\n。！？]{4,48})'),
    RegExp(r'^[\*\-•—–✅☑︎\s]+\s*([^\n。！？]{4,48})', multiLine: true),
    RegExp(r'^\d+\s*[\.、\)\]）]\s*([^\n。！？]{4,48})', multiLine: true),
  ];

  List<String> extractFromLatestAiReply(List<ChatMessage> messages) {
    final List<ChatMessage> aiMessages = messages
        .where((ChatMessage m) => m.role == ChatRole.ai)
        .toList();
    if (aiMessages.isEmpty) return const <String>[];
    return _extractFromText(aiMessages.last.text);
  }

  List<String> _extractFromText(String text) {
    final Set<String> results = <String>{};
    final List<String> lines = text.split(RegExp(r'\r?\n'));

    for (int index = 0; index < lines.length; index++) {
      final String line = lines[index].trim();
      if (line.isEmpty) continue;

      final bool isHeaderOnly = RegExp(
        r'^(?:下一步|接下来|先|首先|第一步|第[一二三四五六七八九十\d]+步|步骤)\s*[:：]?\s*$',
      ).hasMatch(line);

      if (isHeaderOnly) {
        final String? next = _nextNonEmpty(lines, start: index + 1);
        final String? cleaned = _cleanSuggestion(next);
        if (cleaned != null) results.add(cleaned);
      }

      final Match? headerInline = RegExp(
        r'^(?:下一步|接下来|先|首先|第一步|第[一二三四五六七八九十\d]+步|步骤)\s*[:：]\s*(.+)$',
      ).firstMatch(line);
      if (headerInline != null) {
        final String? cleaned = _cleanSuggestion(headerInline.group(1));
        if (cleaned != null) results.add(cleaned);
      }

      final Match? bullet = RegExp(r'^[\*\-•—–✅☑︎\s]+\s*(.+)$').firstMatch(line);
      if (bullet != null) {
        final String? cleaned = _cleanSuggestion(bullet.group(1));
        if (cleaned != null) results.add(cleaned);
      }

      final Match? numbered =
          RegExp(r'^\d+\s*[\.、\)\]）]\s*(.+)$').firstMatch(line);
      if (numbered != null) {
        final String? cleaned = _cleanSuggestion(numbered.group(1));
        if (cleaned != null) results.add(cleaned);
      }

      if (results.length >= _maxSuggestions) {
        return results.take(_maxSuggestions).toList();
      }
    }

    if (results.length < _maxSuggestions) {
      for (final RegExp pattern in _fallbackPatterns) {
        for (final Match match in pattern.allMatches(text)) {
          final String? cleaned = _cleanSuggestion(match.group(1));
          if (cleaned != null) results.add(cleaned);
          if (results.length >= _maxSuggestions) {
            return results.take(_maxSuggestions).toList();
          }
        }
      }
    }

    return results.take(_maxSuggestions).toList();
  }

  static String? _nextNonEmpty(List<String> lines, {required int start}) {
    for (int index = start; index < lines.length; index++) {
      final String candidate = lines[index].trim();
      if (candidate.isNotEmpty) return candidate;
    }
    return null;
  }

  static String? _cleanSuggestion(String? raw) {
    final String value = (raw ?? '').trim();
    if (value.isEmpty) return null;

    final String cleaned = value
        .replaceAll(RegExp('^[\\"\\\'\\(\\[\\{]+'), '')
        .replaceAll(RegExp('[\\"\\\'\\)\\]\\}]+\$'), '')
        .replaceAll(RegExp(r'[。！？!?.；;，,\s]+$'), '')
        .trim();

    if (cleaned.length < 4) return null;
    if (cleaned.length > 48) return cleaned.substring(0, 48).trim();
    return cleaned;
  }

  List<TaskItem> suggestTasksFromMessages(List<ChatMessage> messages) {
    final List<String> titles = extractFromLatestAiReply(messages);
    return titles
        .map(
          (String title) => TaskItem(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            title: title,
            createdAt: DateTime.now(),
          ),
        )
        .toList();
  }
}
