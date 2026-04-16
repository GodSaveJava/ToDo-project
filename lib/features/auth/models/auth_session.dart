class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    this.phone,
    this.expiresAt,
  });

  final String accessToken;
  final String refreshToken;
  final String userId;

  /// 用于展示/调试（可选）
  final String? phone;

  /// access token 过期时间（可选；用于 refresh 判定）
  final DateTime? expiresAt;

  Map<String, dynamic> toJson() => {
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'userId': userId,
        'phone': phone,
        'expiresAt': expiresAt?.toUtc().toIso8601String(),
      };

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    return AuthSession(
      accessToken: json['accessToken'] as String? ?? '',
      refreshToken: json['refreshToken'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      phone: (json['phone'] as String?)?.trim().isNotEmpty == true
          ? (json['phone'] as String).trim()
          : null,
      expiresAt: (json['expiresAt'] as String?)?.trim().isNotEmpty == true
          ? DateTime.tryParse(json['expiresAt'] as String)
          : null,
    );
  }
}
