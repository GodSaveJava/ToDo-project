import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/storage_providers.dart';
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
