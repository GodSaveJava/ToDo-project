import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class EnvConfig {
  EnvConfig._();

  static const _kApiKey = 'LLM_API_KEY';
  static const _kBaseUrl = 'LLM_BASE_URL';
  static const _kUseProxy = 'LLM_USE_PROXY';
  static const _kLlmMode = 'LLM_MODE';
  static const _kDemoMode = 'DEMO_MODE';

  static const _kAuthBaseUrl = 'AUTH_BASE_URL';
  static const _kAsrMode = 'ASR_MODE';

  static bool _loaded = false;

  static String _env(String key) {
    try {
      return dotenv.maybeGet(key)?.trim() ?? '';
    } catch (_) {
      return '';
    }
  }

  static Future<void> load() async {
    if (_loaded) return;

    // Load .env when a local developer bundles one, but keep it optional so
    // tests and CI do not require a secret-bearing file.
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      dotenv.testLoad(fileInput: '');
    }

    // 仅当 dart-define 有值时才覆盖 .env
    const keyFromDefine = String.fromEnvironment(_kApiKey, defaultValue: '');
    const urlFromDefine = String.fromEnvironment(_kBaseUrl, defaultValue: '');
    const proxyFromDefine = String.fromEnvironment(
      _kUseProxy,
      defaultValue: '',
    );
    const llmModeFromDefine = String.fromEnvironment(
      _kLlmMode,
      defaultValue: '',
    );
    const demoModeFromDefine = String.fromEnvironment(
      _kDemoMode,
      defaultValue: '',
    );
    const authBaseUrlFromDefine = String.fromEnvironment(
      _kAuthBaseUrl,
      defaultValue: '',
    );

    if (keyFromDefine.isNotEmpty) dotenv.env[_kApiKey] = keyFromDefine;
    if (urlFromDefine.isNotEmpty) dotenv.env[_kBaseUrl] = urlFromDefine;
    if (proxyFromDefine.isNotEmpty) dotenv.env[_kUseProxy] = proxyFromDefine;
    if (llmModeFromDefine.isNotEmpty) dotenv.env[_kLlmMode] = llmModeFromDefine;
    if (demoModeFromDefine.isNotEmpty) {
      dotenv.env[_kDemoMode] = demoModeFromDefine;
    }
    if (authBaseUrlFromDefine.isNotEmpty) {
      dotenv.env[_kAuthBaseUrl] = authBaseUrlFromDefine;
    }

    _loaded = true;
  }

  /// 仅 direct 模式（客户端直连第三方）需要。
  static String get llmApiKey {
    final value = _env(_kApiKey);
    if (value.isEmpty) {
      throw StateError(
        '缺少 $_kApiKey。请通过 --dart-define 或 .env 提供（仅 direct 模式需要；.env 不要提交）。',
      );
    }
    return value;
  }

  /// LLM 模式：fake / proxy / direct
  ///
  /// - fake：本地模板假 AI（默认）
  /// - proxy：走后端代理的 chat completions（不需要在 App 里配置 LLM_API_KEY）
  /// - direct：客户端直连第三方（需要 LLM_API_KEY，且 baseUrl 需指向对应服务）
  static String get llmMode {
    final value = _env(_kLlmMode).toLowerCase();
    return value.isNotEmpty ? value : 'fake';
  }

  static String get llmBaseUrl {
    final value = _env(_kBaseUrl);
    return value.isNotEmpty ? value : 'https://api.groq.com/openai';
  }

  static bool get useProxy {
    final raw = _env(_kUseProxy).toLowerCase();
    return raw == 'true' || raw == '1' || raw == 'yes';
  }

  /// Demo 模式：手机可独立运行，不依赖电脑后端服务。
  static bool get demoMode {
    final raw = _env(_kDemoMode).toLowerCase();
    return raw == 'true' || raw == '1' || raw == 'yes';
  }

  /// Auth 后端地址（短信登录）
  static String get authBaseUrl {
    return _env(_kAuthBaseUrl);
  }

  /// 后端基础地址（Auth/ASR/LLM proxy 等共用）
  static String get backendBaseUrl {
    final configured = authBaseUrl.trim();
    if (configured.isNotEmpty) return configured;

    // 默认走 adb reverse（真机/模拟器都可用）：
    // `adb reverse tcp:8080 tcp:8080`
    return 'http://127.0.0.1:8080';
  }

  /// 语音识别模式：system / cloud
  static String get asrMode {
    final value = _env(_kAsrMode).toLowerCase();
    return value.isNotEmpty ? value : 'cloud';
  }

  static void assertProductionSafe() {
    if (!kReleaseMode) return;

    const llmModeFromDefine = String.fromEnvironment(
      _kLlmMode,
      defaultValue: '',
    );
    final mode = llmModeFromDefine.trim().isNotEmpty
        ? llmModeFromDefine.trim().toLowerCase()
        : _env(_kLlmMode).toLowerCase();

    if (mode != 'direct') return;

    const keyFromDefine = String.fromEnvironment(_kApiKey, defaultValue: '');
    if (keyFromDefine.trim().isEmpty) {
      throw StateError('Release 构建必须通过 --dart-define 注入 $_kApiKey（禁止依赖 .env）。');
    }
  }
}
