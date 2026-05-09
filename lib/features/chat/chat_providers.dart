import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/storage_providers.dart';
import '../auth/current_user_providers.dart';
import '../auth/auth_providers.dart';
import '../llm/llm_providers.dart';
import '../settings/settings_providers.dart';
import '../tasks/task_providers.dart';
import 'coaching_api.dart';
import 'chat_controller.dart';
import 'chat_repository.dart';

class ChatActions {
  ChatActions(this._ref);

  final Ref _ref;

  void addUserMessageAndReply(String text) {
    _withController((c) {
      c.addUserMessage(text);
      c.requestAiReply();
    });
  }

  void _withController(void Function(ChatController c) fn) {
    for (var attempt = 0; attempt < 2; attempt++) {
      final controller = _ref.read(chatControllerProvider);
      try {
        fn(controller);
        return;
      } catch (e) {
        final raw = e.toString();
        final disposed = raw.contains('used after being disposed');
        if (!disposed || attempt == 1) rethrow;
        // 强制让 provider 重建后再试一次
        _ref.invalidate(chatControllerProvider);
      }
    }
  }
}

final chatActionsProvider = Provider<ChatActions>((ref) {
  return ChatActions(ref);
});

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  final storage = ref.watch(localStorageProvider);
  final userId = ref.watch(currentUserIdProvider);
  return ChatRepository(storage, userId: userId);
});

final coachingApiProvider = Provider<CoachingApi>((ref) {
  final http = ref.watch(httpClientProvider);
  final auth = ref.read(authControllerProvider);
  return CoachingApi(
    http: http,
    getAccessToken: () => auth.getValidAccessToken(),
    refreshAccessToken: () => auth.refreshAccessToken(),
  );
});

final chatControllerProvider = ChangeNotifierProvider<ChatController>((ref) {
  // 这里使用 read，避免 task/settings 变化导致 ChatController 重建并丢失消息。
  final ai = ref.read(aiServiceProvider);
  final extractor = ref.read(taskExtractionEngineProvider);
  final coachingApi = ref.read(coachingApiProvider);
  // repo 需要跟随 userId 变化而变化
  final repo = ref.watch(chatRepositoryProvider);
  final settings = ref.read(settingsControllerProvider);

  final controller = ChatController(
    aiService: ai,
    extractionEngine: extractor,
    repository: repo,
    coachingApi: coachingApi,
    tone: settings.settings.tone,
    coachingIntensity: settings.settings.coachingIntensity,
  );

  // settings 变化时同步 tone（不重建 controller，避免清空消息）
  ref.listen(settingsControllerProvider, (prev, next) {
    if (prev?.settings.tone != next.settings.tone) {
      controller.updateTone(next.settings.tone);
    }
    if (prev?.settings.coachingIntensity != next.settings.coachingIntensity) {
      controller.updateCoachingIntensity(next.settings.coachingIntensity);
    }
  });

  Future.microtask(controller.init);
  return controller;
});
