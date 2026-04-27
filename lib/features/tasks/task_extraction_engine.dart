import '../chat/models/message.dart';
import 'models/task.dart';

/// Extract concise task titles from latest AI reply.
class TaskExtractionEngine {
  const TaskExtractionEngine();

  static const int _maxSuggestions = 3;

  // Chinese keywords via unicode escapes to avoid source-encoding issues.
  static const String _stepWord = '\u6b65'; // "步"
  static const String _di = '\u7b2c'; // "第"
  static const String _nextStep = '\u4e0b\u4e00\u6b65'; // "下一步"
  static const String _thenDo = '\u63a5\u4e0b\u6765'; // "接下来"
  static const String _firstDo = '\u9996\u5148'; // "首先"
  static const String _stepTitle = '\u6b65\u9aa4'; // "步骤"
  static const String _youCan = '\u4f60\u53ef\u4ee5'; // "你可以"
  static const String _weFirst = '\u6211\u4eec\u5148'; // "我们先"
  static const String _youFirst = '\u4f60\u5148'; // "你先"
  static const String _xian = '\u5148'; // "先"
  static const String _ranhou = '\u7136\u540e'; // "然后"
  static const String _jiezhe = '\u63a5\u7740'; // "接着"
  static const String _zuihou = '\u6700\u540e'; // "最后"
  static const String _jianyi = '\u5efa\u8bae\u4f60'; // "建议你"
  static const String _keyiXian = '\u53ef\u4ee5\u5148'; // "可以先"
  static const String _xianBa = '\u5148\u628a'; // "先把"
  static const String _xianJiang = '\u5148\u5c06'; // "先将"

  List<String> extractFromLatestAiReply(List<ChatMessage> messages) {
    final List<ChatMessage> aiMessages =
        messages.where((ChatMessage m) => m.role == ChatRole.ai).toList();
    if (aiMessages.isEmpty) return const <String>[];
    return _extractFromText(aiMessages.last.text);
  }

  List<String> _extractFromText(String text) {
    final Set<String> results = <String>{};

    void addCandidate(String? raw) {
      final String? normalized = _toTaskTitle(raw);
      if (normalized == null) return;
      results.add(normalized);
    }

    // 1) Step blocks: "第...步 ... 第...步 ..."
    final RegExp stepBlock = RegExp(
      '(?:$_di[\\u4e00-\\u5341\\d]+$_stepWord)\\s*[\\uFF1A:\\)]?\\s*([\\s\\S]*?)'
      '(?=(?:$_di[\\u4e00-\\u5341\\d]+$_stepWord\\s*[\\uFF1A:\\)]?)|\$)',
      multiLine: true,
    );
    for (final Match match in stepBlock.allMatches(text)) {
      addCandidate(match.group(1));
      if (results.length >= _maxSuggestions) {
        return results.take(_maxSuggestions).toList();
      }
    }

    final List<String> lines = text
        .split(RegExp(r'\r?\n'))
        .map((String s) => s.trim())
        .where((String s) => s.isNotEmpty)
        .toList();

    // 2) Numbered / bullet lines.
    for (final String line in lines) {
      final Match? numbered =
          RegExp(r'^\d+\s*[\.、\)\]）]\s*(.+)$').firstMatch(line);
      if (numbered != null) {
        addCandidate(numbered.group(1));
      }

      final Match? bullet =
          RegExp(r'^[\*\-•—–✅☑︎]+\s*(.+)$').firstMatch(line);
      if (bullet != null) {
        addCandidate(bullet.group(1));
      }

      if (results.length >= _maxSuggestions) {
        return results.take(_maxSuggestions).toList();
      }
    }

    // 3) Header-only + next line content.
    final RegExp headerOnly = RegExp(
      '^(?:$_nextStep|$_thenDo|$_xian|$_firstDo|$_di\\u4e00$_stepWord|$_stepTitle)\\s*[\\uFF1A:]?\\s*\$',
    );
    for (int index = 0; index < lines.length; index++) {
      final String line = lines[index];
      if (!headerOnly.hasMatch(line)) continue;
      final String? next = _nextNonEmpty(lines, start: index + 1);
      addCandidate(next);
      if (results.length >= _maxSuggestions) {
        return results.take(_maxSuggestions).toList();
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

  static String? _toTaskTitle(String? raw) {
    String value = (raw ?? '').trim();
    if (value.isEmpty) return null;

    value = value.replaceAll(RegExp(r'\s+'), ' ').trim();

    // Keep only first sentence-like chunk.
    value = value.split(RegExp('[\\n.!?;\\u3002\\uFF01\\uFF1F\\uFF1B]')).first;

    // Remove explanations in () / （）
    value = value
        .replaceAll(RegExp(r'\(.*?\)'), '')
        .replaceAll(RegExp('\uFF08.*?\uFF09'), '')
        .trim();

    // Remove soft prefixes.
    final RegExp softPrefix = RegExp(
      '^(?:$_youCan|$_weFirst|$_youFirst|$_xian|$_ranhou|$_jiezhe|$_zuihou|$_jianyi|$_keyiXian|$_xianBa|$_xianJiang)\\s*',
    );
    while (true) {
      final String next = value.replaceFirst(softPrefix, '');
      if (next == value) break;
      value = next.trim();
    }

    // Trim wrapping punctuation.
    value = value
        .replaceAll(RegExp(r'^[\-\*•\(\[\{,.:;]+'), '')
        .replaceAll(RegExp(r'[\-\*•\)\]\},.:;]+$'), '')
        .replaceAll(RegExp('^[\\uFF0C\\u3002\\uFF1A\\uFF1B]+'), '')
        .replaceAll(RegExp('[\\uFF0C\\u3002\\uFF1A\\uFF1B]+\$'), '')
        .trim();

    // If still long, keep first major clause.
    if (value.length > 26 && value.contains('\uFF0C')) {
      value = value.split('\uFF0C').first.trim();
    } else if (value.length > 26 && value.contains(',')) {
      value = value.split(',').first.trim();
    }

    if (value.length < 4) return null;
    if (value.length > 26) value = value.substring(0, 26).trim();
    return value;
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
