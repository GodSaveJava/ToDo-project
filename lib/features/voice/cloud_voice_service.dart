import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../core/env/env_config.dart';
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

  WebSocket? _ws;
  StreamSubscription<dynamic>? _wsSub;
  Timer? _pumpTimer;
  RandomAccessFile? _readFile;
  int _readOffset = 0;
  final _ByteQueue _buffer = _ByteQueue();
  bool _wsReady = false;
  bool _wsEnded = false;
  Completer<void>? _wsReadyCompleter;
  String _latestResultText = '';
  final bool _preferStreaming = true;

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
    _pumpTimer?.cancel();
    _pumpTimer = null;
    _wsSub?.cancel();
    _wsSub = null;
    _closeWs();
    _closeReadFile();
    _recorder.dispose();
    super.dispose();
  }

  @override
  Future<void> startListening() async {
    if (_isListening) return;
    _errorMessage = '';
    _debugLastError = '';
    _latestResultText = '';
    _debugLog('startListening auth=${_auth.isAuthenticated}');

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
    _wsReady = false;
    _wsEnded = false;
    _buffer.clear();
    _readOffset = 0;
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
      _debugLog(
          'recorder started file=${file.uri.pathSegments.isNotEmpty ? file.uri.pathSegments.last : 'voice.pcm'}');

      if (_preferStreaming) {
        final ok = await _tryStartStreaming(file: file);
        if (!ok) {
          _stopStreamingIfAny(flush: false);
        }
      }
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
      _debugLog('stopListening wsReady=$_wsReady');
      final path = await _recorder.stop();
      final p = path ?? _currentPath;
      final startAt = _recordStartAt;
      _recordStartAt = null;
      if (p == null || p.isEmpty) {
        _errorMessage = '我刚刚没录到声音～再按住说一次也可以的。';
        _isListening = false;
        _errorMessage = '我听到了，但你刚好退出登录了～重新登录后我再帮你记下来。';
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
        _debugLog('recorded ms=${elapsed.inMilliseconds}');
        if (elapsed < const Duration(milliseconds: 900)) {
          _errorMessage = '我听到了但有点太短啦～按住说 1 秒以上会更准哦。';
          _currentText = '';
          _isListening = false;
          _stopStreamingIfAny(flush: false);
          notifyListeners();
          return;
        }
      }

      _currentText = '正在识别…';
      notifyListeners();

      if (_ws != null && _wsReady) {
        _isListening = false;
        notifyListeners();
        await _stopStreamingIfAny(flush: true);
        return;
      }

      _debugLog('fallback HTTP bytes=${await file.length()}');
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
        _stopStreamingIfAny(flush: false);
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
          _errorMessage = '我刚刚识别到了：$text\n但聊天模块刚好在重启/切换账号～你再按一次我就能帮你记进聊天里。';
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
        _errorMessage = '登录态失效了（常见于后端重启/密钥变更）。我先帮你退出，你重新登录后再试～';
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
    _stopStreamingIfAny(flush: false);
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

  Future<bool> _tryStartStreaming({required File file}) async {
    final accessToken = _auth.session?.accessToken ?? '';
    if (accessToken.trim().isEmpty) return false;

    final wsUrl = _backendWsUrl('/v1/asr/stream');
    try {
      _ws = await WebSocket.connect(
        wsUrl,
        headers: <String, dynamic>{'Authorization': 'Bearer $accessToken'},
      );
    } catch (e) {
      _debugLastError = e.toString();
      if (kDebugMode) {
        // ignore: avoid_print
        print('CloudVoice ws connect error: $e');
      }
      return false;
    }

    try {
      _readFile = await file.open(mode: FileMode.read);
      _readOffset = 0;
    } catch (e) {
      _debugLastError = e.toString();
      _closeWs();
      return false;
    }

    _wsReadyCompleter = Completer<void>();

    _wsSub = _ws!.listen(
      _handleWsMessage,
      onError: (Object e, StackTrace st) {
        _debugLastError = e.toString();
        _debugLog('streaming ws error: $e');
        _errorMessage = '璇煶鏈嶅姟鏆傛椂涓嶇ǔ锛屾垜浠啀璇曚竴娆★紵';
        _errorMessage = '语音服务暂时不稳，我们再试一次？';
        _stopStreamingIfAny(flush: false);
        _errorMessage = '语音服务暂时不稳，我们再试一次？';
        notifyListeners();
      },
      onDone: () {
        _wsEnded = true;
        _wsReady = false;
      },
      cancelOnError: true,
    );

    final engineType = _resolveEngineType();
    _ws!.add(jsonEncode(<String, dynamic>{
      'type': 'start',
      'engineType': engineType,
      'format': 'pcm',
      'needVad': 1,
      'filterPunc': 0,
    }));

    _pumpTimer?.cancel();
    _pumpTimer = Timer.periodic(const Duration(milliseconds: 40), (_) {
      unawaited(_pumpStreaming());
    });

    try {
      await _wsReadyCompleter!.future
          .timeout(const Duration(milliseconds: 900));
    } catch (_) {
      // 没 ready：可能后端/网络问题，回退到 HTTP
      return false;
    }

    return _ws != null && _wsReady;
  }

  Future<void> _pumpStreaming() async {
    final ws = _ws;
    final raf = _readFile;
    if (ws == null || raf == null) return;
    if (_wsEnded) return;

    try {
      final len = await raf.length();
      if (len > _readOffset) {
        await raf.setPosition(_readOffset);
        final chunk = await raf.read(len - _readOffset);
        _readOffset = len;
        if (chunk.isNotEmpty) _buffer.add(chunk);
      }

      if (!_wsReady) return;

      const frameBytes = 1280; // 16k PCM 40ms
      if (_buffer.length < frameBytes) return;
      final frame = _buffer.popFront(frameBytes);
      ws.add(frame);
    } catch (e) {
      _debugLastError = e.toString();
      if (kDebugMode) {
        // ignore: avoid_print
        print('CloudVoice pump error: $e');
      }
      _errorMessage = '我刚刚发语音时有点小波动，我们再试一次？';
      _stopStreamingIfAny(flush: false);
      notifyListeners();
    }
  }

  Future<void> _stopStreamingIfAny({required bool flush}) async {
    _pumpTimer?.cancel();
    _pumpTimer = null;

    if (!flush) {
      _wsEnded = true;
      _closeReadFile();
      _closeWs();
      _buffer.clear();
      _wsReadyCompleter = null;
      return;
    }

    final ws = _ws;
    final raf = _readFile;
    if (ws == null || raf == null) {
      _wsEnded = true;
      _closeReadFile();
      _closeWs();
      _buffer.clear();
      _wsReadyCompleter = null;
      return;
    }

    // stop 后再补读一次尾部
    try {
      final len = await raf.length();
      if (len > _readOffset) {
        await raf.setPosition(_readOffset);
        final tail = await raf.read(len - _readOffset);
        _readOffset = len;
        if (tail.isNotEmpty) _buffer.add(tail);
      }
    } catch (_) {}

    // 发送剩余帧（按 40ms 节奏，避免超速导致上游报错）
    const frameBytes = 1280;
    int frames = 0;
    while (_buffer.length >= frameBytes && frames < 250) {
      ws.add(_buffer.popFront(frameBytes));
      frames++;
      await Future.delayed(const Duration(milliseconds: 40));
    }

    try {
      ws.add(jsonEncode(<String, dynamic>{'type': 'end'}));
    } catch (_) {}

    // 等待 final；超时就强制关闭，避免资源泄露。
    try {
      await ws.done.timeout(const Duration(seconds: 6));
    } catch (_) {
      // timeout / already closed
    }
    if (_ws != null) {
      _wsEnded = true;
      _closeReadFile();
      _closeWs();
      _buffer.clear();
      _wsReadyCompleter = null;
    }
  }

  void _handleWsMessage(dynamic event) {
    if (event is! String) return;
    Map<String, dynamic> m;
    try {
      m = jsonDecode(event) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    final type = (m['type'] ?? '').toString();
    if (type == 'ready') {
      _debugLog('ws ready');
      _wsReady = true;
      final c = _wsReadyCompleter;
      if (c != null && !c.isCompleted) {
        c.complete();
      }
      _wsReadyCompleter = null;
      return;
    }
    if (type == 'result') {
      final text = (m['text'] ?? '').toString();
      if (text.trim().isNotEmpty) {
        _latestResultText = text;
        _currentText = text;
        notifyListeners();
      }
      return;
    }
    if (type == 'error') {
      _debugLog('ws error from server');
      _errorMessage = '我这次没听清～换个说法也可以的。';
      _wsEnded = true;
      _wsReady = false;
      _closeReadFile();
      _closeWs();
      _buffer.clear();
      _wsReadyCompleter = null;
      _currentText = '';
      _isListening = false;
      final code = m['code'];
      final msg = (m['message'] ?? '').toString().trim();
      _debugLastError = 'ws error code=$code message=$msg';
      _debugLog(_debugLastError);
      _errorMessage = '我这次没听清～换个说法也可以的。';
      if (kDebugMode && (code != null || msg.isNotEmpty)) {
        _errorMessage = '我这次没听清～换个说法也可以的。\n(调试：code=$code msg=$msg)';
      }
      notifyListeners();
      return;
    }
    if (type == 'final') {
      final text = _latestResultText.trim();
      if (text.isEmpty) {
        _errorMessage = '鎴戣繖娆℃病鍚竻锝炴崲涓娉曚篃鍙互鐨勩€?';
        _currentText = '';
        _errorMessage = '我这次没听清～换个说法也可以的。';
        _isListening = false;
        _errorMessage = '我这次没听清～换个说法也可以的。';
        _errorMessage = '我听到了，但你刚好退出登录了～重新登录后我再帮你记下来。';
        notifyListeners();
        return;
      }
      unawaited(_deliverFinalText(text));
    }
  }

  Future<void> _deliverFinalText(String text) async {
    _currentText = '';
    _isListening = false;
    notifyListeners();

    try {
      if (!_auth.isAuthenticated) {
        _errorMessage = '鎴戝惉鍒颁簡锛屼絾浣犲垰濂介€€鍑虹櫥褰曚簡锝為噸鏂扮櫥褰曞悗鎴戝啀甯綘璁颁笅鏉ャ€?';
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
        }
      }

      if (isDisposed) {
        _errorMessage =
            '鎴戝垰鍒氳瘑鍒埌浜嗭細$text\n浣嗚亰澶╂ā鍧楀垰濂藉湪閲嶅惎/鍒囨崲璐﹀彿锝炰綘鍐嶆寜涓€娆℃垜灏辫兘甯綘璁拌繘鑱婂ぉ閲屻€?';
      } else {
        _errorMessage = '鎴戝垰鍒氳瘑鍒埌浜嗭細$text\n浣嗗啓鍏ヨ亰澶╂椂鍑轰簡鐐瑰皬闂锛屾垜浠啀璇曚竴娆★紵';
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
    } finally {
      _wsEnded = true;
      _wsReady = false;
      _closeReadFile();
      _closeWs();
      _buffer.clear();
      _wsReadyCompleter = null;
    }
  }

  void _closeWs() {
    try {
      _wsSub?.cancel();
    } catch (_) {}
    _wsSub = null;
    try {
      _ws?.close();
    } catch (_) {}
    _ws = null;
  }

  void _closeReadFile() {
    try {
      _readFile?.closeSync();
    } catch (_) {}
    _readFile = null;
  }

  String _backendWsUrl(String path) {
    final base = EnvConfig.backendBaseUrl.trim();
    if (base.isEmpty) return 'ws://127.0.0.1:8080$path';
    final u = Uri.parse(base);
    final scheme = u.scheme == 'https' ? 'wss' : 'ws';
    return Uri(
      scheme: scheme,
      host: u.host,
      port: u.hasPort ? u.port : null,
      path: path,
    ).toString();
  }

  void _debugLog(String msg) {
    if (!kDebugMode) return;
    // ignore: avoid_print
    print('CloudVoice $msg');
  }
}

class _ByteQueue {
  _ByteQueue();

  Uint8List _buf = Uint8List(0);
  int _start = 0;
  int _end = 0;

  int get length => _end - _start;

  void clear() {
    _start = 0;
    _end = 0;
  }

  void add(Uint8List data) {
    if (data.isEmpty) return;
    _ensureCapacity(length + data.length);
    _buf.setRange(_end, _end + data.length, data);
    _end += data.length;
  }

  Uint8List popFront(int n) {
    if (n <= 0) return Uint8List(0);
    if (n > length) {
      throw StateError('popFront out of range');
    }
    final out = Uint8List(n);
    out.setRange(0, n, _buf, _start);
    _start += n;
    if (_start == _end) {
      clear();
      return out;
    }
    if (_start > 0 && _start > _buf.length ~/ 2) {
      _compact();
    }
    return out;
  }

  void _compact() {
    final rem = length;
    _buf.setRange(0, rem, _buf, _start);
    _start = 0;
    _end = rem;
  }

  void _ensureCapacity(int needed) {
    if (_buf.length >= needed) return;
    final cur = _buf.length;
    var next = cur == 0 ? 8192 : cur;
    while (next < needed) {
      next *= 2;
    }
    final nbuf = Uint8List(next);
    final rem = length;
    if (rem > 0) {
      nbuf.setRange(0, rem, _buf, _start);
    }
    _buf = nbuf;
    _start = 0;
    _end = rem;
  }
}
