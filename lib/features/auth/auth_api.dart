import 'dart:io';

import 'package:dio/dio.dart';

import '../../core/env/env_config.dart';

class AuthApi {
  AuthApi({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  String get _baseUrl {
    final configured = EnvConfig.authBaseUrl.trim();
    if (configured.isNotEmpty) return configured;

    // 默认走 adb reverse（真机/模拟器都可用）：
    // `adb reverse tcp:8080 tcp:8080`
    // 然后客户端访问 `127.0.0.1:8080` 即可命中电脑上的后端。
    return 'http://127.0.0.1:8080';
  }

  Future<SendSmsCodeResponse> sendSmsCode({required String phone}) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '$_baseUrl/v1/auth/sms/send',
      data: <String, dynamic>{'phone': phone},
      options: Options(
        headers: const <String, dynamic>{'Content-Type': 'application/json'},
      ),
    );
    return SendSmsCodeResponse.fromJson(res.data ?? const <String, dynamic>{});
  }

  Future<VerifySmsCodeResponse> verifySmsCode({
    required String phone,
    required String code,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '$_baseUrl/v1/auth/sms/verify',
      data: <String, dynamic>{'phone': phone, 'code': code},
      options: Options(
        headers: const <String, dynamic>{'Content-Type': 'application/json'},
      ),
    );
    return VerifySmsCodeResponse.fromJson(res.data ?? const <String, dynamic>{});
  }

  Future<RefreshResponse> refresh({required String refreshToken}) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '$_baseUrl/v1/auth/refresh',
      data: <String, dynamic>{'refreshToken': refreshToken},
      options: Options(
        headers: const <String, dynamic>{'Content-Type': 'application/json'},
      ),
    );
    return RefreshResponse.fromJson(res.data ?? const <String, dynamic>{});
  }

  Future<void> logout({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _dio.post<void>(
      '$_baseUrl/v1/auth/logout',
      data: <String, dynamic>{'refreshToken': refreshToken},
      options: Options(
        headers: <String, dynamic>{
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
      ),
    );
  }
}

class SendSmsCodeResponse {
  const SendSmsCodeResponse({
    required this.success,
    required this.retryAfterSeconds,
    this.message,
  });

  final bool success;
  final int retryAfterSeconds;
  final String? message;

  factory SendSmsCodeResponse.fromJson(Map<String, dynamic> json) {
    return SendSmsCodeResponse(
      success: json['success'] as bool? ?? false,
      retryAfterSeconds: json['retryAfterSeconds'] as int? ?? 60,
      message: json['message'] as String?,
    );
  }
}

class VerifySmsCodeResponse {
  const VerifySmsCodeResponse({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    required this.expiresAt,
  });

  final String accessToken;
  final String refreshToken;
  final String userId;
  final DateTime expiresAt;

  factory VerifySmsCodeResponse.fromJson(Map<String, dynamic> json) {
    final expiresAtRaw =
        (json['expiresAt'] ?? json['accessTokenExpiresAt'])?.toString().trim();
    final expiresAt = expiresAtRaw != null && expiresAtRaw.isNotEmpty
        ? DateTime.tryParse(expiresAtRaw) ??
            DateTime.now().add(const Duration(minutes: 30))
        : DateTime.now().add(const Duration(minutes: 30));

    return VerifySmsCodeResponse(
      accessToken: (json['accessToken'] ?? '').toString(),
      refreshToken: (json['refreshToken'] ?? '').toString(),
      userId: (json['userId'] ?? '').toString(),
      expiresAt: expiresAt,
    );
  }
}

class RefreshResponse {
  const RefreshResponse({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
  });

  final String accessToken;
  final String refreshToken;
  final DateTime expiresAt;

  factory RefreshResponse.fromJson(Map<String, dynamic> json) {
    final expiresAtRaw =
        (json['expiresAt'] ?? json['accessTokenExpiresAt'])?.toString().trim();
    final expiresAt = expiresAtRaw != null && expiresAtRaw.isNotEmpty
        ? DateTime.tryParse(expiresAtRaw) ??
            DateTime.now().add(const Duration(minutes: 30))
        : DateTime.now().add(const Duration(minutes: 30));

    return RefreshResponse(
      accessToken: (json['accessToken'] ?? '').toString(),
      refreshToken: (json['refreshToken'] ?? '').toString(),
      expiresAt: expiresAt,
    );
  }
}
