import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/storage_providers.dart';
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
  // 这里使用 read，避免 task/settings 变化导致 ChatController 重建并丢失消息。
  final ai = ref.read(aiServiceProvider);
  final taskCtrl = ref.read(taskControllerProvider);
  final extractor = ref.read(taskExtractionEngineProvider);
  final repo = ref.read(chatRepositoryProvider);
  final settings = ref.read(settingsControllerProvider);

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
