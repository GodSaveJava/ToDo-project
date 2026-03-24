import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../llm/llm_providers.dart';
import '../settings/settings_providers.dart';
import '../tasks/task_providers.dart';
import 'chat_controller.dart';
import 'chat_repository.dart';

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  final storage = ref.watch(localStorageProvider);
  return ChatRepository(storage);
});

final chatControllerProvider = ChangeNotifierProvider<ChatController>((ref) {
  final ai = ref.watch(aiServiceProvider);
  final taskCtrl = ref.watch(taskControllerProvider);
  final extractor = ref.watch(taskExtractionEngineProvider);
  final repo = ref.watch(chatRepositoryProvider);
  final settings = ref.watch(settingsControllerProvider);

  final controller = ChatController(
    aiService: ai,
    taskController: taskCtrl,
    extractionEngine: extractor,
    repository: repo,
    tone: settings.settings.tone,
  );

  // settings 变化时同步 tone（不重建 controller，避免清空消息）
  ref.listen(settingsControllerProvider, (prev, next) {
    if (prev?.settings.tone != next.settings.tone) {
      controller.updateTone(next.settings.tone);
    }
  });

  return controller;
});
