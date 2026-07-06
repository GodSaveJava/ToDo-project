import 'package:flutter_test/flutter_test.dart';

import 'package:adhd_friendly_chat/core/storage/scoped_keys.dart';

void main() {
  test('scopedStorageKey: 未登录不加前缀', () {
    expect(
      scopedStorageKey(baseKey: 'chat_messages', userId: null),
      'chat_messages',
    );
    expect(
      scopedStorageKey(baseKey: 'chat_messages', userId: ''),
      'chat_messages',
    );
  });

  test('scopedStorageKey: 登录后按 userId 隔离', () {
    expect(
      scopedStorageKey(baseKey: 'chat_messages', userId: '123'),
      'u_123_chat_messages',
    );
    expect(
      scopedStorageKey(baseKey: 'task_items', userId: 'u1'),
      'u_u1_task_items',
    );
  });
}
