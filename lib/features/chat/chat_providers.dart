import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/env/env_config.dart';
import '../../core/storage/storage_providers.dart';
import '../auth/auth_providers.dart';
import '../auth/current_user_providers.dart';
import '../llm/llm_providers.dart';
import '../settings/settings_providers.dart';
import 'chat_controller.dart';
import 'chat_repository.dart';
import 'coaching_api.dart';

class ChatActions {
  ChatActions(this._ref);

  final Ref _ref;

  Future<void> addUserMessageAndReply(String text) async {
    await _withController((c) async {
      final added = await c.addUserMessage(text);
      if (!added) return;
      await c.requestAiReply();
    });
  }

  Future<void> addUserMessageOnly(String text) async {
    await _withController((c) async {
      await c.addUserMessage(text);
    });
  }

  Future<void> _withController(
    Future<void> Function(ChatController c) fn,
  ) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final controller = _ref.read(chatControllerProvider);
      try {
        await fn(controller);
        return;
      } catch (e) {
        final raw = e.toString();
        final disposed = raw.contains('used after being disposed');
        if (!disposed || attempt == 1) rethrow;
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
  final ai = ref.read(aiServiceProvider);
  final coachingApi = EnvConfig.demoMode ? null : ref.read(coachingApiProvider);
  final repo = ref.watch(chatRepositoryProvider);
  final settings = ref.read(settingsControllerProvider);

  final controller = ChatController(
    aiService: ai,
    repository: repo,
    coachingApi: coachingApi,
    tone: settings.settings.tone,
    coachingIntensity: settings.settings.coachingIntensity,
  );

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
