import '../../core/env/env_config.dart';
import '../../core/network/http_client.dart';
import 'ai_service.dart';

/// Google Gemini 直连实现
///
/// API 文档：https://ai.google.dev/api/generate-content
/// - Endpoint：POST /v1beta/models/{model}:generateContent?key={apiKey}
/// - 无需 Authorization header，key 放在 query param
/// - 响应：candidates[0].content.parts[0].text
class DirectAiService implements AiService {
  DirectAiService({required this.http});

  final HttpClient http;

  static const _model = 'gemini-2.0-flash';
  static const _maxTokens = 1024;

  @override
  Future<AiChatReply> sendChat(AiChatRequest request) async {
    // 分离 system 和对话消息
    final systemParts = request.messages
        .where((m) => m.role == 'system')
        .map((m) => m.content)
        .join('\n');

    final contents = request.messages
        .where((m) => m.role != 'system')
        .map((m) => <String, dynamic>{
              'role': m.role == 'assistant' ? 'model' : 'user',
              'parts': [<String, dynamic>{'text': m.content}],
            })
        .toList();

    final body = <String, dynamic>{
      'contents': contents,
      'generationConfig': <String, dynamic>{
        'maxOutputTokens': _maxTokens,
        'temperature': request.temperature,
      },
      if (systemParts.isNotEmpty)
        'systemInstruction': <String, dynamic>{
          'parts': [<String, dynamic>{'text': systemParts}],
        },
    };

    final json = await http.postJson(
      '/v1beta/models/' + (request.model ?? _model) + ':generateContent',
      body: body,
      queryParameters: <String, dynamic>{'key': EnvConfig.llmApiKey},
    );

    final candidates = json['candidates'] as List?;
    final text = candidates
            ?.whereType<Map>()
            .firstOrNull?['content']?['parts']
            ?.whereType<Map>()
            .firstOrNull?['text']
            ?.toString() ??
        '';

    return AiChatReply(text: text.trim());
  }
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
