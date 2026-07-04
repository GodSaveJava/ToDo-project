import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/env/env_config.dart';
import 'auth_api.dart';
import 'auth_controller.dart';
import 'auth_secure_storage.dart';

final authApiProvider = Provider<AuthApi>((ref) {
  return AuthApi();
});

final authSecureStorageProvider = Provider<AuthSecureStorage>((ref) {
  return AuthSecureStorage();
});

final authControllerProvider = ChangeNotifierProvider<AuthController>((ref) {
  final api = ref.read(authApiProvider);
  final secureStorage = ref.read(authSecureStorageProvider);
  return AuthController(
    api: api,
    secureStorage: secureStorage,
    demoMode: EnvConfig.demoMode,
  );
});
