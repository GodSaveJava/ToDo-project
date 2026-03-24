import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/local_storage.dart';
import '../rewards/reward_providers.dart';
import 'task_controller.dart';
import 'task_extraction_engine.dart';
import 'task_repository.dart';

/// LocalStorage 单例 provider（由 main.dart 通过 overrideWithValue 注入）
final localStorageProvider = Provider<LocalStorage>((ref) {
  throw UnimplementedError(
      'localStorageProvider must be overridden in ProviderScope');
});

final taskExtractionEngineProvider = Provider<TaskExtractionEngine>((ref) {
  return const TaskExtractionEngine();
});

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  final storage = ref.watch(localStorageProvider);
  return TaskRepository(storage);
});

final taskControllerProvider = ChangeNotifierProvider<TaskController>((ref) {
  final repo = ref.watch(taskRepositoryProvider);
  final rewardNotifier = ref.watch(rewardNotifierProvider.notifier);
  return TaskController(
    repository: repo,
    rewardNotifier: rewardNotifier,
  );
});
