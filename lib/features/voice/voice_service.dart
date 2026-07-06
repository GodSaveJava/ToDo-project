import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import 'voice_service_base.dart';

/// 语音交互核心逻辑
///
/// 新增：[preferredLocale] 支持外部传入语言设置（来自 AppSettings.voiceLocale）
/// 识别策略：preferredLocale > 设备中文 locale > 第一个可用 locale
class SystemVoiceService extends VoiceServiceBase {
  SystemVoiceService({this.preferredLocale, this.onFinalText});

  /// 来自 AppSettings.voiceLocale，null 时自动检测
  String? preferredLocale;

  final Future<void> Function(String text)? onFinalText;

  void setPreferredLocale(String? locale) {
    preferredLocale = locale;
  }

  // ===== 插件实例 =====
  // 某些设备会在 stop 后持续报 busy；此时需要重建实例才能恢复。
  stt.SpeechToText _speech = stt.SpeechToText();
  int _speechInstance = 0;

  // ===== 对外状态 =====
  bool _isAvailable = false;
  bool _isListening = false;
  bool _isInitializing = false;
  bool _isToggling = false;
  bool _isRecoveringBusy = false;
  bool _isStarting = false;
  String _currentText = '';
  String _lastFinalText = '';
  String _errorMessage = '';
  String _debugLastError = '';
  DateTime? _lastSessionEndAt;
  int _busyStreak = 0;
  int _celebrationNonce = 0;

  @override
  bool get isAvailable => _isAvailable;
  @override
  bool get isListening => _isListening;
  @override
  bool get isInitializing => _isInitializing;
  bool get isRecoveringBusy => _isRecoveringBusy;
  bool get isStarting => _isStarting;
  @override
  String get currentText => _currentText;
  @override
  String get lastFinalText => _lastFinalText;
  @override
  String get errorMessage => _errorMessage;
  @override
  int get celebrationNonce => _celebrationNonce;
  @override
  String get debugLastError => _debugLastError;

  // ===== 生命周期：初始化 =====
  @override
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

      // 某些设备如果系统没有可用的语音识别服务，initialize 也可能返回 true，
      // 但 locales 为空，后续 listen 会持续 busy/无结果。
      if (_isAvailable) {
        try {
          final locales = await _speech.locales();
          if (locales.isEmpty) {
            _isAvailable = false;
            _errorMessage =
                '系统似乎没有可用的语音识别服务（locale 列表为空）。你可以在系统设置里启用/安装“语音识别/语音输入”服务后再试。';
          }
        } catch (_) {
          // ignore
        }
      }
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
  @override
  Future<void> startListening() async {
    if (_isToggling) return;
    if (_isListening) return;
    if (_isStarting) return;
    if (_isRecoveringBusy) {
      _errorMessage = '我在把麦克风从“忙碌”状态拉回来，稍等 1 秒再按一次～';
      notifyListeners();
      return;
    }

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
      await _ensureFullyStopped();
      await _respectCooldown();
      final locale = await _resolveLocale();

      await _startListen(localeId: locale);
      // 注意：不要在这里把 _isListening 设为 true。
      // speech_to_text 的 listen() 返回很快，但底层 recognizer 可能还没进入 listening，
      // 如果用户立刻松手调用 stop()，部分机型会进入 busy。
      _isStarting = true;
      _busyStreak = 0;
      notifyListeners();
    } catch (e) {
      final raw = e.toString();
      _debugLastError = raw;
      if (_isBusyError(raw)) {
        _busyStreak++;
        _lastSessionEndAt = DateTime.now();
        // busy 处理：先强制停止/重置；连续 busy 则直接重建 SpeechToText 实例
        if (_busyStreak >= 2) {
          await _recreateSpeech();
        } else {
          await _forceResetRecognizer();
        }
        await Future.delayed(Duration(milliseconds: 400 + 400 * _busyStreak));
        try {
          await _ensureFullyStopped();
          await _respectCooldown();
          final locale = await _resolveLocale();
          await _startListen(localeId: locale);
          _isStarting = true;
          notifyListeners();
          return;
        } catch (e2) {
          final raw2 = e2.toString();
          _debugLastError = raw2;
          _errorMessage = _mapErrorToWarmMessage(raw2);
        }
      } else {
        _errorMessage = _mapErrorToWarmMessage(raw);
      }
      if (kDebugMode) print('Speech listen error: $e');
      notifyListeners();
    } finally {
      _isToggling = false;
    }
  }

  @override
  Future<void> stopListening() async {
    if (_isToggling) return;
    _isToggling = true;

    // 仅当底层 recognizer 已经真的在 listening 时才 stop；
    // 如果仍处于“刚发起但未进入 listening”的 starting 阶段，使用 cancel 更安全。
    if (_speech.isListening) {
      try {
        // stop 会触发最终结果回调；不要再紧跟 cancel（部分机型会更容易 busy）
        await _speech.stop();
      } catch (e) {
        if (kDebugMode) print('Speech stop error: $e');
      }
    } else if (_isStarting) {
      try {
        await _speech.cancel();
      } catch (e) {
        if (kDebugMode) print('Speech cancel(starting) error: $e');
      }
    }

    _isListening = false;
    _isStarting = false;
    await _finalizeCurrentText();
    _lastSessionEndAt = DateTime.now();
    _isToggling = false;
    notifyListeners();
  }

  @override
  Future<void> cancelListening() async {
    if (_isToggling) return;
    _isToggling = true;

    final shouldCancel = _isListening || _isStarting || _speech.isListening;
    if (shouldCancel) {
      try {
        await _speech.cancel();
      } catch (e) {
        if (kDebugMode) print('Speech cancel error: $e');
      }
    }

    _isListening = false;
    _isStarting = false;
    _currentText = '';
    _lastSessionEndAt = DateTime.now();
    _isToggling = false;
    notifyListeners();
  }

  // ===== 消息固化 =====
  Future<void> _finalizeCurrentText() async {
    final text = _currentText.trim();
    _currentText = '';
    if (text.length < 2) return;
    _lastFinalText = text;
    await onFinalText?.call(text);
    _celebrationNonce++;
    notifyListeners();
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
          (l) => l.localeId.toLowerCase() == pref.toLowerCase(),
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
      _isStarting = false;
      _isListening = true;
      notifyListeners();
    } else if (status == 'notListening') {
      _isListening = false;
      _isStarting = false;
      _lastSessionEndAt = DateTime.now();
      notifyListeners();
    } else if (status == 'done') {
      _isListening = false;
      _isStarting = false;
      _lastSessionEndAt = DateTime.now();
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
    _isStarting = false;
    _lastSessionEndAt = DateTime.now();
    notifyListeners();

    if (_isBusyError(_debugLastError)) {
      _busyStreak++;
      _recoverFromBusy();
    } else {
      _busyStreak = 0;
    }
  }

  String _mapErrorToWarmMessage(String raw) {
    final s = raw.toLowerCase();
    if (s.contains('permission')) return '我想用一下麦克风～你可以去设置里把权限打开吗？';
    if (s.contains('network')) return '网络有点不稳，我们先深呼吸一下再试～';
    if (s.contains('error_speech_timeout') || s.contains('timeout')) {
      return '我刚刚没听清～再说一遍也可以的';
    }
    if (_isBusyError(s)) {
      return '麦克风好像在忙～你等 1 秒再按一次试试？（如果一直忙：可能是系统语音识别服务被占用/不可用）';
    }
    if (raw.trim().isEmpty) return '刚刚有点小插曲，我们再试一次？';
    return '我这边有点卡住了：$raw';
  }

  bool _isBusyError(String raw) {
    final s = raw.toLowerCase();
    return s.contains('error_busy') ||
        s.contains('recognizer_busy') ||
        (s.contains('busy') && s.contains('error'));
  }

  Future<void> _respectCooldown() async {
    final end = _lastSessionEndAt;
    if (end == null) return;
    final elapsed = DateTime.now().difference(end);
    // 某些系统释放 recognizer 需要一点时间
    const minGap = Duration(milliseconds: 900);
    if (elapsed < minGap) {
      await Future.delayed(minGap - elapsed);
    }
  }

  Future<void> _ensureFullyStopped() async {
    // 尽量把系统 recognizer 从任何状态拉回到 idle，减少 busy 概率
    if (_speech.isListening) {
      try {
        await _speech.stop();
      } catch (_) {}
    }
    // 注意：部分机型在非必要时调用 cancel 反而更容易进入 busy。
    // 仅在 busy 恢复/连续错误时才主动 cancel。
    if (_isRecoveringBusy || _busyStreak > 0) {
      try {
        await _speech.cancel();
      } catch (_) {}
    }
  }

  Future<void> _startListen({required String? localeId}) async {
    await _speech.listen(
      onResult: (result) {
        _currentText = result.recognizedWords;
        notifyListeners();
      },
      // 设定 listenFor/pauseFor，避免部分设备秒退 done
      listenFor: const Duration(seconds: 20),
      pauseFor: const Duration(seconds: 2),
      listenOptions: stt.SpeechListenOptions(
        // 某些机型对 dictation 支持不稳定，优先用系统默认模式
        listenMode: stt.ListenMode.deviceDefault,
        partialResults: true,
        // busy 错误时让我们自己做恢复；避免插件内部 cancel 导致“忙上加忙”
        cancelOnError: false,
      ),
      localeId: localeId,
    );
  }

  Future<void> _forceResetRecognizer() async {
    try {
      await _speech.cancel();
    } catch (_) {}
    try {
      await _speech.stop();
    } catch (_) {}

    // 某些机型 busy 后需要重新 initialize 才会恢复
    try {
      _isAvailable = await _speech.initialize(
        onStatus: _handleStatus,
        onError: _handleError,
      );
    } catch (_) {
      // ignore
    }
  }

  Future<void> _recreateSpeech() async {
    try {
      await _speech.cancel();
    } catch (_) {}
    try {
      await _speech.stop();
    } catch (_) {}

    _speechInstance++;
    _speech = stt.SpeechToText();
    _isAvailable = false;
    _isInitializing = false;

    if (kDebugMode) {
      // ignore: avoid_print
      print('Speech recreate instance=$_speechInstance');
    }
    await init();
  }

  void _recoverFromBusy() {
    if (_isRecoveringBusy) return;
    _isRecoveringBusy = true;
    notifyListeners();

    Future<void>(() async {
      try {
        if (kDebugMode) {
          // ignore: avoid_print
          print('Speech busy recovery start (streak=$_busyStreak)');
        }

        // 给系统一点时间释放 recognizer
        await Future.delayed(const Duration(milliseconds: 650));

        if (_busyStreak >= 2) {
          await _recreateSpeech();
        } else {
          await _forceResetRecognizer();
        }
        await _ensureFullyStopped();

        if (kDebugMode) {
          // ignore: avoid_print
          print('Speech busy recovery done (available=$_isAvailable)');
        }
      } catch (e) {
        if (kDebugMode) {
          // ignore: avoid_print
          print('Speech busy recovery error: $e');
        }
      } finally {
        _isRecoveringBusy = false;
        notifyListeners();
      }
    });
  }
}
