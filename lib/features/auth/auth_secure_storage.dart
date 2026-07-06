import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'models/auth_session.dart';

abstract class AuthSessionStore {
  Future<AuthSession?> loadSession();
  Future<void> saveSession(AuthSession session);
  Future<void> clearSession();
}

class AuthSecureStorage implements AuthSessionStore {
  AuthSecureStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  static const _kAccessToken = 'auth_access_token';
  static const _kRefreshToken = 'auth_refresh_token';
  static const _kUserId = 'auth_user_id';
  static const _kPhone = 'auth_phone';
  static const _kExpiresAt = 'auth_expires_at';

  @override
  Future<AuthSession?> loadSession() async {
    final access = await _storage.read(key: _kAccessToken);
    final refresh = await _storage.read(key: _kRefreshToken);
    final userId = await _storage.read(key: _kUserId);
    if (access == null || refresh == null || userId == null) return null;

    final phone = await _storage.read(key: _kPhone);
    final expiresAtRaw = await _storage.read(key: _kExpiresAt);
    final expiresAt = expiresAtRaw != null && expiresAtRaw.trim().isNotEmpty
        ? DateTime.tryParse(expiresAtRaw)
        : null;

    return AuthSession(
      accessToken: access,
      refreshToken: refresh,
      userId: userId,
      phone: (phone != null && phone.trim().isNotEmpty) ? phone : null,
      expiresAt: expiresAt,
    );
  }

  @override
  Future<void> saveSession(AuthSession session) async {
    await _storage.write(key: _kAccessToken, value: session.accessToken);
    await _storage.write(key: _kRefreshToken, value: session.refreshToken);
    await _storage.write(key: _kUserId, value: session.userId);
    await _storage.write(key: _kPhone, value: session.phone ?? '');
    await _storage.write(
      key: _kExpiresAt,
      value: session.expiresAt?.toUtc().toIso8601String() ?? '',
    );
  }

  @override
  Future<void> clearSession() async {
    await _storage.delete(key: _kAccessToken);
    await _storage.delete(key: _kRefreshToken);
    await _storage.delete(key: _kUserId);
    await _storage.delete(key: _kPhone);
    await _storage.delete(key: _kExpiresAt);
  }
}
