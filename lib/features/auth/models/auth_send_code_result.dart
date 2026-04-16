class AuthSendCodeResult {
  const AuthSendCodeResult({
    required this.success,
    required this.message,
    this.retryAfterSeconds = 60,
  });

  final bool success;
  final String message;
  final int retryAfterSeconds;
}
