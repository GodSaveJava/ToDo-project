import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/env/env_config.dart';
import '../../core/network/http_client.dart';
import '../../core/network/network_config.dart';
import '../../core/storage/storage_providers.dart';
import '../auth/auth_providers.dart';
import '../auth/current_user_providers.dart';
import 'coaching_profile_api.dart';
import 'settings_controller.dart';
import 'settings_repository.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final storage = ref.watch(localStorageProvider);
  final userId = ref.watch(currentUserIdProvider);
  return SettingsRepository(storage, userId: userId);
});

final _settingsHttpClientProvider = Provider<HttpClient>((ref) {
  return HttpClient.create(config: NetworkConfig.fromEnv());
});

final coachingProfileApiProvider = Provider<CoachingProfileApi>((ref) {
  final http = ref.watch(_settingsHttpClientProvider);
  final auth = ref.read(authControllerProvider);
  return CoachingProfileApi(
    http: http,
    getAccessToken: () => auth.getValidAccessToken(),
    refreshAccessToken: () => auth.refreshAccessToken(),
  );
});

final settingsControllerProvider = ChangeNotifierProvider<SettingsController>((
  ref,
) {
  final repo = ref.watch(settingsRepositoryProvider);
  final coachingApi =
      EnvConfig.demoMode ? null : ref.watch(coachingProfileApiProvider);
  final controller = SettingsController(
    repository: repo,
    coachingProfileApi: coachingApi,
  );
  Future.microtask(controller.init);
  return controller;
});
