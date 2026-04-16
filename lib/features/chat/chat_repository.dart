import '../../core/storage/local_storage.dart';
import '../../core/storage/scoped_keys.dart';
import 'models/message.dart';

/// 聊天消息持久化仓库
///
/// - 存储 key：`chat_messages`
/// - 保留最近 [_maxMessages] 条，防止无限增长
/// - 只持久化 finalized 消息，drafting 状态不存储
class ChatRepository {
  ChatRepository(this._storage, {required this.userId});

  final LocalStorage _storage;
  final String? userId;

  static const _kKey = 'chat_messages';

  /// 最多保留最近 200 条消息（ADHD 用户不需要太长历史）
  static const _maxMessages = 200;

  /// 从本地读取消息列表
  List<ChatMessage> loadMessages() {
    final list = _storage.readList(_key(_kKey));
    final messages = <ChatMessage>[];
    for (final json in list) {
      try {
        messages.add(ChatMessage.fromJson(json));
      } catch (_) {
        // 跳过损坏的数据，不崩溃
      }
    }
    return messages;
  }

  /// 保存消息列表（自动截断超出部分）
  Future<void> saveMessages(List<ChatMessage> messages) async {
    // 只存 finalized，跳过 drafting
    final toSave = messages
        .where((m) => m.status == ChatMessageStatus.finalized)
        .toList();

    // 保留最近 N 条
    final trimmed = toSave.length > _maxMessages
        ? toSave.sublist(toSave.length - _maxMessages)
        : toSave;

    await _storage.writeList(
      _key(_kKey),
      trimmed.map((m) => m.toJson()).toList(),
    );
  }

  /// 清空聊天记录
  Future<void> clearMessages() async {
    await _storage.remove(_key(_kKey));
  }

  String _key(String baseKey) => scopedStorageKey(baseKey: baseKey, userId: userId);
}
