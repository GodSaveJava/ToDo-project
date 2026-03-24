import '../../core/network/http_client.dart';
import 'ai_service.dart';

/// 代理实现：调用你自建的后端（Cloud Functions / Cloudflare Workers）
///
/// 约定：
/// - baseUrl 指向你的代理域名（在 HttpClient 中配置）
/// - Authorization: Bearer <proxyToken>（同样走 EnvConfig.llmApiKey 注入）
/// - 响应结构统一成：`{ "reply": "..." }`
class ProxyAiService implements AiService {
  ProxyAiService({required this.http});

  final HttpClient http;

  @override
  Future<AiChatReply> sendChat(AiChatRequest request) async {
    final body = <String, dynamic>{
      'messages': request.messages
          .map((m) => <String, dynamic>{'role': m.role, 'content': m.content})
          .toList(),
    };

    final json = await http.postJson('/v1/chat', body: body);
    final reply = json['reply']?.toString() ?? '';
    return AiChatReply(text: reply.trim());
  }
}

