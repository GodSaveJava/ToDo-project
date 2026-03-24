import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class EnvConfig {
  EnvConfig._();

  static const _kApiKey = 'LLM_API_KEY';
  static const _kBaseUrl = 'LLM_BASE_URL';
  static const _kUseProxy = 'LLM_USE_PROXY';

  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;

    // 先加载 .env 文件
    await dotenv.load(fileName: '.env');

    // 仅当 dart-define 有值时才覆盖 .env
    const keyFromDefine = String.fromEnvironment(_kApiKey, defaultValue: '');
    const urlFromDefine = String.fromEnvironment(_kBaseUrl, defaultValue: '');
    const proxyFromDefine = String.fromEnvironment(_kUseProxy, defaultValue: '');

    if (keyFromDefine.isNotEmpty) dotenv.env[_kApiKey] = keyFromDefine;
    if (urlFromDefine.isNotEmpty) dotenv.env[_kBaseUrl] = urlFromDefine;
    if (proxyFromDefine.isNotEmpty) dotenv.env[_kUseProxy] = proxyFromDefine;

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

  static String get llmBaseUrl {
    final value = dotenv.maybeGet(_kBaseUrl)?.trim() ?? '';
    return value.isNotEmpty ? value : 'https://api.groq.com/openai';
  }

  static bool get useProxy {
    final raw = (dotenv.maybeGet(_kUseProxy) ?? '').trim().toLowerCase();
    return raw == 'true' || raw == '1' || raw == 'yes';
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
