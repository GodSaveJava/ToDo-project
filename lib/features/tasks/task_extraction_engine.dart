import '../chat/models/message.dart';
import 'models/task.dart';

/// Extract concise task titles from the latest AI reply.
class TaskExtractionEngine {
  const TaskExtractionEngine();

  static const int _maxSuggestions = 3;

  static const String _wStep = '\u6b65'; // 步
  static const String _wDi = '\u7b2c'; // 第
  static const String _wNext = '\u4e0b\u4e00\u6b65'; // 下一步
  static const String _wThen = '\u63a5\u4e0b\u6765'; // 接下来
  static const String _wFirst = '\u9996\u5148'; // 首先
  static const String _wStepTitle = '\u6b65\u9aa4'; // 步骤
  static const String _wYouCan = '\u4f60\u53ef\u4ee5'; // 你可以
  static const String _wWeFirst = '\u6211\u4eec\u5148'; // 我们先
  static const String _wYouFirst = '\u4f60\u5148'; // 你先
  static const String _wXian = '\u5148'; // 先
  static const String _wThenDo = '\u7136\u540e'; // 然后
  static const String _wJiezhe = '\u63a5\u7740'; // 接着
  static const String _wLast = '\u6700\u540e'; // 最后
  static const String _wSuggest = '\u5efa\u8bae\u4f60'; // 建议你
  static const String _wCanFirst = '\u53ef\u4ee5\u5148'; // 可以先
  static const String _wXianBa = '\u5148\u628a'; // 先把
  static const String _wXianJiang = '\u5148\u5c06'; // 先将

  List<String> extractFromLatestAiReply(List<ChatMessage> messages) {
    final List<ChatMessage> aiMessages =
        messages.where((ChatMessage m) => m.role == ChatRole.ai).toList();
    if (aiMessages.isEmpty) return const <String>[];
    return _extractFromText(aiMessages.last.text);
  }

  List<String> _extractFromText(String text) {
    final Set<String> results = <String>{};
    final String normalizedText = _normalizeAiText(text);

    void addCandidate(String? raw) {
      final String? title = _toTaskTitle(raw);
      if (title == null) return;
      results.add(title);
    }

    // 1) Chinese step blocks: 第一步... 第二步... 第三步...
    final RegExp stepCn = RegExp(
      '(?:$_wDi[\\u4e00-\\u5341\\d]+$_wStep)\\s*[\\uFF1A:\\)]?\\s*([\\s\\S]*?)'
      '(?=(?:$_wDi[\\u4e00-\\u5341\\d]+$_wStep\\s*[\\uFF1A:\\)]?)|\$)',
      multiLine: true,
    );
    for (final Match match in stepCn.allMatches(normalizedText)) {
      addCandidate(match.group(1));
      if (results.length >= _maxSuggestions) {
        return results.take(_maxSuggestions).toList();
      }
    }

    // 2) English step blocks: Step 1 ... Step 2 ...
    final RegExp stepEn = RegExp(
      r'(?:step\s*\d+)\s*[:\)]?\s*([\s\S]*?)(?=(?:step\s*\d+\s*[:\)]?)|$)',
      caseSensitive: false,
      multiLine: true,
    );
    for (final Match match in stepEn.allMatches(normalizedText)) {
      addCandidate(match.group(1));
      if (results.length >= _maxSuggestions) {
        return results.take(_maxSuggestions).toList();
      }
    }

    final List<String> lines = normalizedText
        .split(RegExp(r'\r?\n'))
        .map((String s) => s.trim())
        .where((String s) => s.isNotEmpty)
        .toList();

    // 3) Numbered / bullet lines.
    for (final String line in lines) {
      final Match? numbered =
          RegExp(r'^\d+\s*[\.、\)\]）]\s*(.+)$').firstMatch(line);
      if (numbered != null) addCandidate(numbered.group(1));

      final Match? cnNumbered =
          RegExp(r'^[一二三四五六七八九十]+\s*[、.]\s*(.+)$').firstMatch(line);
      if (cnNumbered != null) addCandidate(cnNumbered.group(1));

      final Match? bullet =
          RegExp(r'^[\*\-•—–✅☑︎]+\s*(.+)$').firstMatch(line);
      if (bullet != null) addCandidate(bullet.group(1));

      if (results.length >= _maxSuggestions) {
        return results.take(_maxSuggestions).toList();
      }
    }

    // 4) Header-only line + next content line.
    final RegExp headerOnly = RegExp(
      '^(?:$_wNext|$_wThen|$_wXian|$_wFirst|$_wDi\\u4e00$_wStep|$_wStepTitle)\\s*[\\uFF1A:]?\\s*\$',
    );
    for (int i = 0; i < lines.length; i++) {
      if (!headerOnly.hasMatch(lines[i])) continue;
      final String? next = _nextNonEmpty(lines, start: i + 1);
      addCandidate(next);
      if (results.length >= _maxSuggestions) {
        return results.take(_maxSuggestions).toList();
      }
    }

    return results.take(_maxSuggestions).toList();
  }

  static String _normalizeAiText(String text) {
    return text
        .replaceAll('\r\n', '\n')
        .replaceAll('**', '')
        .replaceAll('__', '')
        .replaceAll('`', '')
        .replaceAllMapped(
          RegExp(r'^\s{0,3}#{1,6}\s*', multiLine: true),
          (_) => '',
        );
  }

  static String? _nextNonEmpty(List<String> lines, {required int start}) {
    for (int i = start; i < lines.length; i++) {
      final String value = lines[i].trim();
      if (value.isNotEmpty) return value;
    }
    return null;
  }

  static String? _toTaskTitle(String? raw) {
    String value = (raw ?? '').trim();
    if (value.isEmpty) return null;

    value = value.replaceAll(RegExp(r'\s+'), ' ').trim();

    // Keep first sentence chunk.
    value = value.split(RegExp('[\\n.!?;\\u3002\\uFF01\\uFF1F\\uFF1B]')).first;

    // Drop explanations in brackets.
    value = value
        .replaceAll(RegExp(r'\(.*?\)'), '')
        .replaceAll(RegExp('\uFF08.*?\uFF09'), '')
        .trim();

    // Remove soft prefixes repeatedly.
    final RegExp softPrefix = RegExp(
      '^(?:$_wYouCan|$_wWeFirst|$_wYouFirst|$_wXian|$_wThenDo|$_wJiezhe|$_wLast|$_wSuggest|$_wCanFirst|$_wXianBa|$_wXianJiang)\\s*',
    );
    while (true) {
      final String next = value.replaceFirst(softPrefix, '').trim();
      if (next == value) break;
      value = next;
    }

    value = value
        .replaceAll(RegExp(r'^[\-\*•\(\[\{,.:;]+'), '')
        .replaceAll(RegExp(r'[\-\*•\)\]\},.:;]+$'), '')
        .replaceAll(RegExp('^[\\uFF0C\\u3002\\uFF1A\\uFF1B]+'), '')
        .replaceAll(RegExp('[\\uFF0C\\u3002\\uFF1A\\uFF1B]+\$'), '')
        .trim();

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
