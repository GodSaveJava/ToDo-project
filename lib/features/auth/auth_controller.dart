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
  bool _isRefreshing = false;
  Future<AuthSession?>? _refreshingFuture;
  String _errorMessage = '';

  AuthSession? get session => _session;
  bool get isInitialized => _isInitialized;
  bool get isAuthenticated => _session != null;
  bool get isSendingCode => _isSendingCode;
  bool get isVerifying => _isVerifying;
  bool get isSigningOut => _isSigningOut;
  bool get isRefreshing => _isRefreshing;
  String get errorMessage => _errorMessage;

  Future<void> init() async {
    if (_isInitialized) return;
    _session = await _secureStorage.loadSession();
    _isInitialized = true;
    notifyListeners();
  }

  /// 获取一个“尽量有效”的 access token：若即将过期则自动 refresh。
  ///
  /// - 若 refresh 失败会清空本地会话（回到登录页），避免进入持续 401。
  Future<String?> getValidAccessToken({
    Duration minTtl = const Duration(seconds: 30),
  }) async {
    final current = _session;
    if (current == null) return null;

    final exp = current.expiresAt;
    if (exp == null) {
      // 没有 expiresAt 的旧会话：先直接用，遇到 401 再刷新/清理。
      return current.accessToken;
    }

    final now = DateTime.now().toUtc();
    if (now.isBefore(exp.toUtc().subtract(minTtl))) {
      return current.accessToken;
    }

    final refreshed = await _refreshSession();
    return refreshed?.accessToken;
  }

  /// 遇到 401 时可调用：强制 refresh 一次；失败则清本地会话。
  Future<String?> refreshAccessToken() async {
    final refreshed = await _refreshSession(force: true);
    return refreshed?.accessToken;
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
    _isRefreshing = false;
    _refreshingFuture = null;
    notifyListeners();
  }

  /// 仅清理本地登录态（不会请求后端）。
  ///
  /// 用于：后端重启（memory 模式）、JWT_SECRET 变更等导致 token 失效时，
  /// 直接把用户带回登录页，避免持续 401。
  Future<void> clearLocalSession() async {
    _errorMessage = '';
    await _secureStorage.clearSession();
    _session = null;
    _isRefreshing = false;
    _refreshingFuture = null;
    notifyListeners();
  }

  Future<AuthSession?> _refreshSession({bool force = false}) async {
    final current = _session;
    if (current == null) return null;

    if (!force) {
      final existing = _refreshingFuture;
      if (existing != null) return existing;
    }

    _isRefreshing = true;
    notifyListeners();

    final fut = () async {
      try {
        final res = await _api.refresh(refreshToken: current.refreshToken);
        final next = AuthSession(
          accessToken: res.accessToken,
          refreshToken: res.refreshToken,
          userId: current.userId,
          phone: current.phone,
          expiresAt: res.expiresAt,
        );
        _session = next;
        await _secureStorage.saveSession(next);
        return next;
      } catch (e) {
        // refresh 失败：清空本地会话，避免持续 401
        _errorMessage = _readBackendError(e) ?? '登录状态已失效，请重新登录';
        await _secureStorage.clearSession();
        _session = null;
        return null;
      } finally {
        _isRefreshing = false;
        _refreshingFuture = null;
        notifyListeners();
      }
    }();

    _refreshingFuture = fut;
    return fut;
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

