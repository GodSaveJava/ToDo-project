import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'auth_api.dart';
import 'auth_secure_storage.dart';
import 'models/auth_send_code_result.dart';
import 'models/auth_session.dart';
import 'models/auth_verify_result.dart';

class AuthController extends ChangeNotifier {
  AuthController({
    required AuthApi api,
    required AuthSecureStorage secureStorage,
  })  : _api = api,
        _secureStorage = secureStorage;

  final AuthApi _api;
  final AuthSecureStorage _secureStorage;

  AuthSession? _session;
  bool _isInitialized = false;
  bool _isSendingCode = false;
  bool _isVerifying = false;
  bool _isSigningOut = false;
  String _errorMessage = '';

  AuthSession? get session => _session;
  bool get isInitialized => _isInitialized;
  bool get isAuthenticated => _session != null;
  bool get isSendingCode => _isSendingCode;
  bool get isVerifying => _isVerifying;
  bool get isSigningOut => _isSigningOut;
  String get errorMessage => _errorMessage;

  Future<void> init() async {
    if (_isInitialized) return;
    _session = await _secureStorage.loadSession();
    _isInitialized = true;
    notifyListeners();
  }

  Future<AuthSendCodeResult> sendSmsCode({required String phone}) async {
    _errorMessage = '';
    _isSendingCode = true;
    notifyListeners();

    try {
      final res = await _api.sendSmsCode(phone: phone);
      return AuthSendCodeResult(
        success: res.success,
        message: res.message ?? (res.success ? '验证码已发送' : '发送失败，请稍后再试'),
        retryAfterSeconds: res.retryAfterSeconds,
      );
    } catch (e) {
      _errorMessage = _readBackendError(e) ?? '发送失败，请稍后再试';
      notifyListeners();
      return const AuthSendCodeResult(
        success: false,
        message: '发送失败，请稍后再试',
        retryAfterSeconds: 60,
      );
    } finally {
      _isSendingCode = false;
      notifyListeners();
    }
  }

  Future<AuthVerifyResult> verifyCode({
    required String phone,
    required String code,
  }) async {
    _errorMessage = '';
    _isVerifying = true;
    notifyListeners();

    try {
      final res = await _api.verifySmsCode(phone: phone, code: code);
      final session = AuthSession(
        accessToken: res.accessToken,
        refreshToken: res.refreshToken,
        userId: res.userId,
        phone: phone,
        expiresAt: res.expiresAt,
      );

      _session = session;
      await _secureStorage.saveSession(session);
      _isVerifying = false;
      notifyListeners();
      return AuthVerifyResult(
        success: true,
        message: '登录成功',
        session: session,
      );
    } catch (e) {
      _errorMessage = _readBackendError(e) ?? '验证码错误或已过期';
      notifyListeners();
      return const AuthVerifyResult(
        success: false,
        message: '验证码错误或已过期',
      );
    } finally {
      _isVerifying = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    if (_isSigningOut) return;

    _isSigningOut = true;
    _errorMessage = '';
    notifyListeners();

    final current = _session;
    if (current != null) {
      try {
        await _api.logout(
          accessToken: current.accessToken,
          refreshToken: current.refreshToken,
        );
      } catch (_) {
        // 忽略网络问题：本地仍然清会话
      }
    }

    await _secureStorage.clearSession();
    _session = null;
    _isSigningOut = false;
    notifyListeners();
  }

  /// 仅清理本地登录态（不会请求后端）。
  ///
  /// 用于：后端重启（memory 模式）/JWT_SECRET 变更等导致 token 失效时，
  /// 直接把用户带回登录页，避免持续 401。
  Future<void> clearLocalSession() async {
    _errorMessage = '';
    await _secureStorage.clearSession();
    _session = null;
    notifyListeners();
  }

  String? _readBackendError(Object e) {
    if (e is DioException) {
      if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout) {
        return '连接不到后端服务。请确认：后端已启动 + 已执行 adb reverse tcp:8080 tcp:8080。';
      }

      final data = e.response?.data;
      if (data is Map<String, dynamic>) {
        final msg = data['error']?.toString().trim();
        if (msg != null && msg.isNotEmpty) return msg;
      }
      final msg = e.message?.trim();
      if (msg != null && msg.isNotEmpty) return msg;
    }
    return null;
  }
}
