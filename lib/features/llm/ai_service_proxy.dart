import '../../core/network/http_client.dart';
import '../../core/network/exceptions.dart';
import 'ai_service.dart';

/// 代理实现：调用第三方 OpenAI 兼容网关或自建后端。
///
/// 支持两类响应：
/// - OpenAI 兼容：choices[0].message.content
/// - 自定义代理：{ "reply": "..." }
class ProxyAiService implements AiService {
  ProxyAiService({
    required this.http,
    required this.getAccessToken,
    this.refreshAccessToken,
  });

  final HttpClient http;
  final Future<String?> Function() getAccessToken;
  final Future<String?> Function()? refreshAccessToken;

  static const _fallbackModel = 'qwen-plus-character';

  @override
  Future<AiChatReply> sendChat(AiChatRequest request) async {
    final body = <String, dynamic>{
      'model': request.model ?? _fallbackModel,
      'messages': request.messages
          .map((m) => <String, dynamic>{'role': m.role, 'content': m.content})
          .toList(),
      'temperature': request.temperature,
    };

    final token = await getAccessToken();
    if (token == null || token.trim().isEmpty) {
      throw const ApiException('未登录，暂时无法使用 AI 对话', statusCode: 401);
    }

    Future<Map<String, dynamic>> callOnce(String accessToken) {
      return http.postJson(
        '/v1/chat/completions',
        body: body,
        headers: <String, dynamic>{
          'Authorization': 'Bearer $accessToken',
        },
      );
    }

    Map<String, dynamic> json;
    try {
      json = await callOnce(token);
    } on ApiException catch (e) {
      if ((e.statusCode == 401 || e.statusCode == 403) &&
          refreshAccessToken != null) {
        final refreshed = await refreshAccessToken!.call();
        if (refreshed == null || refreshed.trim().isEmpty) rethrow;
        json = await callOnce(refreshed);
      } else {
        rethrow;
      }
    }

    final replyFromOpenAi = (json['choices'] as List?)
        ?.whereType<Map>()
        .firstOrNull?['message']?['content']
        ?.toString();

    final replyFromCustom = json['reply']?.toString();

    final text = (replyFromOpenAi ?? replyFromCustom ?? '').trim();
    return AiChatReply(text: text);
  }
}
