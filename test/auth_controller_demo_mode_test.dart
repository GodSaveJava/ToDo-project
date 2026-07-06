import 'package:flutter_test/flutter_test.dart';

import 'package:adhd_friendly_chat/features/auth/auth_api.dart';
import 'package:adhd_friendly_chat/features/auth/auth_controller.dart';
import 'package:adhd_friendly_chat/features/auth/auth_secure_storage.dart';
import 'package:adhd_friendly_chat/features/auth/models/auth_session.dart';

class _MemoryAuthSessionStore implements AuthSessionStore {
  AuthSession? _session;

  @override
  Future<AuthSession?> loadSession() async => _session;

  @override
  Future<void> saveSession(AuthSession session) async {
    _session = session;
  }

  @override
  Future<void> clearSession() async {
    _session = null;
  }
}

void main() {
  test('demo mode boots directly into a local session', () async {
    final store = _MemoryAuthSessionStore();
    final controller = AuthController(
      api: AuthApi(),
      secureStorage: store,
      demoMode: true,
    );

    await controller.init();

    expect(controller.isInitialized, isTrue);
    expect(controller.isAuthenticated, isTrue);
    expect(controller.session?.userId, 'demo-user');
    expect(controller.session?.phone, isNotNull);

    final token = await controller.getValidAccessToken();
    expect(token, isNotEmpty);
  });

  test('demo mode auth actions stay local and do not need backend', () async {
    final store = _MemoryAuthSessionStore();
    final controller = AuthController(
      api: AuthApi(),
      secureStorage: store,
      demoMode: true,
    );

    await controller.init();

    final send = await controller.sendSmsCode(phone: '13800138000');
    expect(send.success, isTrue);

    final verify = await controller.verifyCode(
      phone: '13800138000',
      code: '123456',
    );
    expect(verify.success, isTrue);
    expect(verify.session?.phone, '13800138000');

    await controller.signOut();
    expect(controller.isAuthenticated, isFalse);
    expect(await store.loadSession(), isNull);
  });
}
