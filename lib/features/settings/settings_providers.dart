import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/storage_providers.dart';
import '../auth/current_user_providers.dart';
import 'settings_controller.dart';
import 'settings_repository.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final storage = ref.watch(localStorageProvider);
  final userId = ref.watch(currentUserIdProvider);
  return SettingsRepository(storage, userId: userId);
});

final settingsControllerProvider =
    ChangeNotifierProvider<SettingsController>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  final controller = SettingsController(repository: repo);
  Future.microtask(controller.init);
  return controller;
});
