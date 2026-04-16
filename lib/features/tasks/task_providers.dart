import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/storage_providers.dart';
import '../auth/current_user_providers.dart';
import '../rewards/reward_providers.dart';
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

final taskControllerProvider = ChangeNotifierProvider<TaskController>((ref) {
  final repo = ref.watch(taskRepositoryProvider);
  final rewardNotifier = ref.watch(rewardNotifierProvider.notifier);
  final controller = TaskController(
    repository: repo,
    rewardNotifier: rewardNotifier,
  );
  // 每次创建/重建都自动 init（支持用户切换后的新实例）
  Future.microtask(controller.init);
  return controller;
});
