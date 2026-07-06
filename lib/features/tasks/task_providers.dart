import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/env/env_config.dart';
import '../../core/storage/storage_providers.dart';
import '../auth/auth_providers.dart';
import '../auth/current_user_providers.dart';
import '../llm/llm_providers.dart';
import '../rewards/reward_providers.dart';
import 'done_summary_api.dart';
import 'task_controller.dart';
import 'task_extraction_engine.dart';
import 'task_repository.dart';

final taskExtractionEngineProvider = Provider<TaskExtractionEngine>((ref) {
  return const TaskExtractionEngine();
});

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  final storage = ref.watch(localStorageProvider);
  final userId = ref.watch(currentUserIdProvider);
  return TaskRepository(storage, userId: userId);
});

final doneSummaryApiProvider = Provider<DoneSummaryApi>((ref) {
  final http = ref.watch(httpClientProvider);
  final auth = ref.read(authControllerProvider);
  return DoneSummaryApi(
    http: http,
    getAccessToken: () => auth.getValidAccessToken(),
    refreshAccessToken: () => auth.refreshAccessToken(),
  );
});

final taskControllerProvider = ChangeNotifierProvider<TaskController>((ref) {
  final repo = ref.watch(taskRepositoryProvider);
  final rewardNotifier = ref.watch(rewardNotifierProvider.notifier);
  final doneSummaryApi =
      EnvConfig.demoMode ? null : ref.watch(doneSummaryApiProvider);
  final controller = TaskController(
    repository: repo,
    rewardNotifier: rewardNotifier,
    doneSummaryApi: doneSummaryApi,
  );
  Future.microtask(controller.init);
  return controller;
});
