import '../chat/models/message.dart';
import 'models/task.dart';

/// Extract concise task titles from the latest AI reply.
class TaskExtractionEngine {
  const TaskExtractionEngine();

  // Allow richer plans than fixed "3 steps", while still keeping UI manageable.
  static const int _maxSuggestions = 8;

  static const String _wStep = '\u6b65';
  static const String _wDi = '\u7b2c';
  static const String _wNext = '\u4e0b\u4e00\u6b65';
  static const String _wThen = '\u63a5\u4e0b\u6765';
  static const String _wFirst = '\u9996\u5148';
  static const String _wStepTitle = '\u6b65\u9aa4';
  static const String _wYouCan = '\u4f60\u53ef\u4ee5';
  static const String _wWeFirst = '\u6211\u4eec\u5148';
  static const String _wYouFirst = '\u4f60\u5148';
  static const String _wXian = '\u5148';
  static const String _wThenDo = '\u7136\u540e';
  static const String _wJiezhe = '\u63a5\u7740';
  static const String _wLast = '\u6700\u540e';
  static const String _wSuggest = '\u5efa\u8bae\u4f60';
  static const String _wCanFirst = '\u53ef\u4ee5\u5148';
  static const String _wXianBa = '\u5148\u628a';
  static const String _wXianJiang = '\u5148\u5c06';

  List<String> extractFromLatestAiReply(List<ChatMessage> messages) {
    final List<ChatMessage> aiMessages =
        messages.where((ChatMessage m) => m.role == ChatRole.ai).toList();
    if (aiMessages.isEmpty) return const <String>[];
    return _extractFromText(aiMessages.last.text);
  }

  List<String> _extractFromText(String text) {
    final String normalizedText = _normalizeAiText(text);
    final List<String> ordered = <String>[];
    final Set<String> fingerprints = <String>{};

    void addCandidate(String? raw) {
      for (final String piece in _splitCandidate(raw)) {
        final String? title = _toTaskTitle(piece);
        if (title == null) continue;
        final String fingerprint = _fingerprint(title);
        if (fingerprint.isEmpty) continue;
        if (fingerprints.add(fingerprint)) {
          ordered.add(title);
          if (ordered.length >= _maxSuggestions) return;
        }
      }
    }

    // 1) Chinese step blocks: 第一步... 第二步...
    final RegExp stepCn = RegExp(
      '(?:$_wDi[\\u4e00-\\u5341\\d]+$_wStep)\\s*[\\uFF1A:\\)]?\\s*([\\s\\S]*?)'
      '(?=(?:$_wDi[\\u4e00-\\u5341\\d]+$_wStep\\s*[\\uFF1A:\\)]?)|\$)',
      multiLine: true,
    );
    for (final Match match in stepCn.allMatches(normalizedText)) {
      addCandidate(match.group(1));
      if (ordered.length >= _maxSuggestions) return ordered.take(_maxSuggestions).toList();
    }

    // 2) English step blocks: Step 1 ... Step 2 ...
    final RegExp stepEn = RegExp(
      r'(?:step\s*\d+)\s*[:\)]?\s*([\s\S]*?)(?=(?:step\s*\d+\s*[:\)]?)|$)',
      caseSensitive: false,
      multiLine: true,
    );
    for (final Match match in stepEn.allMatches(normalizedText)) {
      addCandidate(match.group(1));
      if (ordered.length >= _maxSuggestions) return ordered.take(_maxSuggestions).toList();
    }

    final List<String> lines = normalizedText
        .split(RegExp(r'\r?\n'))
        .map((String s) => s.trim())
        .where((String s) => s.isNotEmpty)
        .toList();

    // 3) Numbered / bullet lines.
    for (final String line in lines) {
      final Match? numbered = RegExp(r'^\d+\s*[\.、\)\]）]\s*(.+)$').firstMatch(line);
      if (numbered != null) addCandidate(numbered.group(1));

      final Match? cnNumbered = RegExp(r'^[一二三四五六七八九十]+\s*[、.．]\s*(.+)$').firstMatch(line);
      if (cnNumbered != null) addCandidate(cnNumbered.group(1));

      final Match? bullet = RegExp(r'^[\*\-\u2022\u2023\u25e6\u2043]+\s*(.+)$').firstMatch(line);
      if (bullet != null) addCandidate(bullet.group(1));

      if (ordered.length >= _maxSuggestions) return ordered.take(_maxSuggestions).toList();
    }

    // 4) Header-only line + next content line.
    final RegExp headerOnly = RegExp(
      '^(?:$_wNext|$_wThen|$_wXian|$_wFirst|$_wDi\\u4e00$_wStep|$_wStepTitle)\\s*[\\uFF1A:]?\\s*\$',
    );
    for (int i = 0; i < lines.length; i++) {
      if (!headerOnly.hasMatch(lines[i])) continue;
      final String? next = _nextNonEmpty(lines, start: i + 1);
      addCandidate(next);
      if (ordered.length >= _maxSuggestions) return ordered.take(_maxSuggestions).toList();
    }

    // 5) Fallback by clauses for one-paragraph AI replies.
    if (ordered.length < 2) {
      final List<String> clauses = normalizedText
          .split(RegExp('[\\n\\u3002\\uFF1B;]'))
          .map((String c) => c.trim())
          .where((String c) => c.isNotEmpty)
          .toList();
      for (final String clause in clauses) {
        addCandidate(clause);
        if (ordered.length >= _maxSuggestions) break;
      }
    }

    return ordered.take(_maxSuggestions).toList();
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

  static List<String> _splitCandidate(String? raw) {
    final String value = (raw ?? '').trim();
    if (value.isEmpty) return const <String>[];

    final List<String> parts = value
        .split(RegExp(
          '\\s*(?:'
          '\\u3001|,|\\uFF0C|'
          '\\u7136\\u540e|\\u5e76\\u4e14|\\u4e26\\u4e14|\\u518d|\\u540c\\u65f6|'
          'then|and then|and|next'
          ')\\s*',
          caseSensitive: false,
        ))
        .map((String s) => s.trim())
        .where((String s) => s.isNotEmpty)
        .toList();
    return parts.isEmpty ? <String>[value] : parts;
  }

  static String _fingerprint(String value) {
    return value
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), '')
        .replaceAll(RegExp(r'[^\w\u4e00-\u9fff]'), '');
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
        .replaceAll(RegExp(r'^[\-\*\u2022\(\[\{,.:;]+'), '')
        .replaceAll(RegExp(r'[\-\*\u2022\)\]\},.:;]+$'), '')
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

  List<TaskSuggestion> suggestTasksFromMessages(List<ChatMessage> messages) {
    final List<String> titles = extractFromLatestAiReply(messages);
    return _rankSuggestions(titles);
  }

  List<TaskSuggestion> _rankSuggestions(List<String> titles) {
    if (titles.isEmpty) return const <TaskSuggestion>[];

    final List<TaskSuggestion> results = <TaskSuggestion>[];
    results.add(TaskSuggestion(title: titles.first, kind: TaskKind.mainline));

    final List<String> rest = titles.skip(1).toList();
    int baitCount = 0;
    for (final String title in rest) {
      final normalized = title.toLowerCase();
      if (_isRecovery(normalized)) {
        results.add(TaskSuggestion(title: title, kind: TaskKind.recovery));
        continue;
      }
      if (baitCount < 2) {
        results.add(TaskSuggestion(title: title, kind: TaskKind.bait));
        baitCount++;
      } else {
        results.add(TaskSuggestion(title: title, kind: TaskKind.mainline));
      }
    }
    return results.take(_maxSuggestions).toList();
  }

  bool _isRecovery(String text) {
    const recoveryKeywords = <String>[
      '休息',
      '呼吸',
      '喝水',
      'reset',
      '恢复',
      '放松',
      'walk',
    ];
    return recoveryKeywords.any(text.contains);
  }
}
