import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../tasks/task_providers.dart';
import 'settings_controller.dart';
import 'settings_repository.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final storage = ref.watch(localStorageProvider);
  return SettingsRepository(storage);
});

final settingsControllerProvider =
    ChangeNotifierProvider<SettingsController>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return SettingsController(repository: repo);
});
