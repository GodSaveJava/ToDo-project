import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_controller.dart';
import 'auth_api.dart';
import 'auth_secure_storage.dart';

final authApiProvider = Provider<AuthApi>((ref) {
  return AuthApi();
});

final authSecureStorageProvider = Provider<AuthSecureStorage>((ref) {
  return AuthSecureStorage();
});

final authControllerProvider = ChangeNotifierProvider<AuthController>((ref) {
  // 这里使用 read，避免无关依赖变化导致 controller 重建
  final api = ref.read(authApiProvider);
  final secureStorage = ref.read(authSecureStorageProvider);
  return AuthController(api: api, secureStorage: secureStorage);
});
