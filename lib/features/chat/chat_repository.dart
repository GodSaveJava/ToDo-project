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
  Future<void> _saveChain = Future<void>.value();
  int _saveGeneration = 0;

  static const _kKey = 'chat_messages';

  /// 最多保留最近 200 条消息（ADHD 用户不需要太长历史）
  static const _maxMessages = 200;

  /// 从本地读取消息列表
  List<ChatMessage> loadMessages() {
    final scopedKey = _key(_kKey);
    var list = _storage.readList(scopedKey);

    // 兼容：旧版本未做 userId 隔离时，数据存储在未加前缀的 key 上。
    // 只在“已登录 + 当前用户 scopedKey 为空”时做一次迁移，避免串号。
    final uid = (userId ?? '').trim();
    if (uid.isNotEmpty && list.isEmpty) {
      final legacy = _storage.readList(_kKey);
      if (legacy.isNotEmpty) {
        list = legacy;
        Future.microtask(() async {
          try {
            await _storage.writeList(scopedKey, legacy);
            await _storage.remove(_kKey);
          } catch (_) {}
        });
      }
    }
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
    final generation = ++_saveGeneration;
    // 只存 finalized，跳过 drafting
    final toSave =
        messages.where((m) => m.status == ChatMessageStatus.finalized).toList();

    // 保留最近 N 条
    final trimmed = toSave.length > _maxMessages
        ? toSave.sublist(toSave.length - _maxMessages)
        : toSave;

    final snapshot = trimmed.map((m) => m.toJson()).toList();
    final key = _key(_kKey);

    _saveChain = _saveChain.catchError((_) {}).then((_) async {
      if (generation != _saveGeneration) return;
      await _storage.writeList(key, snapshot);
    });
    await _saveChain;
  }

  /// 清空聊天记录
  Future<void> clearMessages() async {
    final generation = ++_saveGeneration;
    final key = _key(_kKey);
    _saveChain = _saveChain.catchError((_) {}).then((_) async {
      if (generation != _saveGeneration) return;
      await _storage.remove(key);
    });
    await _saveChain;
  }

  String _key(String baseKey) =>
      scopedStorageKey(baseKey: baseKey, userId: userId);
}
