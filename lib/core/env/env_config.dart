import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class EnvConfig {
  EnvConfig._();

  static const _kApiKey = 'LLM_API_KEY';
  static const _kBaseUrl = 'LLM_BASE_URL';
  static const _kUseProxy = 'LLM_USE_PROXY';
  static const _kLlmMode = 'LLM_MODE';

  static const _kAuthBaseUrl = 'AUTH_BASE_URL';
  static const _kAsrMode = 'ASR_MODE';

  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;

    // 先加载 .env 文件
    await dotenv.load(fileName: '.env');

    // 仅当 dart-define 有值时才覆盖 .env
    const keyFromDefine = String.fromEnvironment(_kApiKey, defaultValue: '');
    const urlFromDefine = String.fromEnvironment(_kBaseUrl, defaultValue: '');
    const proxyFromDefine = String.fromEnvironment(_kUseProxy, defaultValue: '');
    const llmModeFromDefine =
        String.fromEnvironment(_kLlmMode, defaultValue: '');
    const authBaseUrlFromDefine =
        String.fromEnvironment(_kAuthBaseUrl, defaultValue: '');

    if (keyFromDefine.isNotEmpty) dotenv.env[_kApiKey] = keyFromDefine;
    if (urlFromDefine.isNotEmpty) dotenv.env[_kBaseUrl] = urlFromDefine;
    if (proxyFromDefine.isNotEmpty) dotenv.env[_kUseProxy] = proxyFromDefine;
    if (llmModeFromDefine.isNotEmpty) dotenv.env[_kLlmMode] = llmModeFromDefine;
    if (authBaseUrlFromDefine.isNotEmpty) {
      dotenv.env[_kAuthBaseUrl] = authBaseUrlFromDefine;
    }

    _loaded = true;
  }

  static String get llmApiKey {
    final value = dotenv.maybeGet(_kApiKey)?.trim() ?? '';
    if (value.isEmpty) {
      throw StateError(
        '缺少 $_kApiKey。请通过 --dart-define 或 .env 提供（.env 不要提交）。',
      );
    }
    return value;
  }

  /// LLM 模式：fake / proxy / direct
  ///
  /// - fake：本地模板假 AI（默认）
  /// - proxy：OpenAI 兼容网关（需要 LLM_API_KEY）
  /// - direct：Gemini 直连（需要 key；且 baseUrl 需指向 Google 端点）
  static String get llmMode {
    final value = (dotenv.maybeGet(_kLlmMode) ?? '').trim().toLowerCase();
    return value.isNotEmpty ? value : 'fake';
  }

  static String get llmBaseUrl {
    final value = dotenv.maybeGet(_kBaseUrl)?.trim() ?? '';
    return value.isNotEmpty ? value : 'https://api.groq.com/openai';
  }

  static bool get useProxy {
    final raw = (dotenv.maybeGet(_kUseProxy) ?? '').trim().toLowerCase();
    return raw == 'true' || raw == '1' || raw == 'yes';
  }

  /// Auth 后端地址（短信登录）
  static String get authBaseUrl {
    return (dotenv.maybeGet(_kAuthBaseUrl) ?? '').trim();
  }

  /// 后端基础地址（Auth/ASR 等共用）
  static String get backendBaseUrl {
    final configured = authBaseUrl.trim();
    if (configured.isNotEmpty) return configured;

    // 默认走 adb reverse（真机/模拟器都可用）：
    // `adb reverse tcp:8080 tcp:8080`
    return 'http://127.0.0.1:8080';
  }

  /// 语音识别模式：system / cloud
  static String get asrMode {
    final value = (dotenv.maybeGet(_kAsrMode) ?? '').trim().toLowerCase();
    return value.isNotEmpty ? value : 'cloud';
  }

  static void assertProductionSafe() {
    if (!kReleaseMode) return;
    const keyFromDefine = String.fromEnvironment(_kApiKey, defaultValue: '');
    if (keyFromDefine.trim().isEmpty) {
      throw StateError(
        'Release 构建必须通过 --dart-define 注入 $_kApiKey（禁止依赖 .env）。',
      );
    }
  }
}
