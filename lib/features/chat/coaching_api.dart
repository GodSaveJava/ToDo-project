import '../../core/network/exceptions.dart';
import '../../core/network/http_client.dart';
import '../../features/tasks/models/task.dart';

class CoachingAnalyzeResult {
  const CoachingAnalyzeResult({
    this.ruleMessage,
    this.suggestions = const <TaskSuggestion>[],
  });

  final String? ruleMessage;
  final List<TaskSuggestion> suggestions;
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

  Future<CoachingAnalyzeResult?> analyze(String input) async {
    final token = await getAccessToken();
    if (token == null || token.trim().isEmpty) return null;

    Future<Map<String, dynamic>> callOnce(String accessToken) {
      return http.postJson(
        '/v1/coaching/analyze',
        body: <String, dynamic>{'input': input},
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

    return CoachingAnalyzeResult(
      ruleMessage: (ruleMessage == null || ruleMessage.isEmpty)
          ? null
          : ruleMessage,
      suggestions: suggestions,
    );
  }
}
