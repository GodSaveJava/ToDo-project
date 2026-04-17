import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

/// 语音交互核心逻辑
///
/// 新增：[preferredLocale] 支持外部传入语言设置（来自 AppSettings.voiceLocale）
/// 识别策略：preferredLocale > 设备中文 locale > 第一个可用 locale
class VoiceService extends ChangeNotifier {
  VoiceService({
    this.preferredLocale,
    this.onFinalText,
  }) {
    _speech = stt.SpeechToText();
  }

  /// 来自 AppSettings.voiceLocale，null 时自动检测
  String? preferredLocale;

  final void Function(String text)? onFinalText;

  void setPreferredLocale(String? locale) {
    preferredLocale = locale;
  }

  // ===== 插件实例 =====
  late final stt.SpeechToText _speech;

  // ===== 对外状态 =====
  bool _isAvailable = false;
  bool _isListening = false;
  bool _isInitializing = false;
  bool _isToggling = false;
  String _currentText = '';
  String _errorMessage = '';
  String _debugLastError = '';
  int _celebrationNonce = 0;

  bool get isAvailable => _isAvailable;
  bool get isListening => _isListening;
  bool get isInitializing => _isInitializing;
  String get currentText => _currentText;
  String get errorMessage => _errorMessage;
  int get celebrationNonce => _celebrationNonce;
  String get debugLastError => _debugLastError;

  // ===== 生命周期：初始化 =====
  Future<void> init() async {
    if (_isInitializing || _isAvailable) return;

    _isInitializing = true;
    _errorMessage = '';
    notifyListeners();

    try {
      _isAvailable = await _speech.initialize(
        onStatus: _handleStatus,
        onError: _handleError,
      );
    } catch (e) {
      _isAvailable = false;
      _errorMessage = '初始化语音失败，请稍后再试';
      if (kDebugMode) print('Speech init error: $e');
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    // 尽量释放系统识别器，避免下次进入仍然 busy
    try {
      _speech.cancel();
    } catch (_) {}
    super.dispose();
  }

  // ===== 核心交互 =====
  Future<void> startListening() async {
    if (_isToggling) return;
    if (_isListening) return;

    _isToggling = true;
    if (!_isAvailable) {
      await init();
      if (!_isAvailable) {
        _errorMessage = '你的设备似乎暂时不支持语音识别，我们先用文字聊也可以～';
        _isToggling = false;
        notifyListeners();
        return;
      }
    }

    _currentText = '';
    _errorMessage = '';
    notifyListeners();

    try {
      final locale = await _resolveLocale();

      // 某些机型/系统容易出现 recognizer busy：先 cancel 一下再 listen 会更稳。
      try {
        await _speech.cancel();
      } catch (_) {}

      await _speech.listen(
        onResult: (result) {
          _currentText = result.recognizedWords;
          notifyListeners();
        },
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.deviceDefault,
          partialResults: true,
          cancelOnError: true,
        ),
        localeId: locale,
      );
      _isListening = true;
      notifyListeners();
    } catch (e) {
      final raw = e.toString();
      _debugLastError = raw;
      _errorMessage = _mapErrorToWarmMessage(raw);
      if (kDebugMode) print('Speech listen error: $e');
      notifyListeners();
    } finally {
      _isToggling = false;
    }
  }

  Future<void> stopListening() async {
    if (_isToggling) return;
    _isToggling = true;

    final shouldStop = _isListening || _speech.isListening;
    if (shouldStop) {
      try {
        await _speech.stop();
      } catch (e) {
        if (kDebugMode) print('Speech stop error: $e');
      }
    }

    _isListening = false;
    _finalizeCurrentText();
    _isToggling = false;
    notifyListeners();
  }

  Future<void> cancelListening() async {
    if (_isToggling) return;
    _isToggling = true;

    final shouldCancel = _isListening || _speech.isListening;
    if (shouldCancel) {
      try {
        await _speech.cancel();
      } catch (e) {
        if (kDebugMode) print('Speech cancel error: $e');
      }
    }

    _isListening = false;
    _currentText = '';
    _isToggling = false;
    notifyListeners();
  }

  // ===== 消息固化 =====
  void _finalizeCurrentText() {
    final text = _currentText.trim();
    _currentText = '';
    if (text.length < 2) return;
    onFinalText?.call(text);
    _celebrationNonce++;
  }

  // ===== locale 解析策略 =====
  /// 优先级：用户设置 > 设备中文 locale > 第一个可用
  Future<String?> _resolveLocale() async {
    try {
      final locales = await _speech.locales();
      if (locales.isEmpty) return null;

      // 1. 用户手动设置的 locale
      final pref = preferredLocale?.trim();
      if (pref != null && pref.isNotEmpty && pref.toLowerCase() != 'auto') {
        final match = locales.where(
          (l) => l.localeId.toLowerCase() ==
              pref.toLowerCase(),
        );
        if (match.isNotEmpty) return match.first.localeId;
      }

      // 2. 优先找中文
      final zh = locales.where(
        (l) => l.localeId.toLowerCase().startsWith('zh'),
      );
      if (zh.isNotEmpty) return zh.first.localeId;

      // 3. 回退到第一个
      return locales.first.localeId;
    } catch (_) {
      return null;
    }
  }

  // ===== 插件回调 =====
  void _handleStatus(String status) {
    if (kDebugMode) {
      // ignore: avoid_print
      print('Speech status: $status (isListening=${_speech.isListening})');
    }
    if (status == 'listening') {
      _isListening = true;
      notifyListeners();
    } else if (status == 'notListening') {
      _isListening = false;
      notifyListeners();
    }
  }

  void _handleError(dynamic error) {
    final raw = (error is String) ? error : (error?.errorMsg ?? "");
    _debugLastError = raw.toString();
    if (kDebugMode) {
      // ignore: avoid_print
      print('Speech onError: $_debugLastError');
    }
    _errorMessage = _mapErrorToWarmMessage(_debugLastError);
    _isListening = false;
    notifyListeners();
  }

  String _mapErrorToWarmMessage(String raw) {
    final s = raw.toLowerCase();
    if (s.contains('permission')) return '我想用一下麦克风～你可以去设置里把权限打开吗？';
    if (s.contains('network')) return '网络有点不稳，我们先深呼吸一下再试～';
    if (s.contains('error_speech_timeout') || s.contains('timeout')) return '我刚刚没听清～再说一遍也可以的';
    if (s.contains('busy') || s.contains('recognizer_busy')) {
      return '麦克风好像在忙～你松开再按一次试试？（如果还不行，可能是系统语音服务被占用）';
    }
    if (raw.trim().isEmpty) return '刚刚有点小插曲，我们再试一次？';
    return '我这边有点卡住了：$raw';
  }
}
