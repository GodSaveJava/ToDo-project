import '../../core/env/env_config.dart';
import '../../core/network/http_client.dart';
import 'ai_service.dart';

/// 代理实现：调用第三方 OpenAI 兼容网关或自建后端。
///
/// 支持两类响应：
/// - OpenAI 兼容：choices[0].message.content
/// - 自定义代理：{ "reply": "..." }
class ProxyAiService implements AiService {
  ProxyAiService({required this.http});

  final HttpClient http;

  static const _fallbackModel = 'gemini-2.5-flash';

  @override
  Future<AiChatReply> sendChat(AiChatRequest request) async {
    final body = <String, dynamic>{
      'model': request.model ?? _fallbackModel,
      'messages': request.messages
          .map((m) => <String, dynamic>{'role': m.role, 'content': m.content})
          .toList(),
      'temperature': request.temperature,
    };

    final json = await http.postJson(
      '/v1/chat/completions',
      body: body,
      headers: <String, dynamic>{
        'Authorization': 'Bearer ${EnvConfig.llmApiKey}',
      },
    );

    final replyFromOpenAi = (json['choices'] as List?)
        ?.whereType<Map>()
        .firstOrNull?['message']?['content']
        ?.toString();

    final replyFromCustom = json['reply']?.toString();

    final text = (replyFromOpenAi ?? replyFromCustom ?? '').trim();
    return AiChatReply(text: text);
  }
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
