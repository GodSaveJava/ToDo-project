import '../../core/network/exceptions.dart';
import '../../core/network/http_client.dart';
import '../../features/tasks/models/task.dart';

enum CoachingAction { joinPlan, makeLighter, wrongGoal, keepTalking }

enum CoachingStage {
  refineOnly,
  softRefineWithJoinAvailable,
  planReady,
}

class CoachingReply {
  const CoachingReply({
    required this.text,
    required this.receive,
    required this.goal,
    required this.question,
    this.panelHint = '',
    this.suggestions = const <TaskSuggestion>[],
    this.actions = const <CoachingAction>[],
  });

  final String text;
  final String receive;
  final String goal;
  final String question;
  final String panelHint;
  final List<TaskSuggestion> suggestions;
  final List<CoachingAction> actions;
}

class CoachingAnalyzeResult {
  const CoachingAnalyzeResult({
    this.ruleMessage,
    this.suggestions = const <TaskSuggestion>[],
    this.reply,
    this.actions = const <CoachingAction>[],
    this.stage,
    this.focusDomain = '',
    this.focusGoal = '',
    this.planLocked = false,
    this.panelHint = '',
  });

  final String? ruleMessage;
  final List<TaskSuggestion> suggestions;
  final CoachingReply? reply;
  final List<CoachingAction> actions;
  final CoachingStage? stage;
  final String focusDomain;
  final String focusGoal;
  final bool planLocked;
  final String panelHint;
}

class CoachingApi {
  CoachingApi({
    required this.http,
    required this.getAccessToken,
    this.refreshAccessToken,
  });

  final HttpClient http;
  final Future<String?> Function() getAccessToken;
  final Future<String?> Function()? refreshAccessToken;

  Future<CoachingAnalyzeResult?> analyze(
    String input, {
    bool planLocked = false,
    List<Map<String, String>> history = const [],
  }) async {
    final token = await getAccessToken();
    if (token == null || token.trim().isEmpty) return null;

    Future<Map<String, dynamic>> callOnce(String accessToken) {
      return http.postJson(
        '/v1/coaching/analyze',
        body: <String, dynamic>{
          'input': input,
          'planLocked': planLocked,
          if (history.isNotEmpty) 'history': history,
        },
        headers: <String, dynamic>{'Authorization': 'Bearer $accessToken'},
      );
    }

    Map<String, dynamic> json;
    try {
      json = await callOnce(token);
    } on ApiException catch (error) {
      if ((error.statusCode == 401 || error.statusCode == 403) &&
          refreshAccessToken != null) {
        final refreshed = await refreshAccessToken!.call();
        if (refreshed == null || refreshed.trim().isEmpty) return null;
        json = await callOnce(refreshed);
      } else {
        return null;
      }
    } catch (_) {
      return null;
    }

    final result = json['result'];
    if (result is! Map) return null;
    final parsedPlanLocked = result['planLocked'] == true;
    final parsedStage = _parseStage(result['stage']?.toString() ?? '');
    final parsedFocusDomain = result['focusDomain']?.toString().trim() ?? '';
    final parsedFocusGoal = result['focusGoal']?.toString().trim() ?? '';

    final ruleMap = result['rule'];
    final ruleMessage =
        ruleMap is Map ? ruleMap['message']?.toString().trim() : null;

    final rawSuggestions = result['suggestions'];
    final suggestions = <TaskSuggestion>[];
    if (rawSuggestions is List) {
      for (final item in rawSuggestions) {
        if (item is! Map) continue;
        final title = item['title']?.toString().trim() ?? '';
        final kindRaw = item['kind']?.toString().trim() ?? 'mainline';
        if (title.isEmpty) continue;
        final kind = switch (kindRaw) {
          'bait' => TaskKind.bait,
          'recovery' => TaskKind.recovery,
          _ => TaskKind.mainline,
        };
        suggestions.add(TaskSuggestion(title: title, kind: kind));
      }
    }

    final parsedActions = <CoachingAction>[];
    final rawActions = result['actions'];
    if (rawActions is List) {
      for (final item in rawActions) {
        final action = _parseAction(item?.toString() ?? '');
        if (action != null && !parsedActions.contains(action)) {
          parsedActions.add(action);
        }
      }
    }

    CoachingReply? reply;
    final rawReply = result['reply'];
    if (rawReply is Map) {
      final receive = rawReply['receive']?.toString().trim() ?? '';
      final goal = rawReply['goal']?.toString().trim() ?? '';
      final question = rawReply['question']?.toString().trim() ?? '';
      final panelHint = rawReply['panelHint']?.toString().trim() ?? '';
      final text = rawReply['message']?.toString().trim() ??
          _composeReplyText(
            receive: receive,
            goal: goal,
            question: question,
            suggestions: suggestions,
          );
      final replySuggestions = _parseSuggestions(rawReply['suggestions']);
      reply = CoachingReply(
        text: text.trim(),
        receive: receive,
        goal: goal,
        question: question,
        panelHint: panelHint,
        suggestions: replySuggestions.isEmpty ? suggestions : replySuggestions,
        actions: parsedActions,
      );
    }

    final replyPanelHint = reply?.panelHint.trim() ?? '';
    final resolvedPanelHint = replyPanelHint.isNotEmpty
        ? replyPanelHint
        : (result['panelHint']?.toString().trim() ?? '');

    return CoachingAnalyzeResult(
      ruleMessage:
          (ruleMessage == null || ruleMessage.isEmpty) ? null : ruleMessage,
      suggestions: suggestions,
      reply: reply,
      actions: parsedActions,
      stage: parsedStage,
      focusDomain: parsedFocusDomain,
      focusGoal: parsedFocusGoal,
      planLocked: parsedPlanLocked,
      panelHint: resolvedPanelHint,
    );
  }

  static List<TaskSuggestion> _parseSuggestions(dynamic rawSuggestions) {
    final suggestions = <TaskSuggestion>[];
    if (rawSuggestions is! List) return suggestions;
    for (final item in rawSuggestions) {
      if (item is! Map) continue;
      final title = item['title']?.toString().trim() ?? '';
      final kindRaw = item['kind']?.toString().trim() ?? 'mainline';
      if (title.isEmpty) continue;
      final kind = switch (kindRaw) {
        'bait' => TaskKind.bait,
        'recovery' => TaskKind.recovery,
        _ => TaskKind.mainline,
      };
      suggestions.add(TaskSuggestion(title: title, kind: kind));
    }
    return suggestions;
  }

  static CoachingAction? _parseAction(String raw) {
    return switch (raw.trim()) {
      'join_plan' => CoachingAction.joinPlan,
      'make_lighter' => CoachingAction.makeLighter,
      'wrong_goal' => CoachingAction.wrongGoal,
      'keep_talking' => CoachingAction.keepTalking,
      _ => null,
    };
  }

  static CoachingStage? _parseStage(String raw) {
    return switch (raw.trim()) {
      'refine_only' => CoachingStage.refineOnly,
      'soft_refine_with_join_available' =>
        CoachingStage.softRefineWithJoinAvailable,
      'plan_ready' => CoachingStage.planReady,
      _ => null,
    };
  }

  static String _composeReplyText({
    required String receive,
    required String goal,
    required String question,
    required List<TaskSuggestion> suggestions,
  }) {
    final parts = <String>[];
    if (receive.isNotEmpty) {
      parts.add(receive);
    }
    if (goal.isNotEmpty) {
      parts.add('我听下来，你现在最想推进的是：$goal。');
    }
    if (suggestions.isNotEmpty) {
      final lines = <String>['我们可以先这样开始：'];
      for (final entry in suggestions.take(3).toList().asMap().entries) {
        lines.add('${entry.key + 1}. ${entry.value.title}');
      }
      parts.add(lines.join('\n'));
    }
    if (question.isNotEmpty) {
      parts.add(question);
    }
    return parts.join('\n\n');
  }
}
