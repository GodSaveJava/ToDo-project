import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:adhd_friendly_chat/core/storage/local_storage.dart';
import 'package:adhd_friendly_chat/features/chat/chat_repository.dart';
import 'package:adhd_friendly_chat/features/chat/models/message.dart';
import 'package:adhd_friendly_chat/features/settings/models/settings.dart';
import 'package:adhd_friendly_chat/features/settings/settings_repository.dart';
import 'package:adhd_friendly_chat/features/tasks/models/task.dart';
import 'package:adhd_friendly_chat/features/tasks/task_repository.dart';

void main() {
  test('Chat/Tasks/Settings: same device, different userId should not mix', () async {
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

    expect(chatA.loadMessages().map((m) => m.text).toList(), ['hello from A']);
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
  });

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
}

