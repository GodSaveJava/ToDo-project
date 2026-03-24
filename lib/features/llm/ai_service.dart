/// 所有 LLM 调用必须通过 AiService（便于后续从直连无缝迁移到代理）
abstract class AiService {
  Future<AiChatReply> sendChat(AiChatRequest request);
}

class AiChatRequest {
  AiChatRequest({
    required this.messages,
    this.temperature = 0.7,
    this.model,
  });

  final List<AiMessage> messages;

  /// 直连模式可用；代理模式通常由服务端控制（可以忽略）
  final double temperature;

  /// 直连模式可用；代理模式通常由服务端控制（可以忽略）
  final String? model;
}

class AiChatReply {
  AiChatReply({required this.text});

  final String text;
}

class AiMessage {
  AiMessage({required this.role, required this.content});

  /// 'system' | 'user' | 'assistant'
  final String role;
  final String content;
}

