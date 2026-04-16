import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_providers.dart';

/// 当前登录用户 ID（用于本地存储 key 做隔离）
final currentUserIdProvider = Provider<String?>((ref) {
  final auth = ref.watch(authControllerProvider);
  return auth.session?.userId;
});

final currentUserPhoneProvider = Provider<String?>((ref) {
  final auth = ref.watch(authControllerProvider);
  return auth.session?.phone;
});

