import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../auth/auth_controller.dart';
import 'asr_api.dart';
import 'voice_service_base.dart';

class CloudVoiceService extends VoiceServiceBase {
  CloudVoiceService({
    required AuthController authController,
    required this.onFinalText,
    this.preferredLocale,
    AsrApi? api,
  })  : _auth = authController,
        _api = api ?? AsrApi();

  final AuthController _auth;
  final AsrApi _api;
  final void Function(String text)? onFinalText;

  final AudioRecorder _recorder = AudioRecorder();

  String? preferredLocale;

  void setPreferredLocale(String? locale) {
    preferredLocale = locale;
  }

  bool _isAvailable = true;
  bool _isListening = false;
  bool _isInitializing = false;
  String _currentText = '';
  String _errorMessage = '';
  String _debugLastError = '';
  int _celebrationNonce = 0;

  String? _currentPath;
  DateTime? _recordStartAt;

  @override
  bool get isAvailable => _isAvailable;

  @override
  bool get isListening => _isListening;

  @override
  bool get isInitializing => _isInitializing;

  @override
  String get currentText => _currentText;

  @override
  String get errorMessage => _errorMessage;

  @override
  int get celebrationNonce => _celebrationNonce;

  @override
  String get debugLastError => _debugLastError;

  @override
  Future<void> init() async {
    if (_isInitializing) return;
    _isInitializing = true;
    _errorMessage = '';
    notifyListeners();

    try {
      final ok = await _recorder.hasPermission();
      _isAvailable = ok;
      if (!ok) {
        _errorMessage = '我想用一下麦克风～你可以去设置里把权限打开吗？';
      }
    } catch (e) {
      _isAvailable = false;
      _debugLastError = e.toString();
      _errorMessage = '麦克风初始化失败，请稍后再试。';
      if (kDebugMode) {
        // ignore: avoid_print
        print('CloudVoice init error: $e');
      }
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _recorder.dispose();
    super.dispose();
  }

  @override
  Future<void> startListening() async {
    if (_isListening) return;
    _errorMessage = '';
    _debugLastError = '';

    if (!_auth.isAuthenticated || _auth.session == null) {
      _errorMessage = '需要先登录后才能使用语音输入哦～';
      notifyListeners();
      return;
    }

    if (!_isAvailable) {
      await init();
      if (!_isAvailable) return;
    }

    _isListening = true;
    _currentText = '';
    notifyListeners();

    try {
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}${Platform.pathSeparator}voice_${DateTime.now().millisecondsSinceEpoch}.pcm',
      );
      _currentPath = file.path;
      _recordStartAt = DateTime.now();

      const config = RecordConfig(
        // 腾讯云 FlashRecognition 官方示例使用 pcm；比 wav（带 header）更稳。
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      );
      await _recorder.start(config, path: file.path);
    } catch (e) {
      _debugLastError = e.toString();
      _errorMessage = '开始录音失败，请稍后再试。';
      _isListening = false;
      _recordStartAt = null;
      notifyListeners();
      if (kDebugMode) {
        // ignore: avoid_print
        print('CloudVoice start error: $e');
      }
    }
  }

  @override
  Future<void> stopListening() async {
    if (!_isListening) return;

    try {
      final path = await _recorder.stop();
      final p = path ?? _currentPath;
      final startAt = _recordStartAt;
      _recordStartAt = null;
      if (p == null || p.isEmpty) {
        _errorMessage = '我刚刚没录到声音～再按住说一次也可以的。';
        _isListening = false;
        notifyListeners();
        return;
      }

      final file = File(p);
      if (!await file.exists()) {
        _errorMessage = '我刚刚没录到声音～再按住说一次也可以的。';
        _isListening = false;
        notifyListeners();
        return;
      }

      if (startAt != null) {
        final elapsed = DateTime.now().difference(startAt);
        if (elapsed < const Duration(milliseconds: 900)) {
          _errorMessage = '我听到了但有点太短啦～按住说 1 秒以上会更准哦。';
          _currentText = '';
          _isListening = false;
          notifyListeners();
          return;
        }
      }

      _currentText = '正在识别…';
      notifyListeners();

      final accessToken = _auth.session?.accessToken ?? '';
      final engineType = _resolveEngineType();
      final res = await _api.transcribe(
        accessToken: accessToken,
        file: file,
        engineType: engineType,
        format: 'pcm',
      );

      final text = res.text.trim();
      if (text.isEmpty) {
        _errorMessage = '我这次没听清～换个说法也可以的。';
        _currentText = '';
        _isListening = false;
        notifyListeners();
        return;
      }

      _currentText = '';
      _isListening = false;
      notifyListeners();

      try {
        if (!_auth.isAuthenticated) {
          _errorMessage = '我听到了，但你刚好退出登录了～重新登录后我再帮你记下来。';
          notifyListeners();
          return;
        }
        onFinalText?.call(text);
        _celebrationNonce++;
        notifyListeners();
      } catch (e) {
        final raw = e.toString();
        _debugLastError = raw;
        final isDisposed =
            raw.contains('ChatController was used after being disposed');
        if (isDisposed) {
          // 轻量重试一次：有些情况下 ChatController 正在重建，稍等一下就能拿到新实例
          await Future.delayed(const Duration(milliseconds: 180));
          try {
            if (_auth.isAuthenticated) {
              onFinalText?.call(text);
              _celebrationNonce++;
              notifyListeners();
              return;
            }
          } catch (e2) {
            _debugLastError = e2.toString();
            // fall through
          }
        }

        if (isDisposed) {
          _errorMessage =
              '我刚刚识别到了：$text\n但聊天模块刚好在重启/切换账号～你再按一次我就能帮你记进聊天里。';
        } else {
          _errorMessage = '我刚刚识别到了：$text\n但写入聊天时出了点小问题，我们再试一次？';
        }
        notifyListeners();
        if (kDebugMode) {
          // ignore: avoid_print
          print('CloudVoice onFinalText error: $e');
        }
      }
    } catch (e) {
      _debugLastError = e.toString();
      if (e is DioException && e.response?.statusCode == 401) {
        _errorMessage =
            '登录态失效了（常见于后端重启/密钥变更）。我先帮你退出，你重新登录后再试～';
        // 立刻清掉本地会话，回到登录页，避免用户一直撞 401。
        await _auth.clearLocalSession();
      } else {
        _errorMessage = '语音识别失败了，我们再试一次？';
      }
      _currentText = '';
      _isListening = false;
      _recordStartAt = null;
      notifyListeners();
      if (kDebugMode) {
        // ignore: avoid_print
        print('CloudVoice stop/transcribe error: $e');
      }
    } finally {
      _currentPath = null;
    }
  }

  @override
  Future<void> cancelListening() async {
    if (!_isListening) return;
    try {
      await _recorder.cancel();
    } catch (_) {
      // ignore
    }
    _currentPath = null;
    _currentText = '';
    _isListening = false;
    notifyListeners();
  }

  String _resolveEngineType() {
    final raw = (preferredLocale ?? '').trim().toLowerCase();
    if (raw.startsWith('en')) return '16k_en';
    return '16k_zh';
  }
}
