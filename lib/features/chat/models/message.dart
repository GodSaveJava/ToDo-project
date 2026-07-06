class ChatMessage {
  ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.createdAt,
    this.status = ChatMessageStatus.finalized,
  });

  final String id;
  final ChatRole role;
  final String text;
  final DateTime createdAt;
  final ChatMessageStatus status;

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role.name,
        'text': text,
        'createdAt': createdAt.toIso8601String(),
        'status': status.name,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String,
      role: ChatRole.values.byName(json['role'] as String),
      text: json['text'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      status: ChatMessageStatus.values.byName(
        json['status'] as String? ?? ChatMessageStatus.finalized.name,
      ),
    );
  }
}

enum ChatRole { user, ai, system }

enum ChatMessageStatus {
  /// 已固定为聊天记录的一条消息
  finalized,

  /// 例如流式回复/语音实时转写时的临时态
  drafting,
}
