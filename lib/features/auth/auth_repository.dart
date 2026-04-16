import '../../core/storage/local_storage.dart';
import 'models/auth_session.dart';

class AuthRepository {
  AuthRepository(this._storage);

  final LocalStorage _storage;

  static const _kSessionKey = 'auth_session';

  AuthSession? loadSession() {
    final json = _storage.readMap(_kSessionKey);
    if (json == null) return null;
    return AuthSession.fromJson(json);
  }

  Future<void> saveSession(AuthSession session) async {
    await _storage.writeMap(_kSessionKey, session.toJson());
  }

  Future<void> clearSession() async {
    await _storage.remove(_kSessionKey);
  }
}
