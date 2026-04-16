import 'auth_session.dart';

class AuthVerifyResult {
  const AuthVerifyResult({
    required this.success,
    required this.message,
    this.session,
  });

  final bool success;
  final String message;
  final AuthSession? session;
}
