import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:adhd_friendly_chat/core/storage/local_storage.dart';
import 'package:adhd_friendly_chat/features/chat/chat_repository.dart';
import 'package:adhd_friendly_chat/features/chat/models/message.dart';
import 'package:adhd_friendly_chat/features/settings/models/settings.dart';
import 'package:adhd_friendly_chat/features/settings/settings_repository.dart';
import 'package:adhd_friendly_chat/features/tasks/models/task.dart';
import 'package:adhd_friendly_chat/features/tasks/task_repository.dart';
import 'package:adhd_friendly_chat/core/storage/scoped_keys.dart';

void main() {
  test(
    'Chat/Tasks/Settings: same device, different userId should not mix',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final storage = await LocalStorage.init();

      final now = DateTime(2026, 4, 27, 12, 0, 0);

      final chatA = ChatRepository(storage, userId: '1');
      final chatB = ChatRepository(storage, userId: '2');

      await chatA.saveMessages([
        ChatMessage(
          id: 'm1',
          role: ChatRole.user,
          text: 'hello from A',
          createdAt: now,
        ),
      ]);

      expect(chatA.loadMessages().map((m) => m.text).toList(), [
        'hello from A',
      ]);
      expect(chatB.loadMessages(), isEmpty);

      final tasksA = TaskRepository(storage, userId: '1');
      final tasksB = TaskRepository(storage, userId: '2');

      await tasksA.saveTasks([
        TaskItem(id: 't1', title: 'task from A', createdAt: now),
      ]);

      expect(tasksA.loadTasks().map((t) => t.title).toList(), ['task from A']);
      expect(tasksB.loadTasks(), isEmpty);

      final settingsA = SettingsRepository(storage, userId: '1');
      final settingsB = SettingsRepository(storage, userId: '2');

      await settingsA.saveSettings(const AppSettings(tone: AiTone.calm));

      expect(settingsA.loadSettings().tone, AiTone.calm);
      expect(settingsB.loadSettings().tone, const AppSettings().tone);
    },
  );

  test('Clearing one user should not clear another user', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final storage = await LocalStorage.init();

    final now = DateTime(2026, 4, 27, 12, 0, 0);

    final chatA = ChatRepository(storage, userId: '1');
    final chatB = ChatRepository(storage, userId: '2');

    await chatA.saveMessages([
      ChatMessage(id: 'a', role: ChatRole.user, text: 'A', createdAt: now),
    ]);
    await chatB.saveMessages([
      ChatMessage(id: 'b', role: ChatRole.user, text: 'B', createdAt: now),
    ]);

    await chatA.clearMessages();

    expect(chatA.loadMessages(), isEmpty);
    expect(chatB.loadMessages().map((m) => m.text).toList(), ['B']);
  });

  test(
    'Legacy (unscoped) data should be migrated to user-scoped keys on first load',
    () async {
      final now = DateTime(2026, 4, 27, 12, 0, 0);
      SharedPreferences.setMockInitialValues(<String, Object>{
        // 旧版本：未加 userId 前缀的 key
        'chat_messages':
            '[{"id":"m1","role":"user","text":"legacy chat","createdAt":"${now.toIso8601String()}","status":"finalized"}]',
        'task_items':
            '[{"id":"t1","title":"legacy task","createdAt":"${now.toIso8601String()}","isDone":false}]',
        'app_settings': '{"tone":"calm"}',
      });
      final storage = await LocalStorage.init();

      final chat = ChatRepository(storage, userId: '1');
      final tasks = TaskRepository(storage, userId: '1');
      final settings = SettingsRepository(storage, userId: '1');

      expect(chat.loadMessages().map((m) => m.text).toList(), ['legacy chat']);
      expect(tasks.loadTasks().map((t) => t.title).toList(), ['legacy task']);
      expect(settings.loadSettings().tone, AiTone.calm);

      // 迁移发生在 microtask 中，等待其完成。
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      final chatKey = scopedStorageKey(baseKey: 'chat_messages', userId: '1');
      final taskKey = scopedStorageKey(baseKey: 'task_items', userId: '1');
      final settingsKey = scopedStorageKey(
        baseKey: 'app_settings',
        userId: '1',
      );

      expect(storage.readList(chatKey), isNotEmpty);
      expect(storage.readList('chat_messages'), isEmpty);

      expect(storage.readList(taskKey), isNotEmpty);
      expect(storage.readList('task_items'), isEmpty);

      expect(storage.readMap(settingsKey), isNotNull);
      expect(storage.readMap('app_settings'), isNull);
    },
  );

  test(
    'Scoped data should win over legacy data when scoped key already exists',
    () async {
      final now = DateTime(2026, 4, 27, 12, 0, 0);
      SharedPreferences.setMockInitialValues(<String, Object>{
        'chat_messages':
            '[{"id":"legacy","role":"user","text":"legacy chat","createdAt":"${now.toIso8601String()}","status":"finalized"}]',
        'u_1_chat_messages':
            '[{"id":"scoped","role":"user","text":"scoped chat","createdAt":"${now.toIso8601String()}","status":"finalized"}]',
      });
      final storage = await LocalStorage.init();
      final repo = ChatRepository(storage, userId: '1');

      final loaded = repo.loadMessages().map((m) => m.text).toList();
      expect(loaded, ['scoped chat']);
    },
  );

  test('Unauthenticated repositories share the unscoped keys', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final storage = await LocalStorage.init();
    final now = DateTime(2026, 4, 27, 12, 0, 0);

    final chatA = ChatRepository(storage, userId: null);
    final chatB = ChatRepository(storage, userId: '');
    await chatA.saveMessages([
      ChatMessage(id: 'm1', role: ChatRole.user, text: 'guest', createdAt: now),
    ]);

    expect(chatB.loadMessages().map((m) => m.text).toList(), ['guest']);
  });

  test('rapid Chat/Tasks saves keep the newest snapshot', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final storage = await LocalStorage.init();
    final now = DateTime(2026, 4, 27, 12, 0, 0);

    final chat = ChatRepository(storage, userId: 'rapid');
    final chatWrites = <Future<void>>[
      chat.saveMessages([
        ChatMessage(
          id: 'old',
          role: ChatRole.user,
          text: 'old',
          createdAt: now,
        ),
      ]),
      chat.saveMessages([
        ChatMessage(
          id: 'new',
          role: ChatRole.user,
          text: 'new',
          createdAt: now,
        ),
      ]),
    ];
    await Future.wait(chatWrites);

    expect(chat.loadMessages().map((m) => m.text).toList(), ['new']);

    final tasks = TaskRepository(storage, userId: 'rapid');
    final taskWrites = <Future<void>>[
      tasks.saveTasks([TaskItem(id: 'old', title: 'old task', createdAt: now)]),
      tasks.saveTasks([TaskItem(id: 'new', title: 'new task', createdAt: now)]),
    ];
    await Future.wait(taskWrites);

    expect(tasks.loadTasks().map((t) => t.title).toList(), ['new task']);
  });
}
