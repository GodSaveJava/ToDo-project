import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/env/env_config.dart';
import '../../core/network/http_client.dart';
import '../../core/network/network_config.dart';
import '../auth/auth_providers.dart';
import '../settings/settings_providers.dart';
import 'ai_service.dart';
import 'ai_service_direct.dart';
import 'ai_service_fake.dart';
import 'ai_service_proxy.dart';

/// NetworkConfig：从 EnvConfig 读（可代理）
final networkConfigProvider = Provider<NetworkConfig>((ref) {
  return NetworkConfig.fromEnv();
});

/// HttpClient：统一 Dio 客户端（单例）
final httpClientProvider = Provider<HttpClient>((ref) {
  final config = ref.watch(networkConfigProvider);
  return HttpClient.create(config: config);
});

/// AiService：根据 EnvConfig.useProxy 自动切换直连/代理
final aiServiceProvider = Provider<AiService>((ref) {
  final config = ref.watch(networkConfigProvider);
  final client = ref.watch(httpClientProvider);

  final mode = EnvConfig.demoMode ? 'fake' : EnvConfig.llmMode;

  if (mode == 'fake') {
    final settings = ref.read(settingsControllerProvider);
    final fake = FakeAiService(tone: settings.settings.tone);

    // 设置变化时同步 tone（不重建服务实例）
    ref.listen(settingsControllerProvider, (prev, next) {
      if (prev?.settings.tone != next.settings.tone) {
        fake.tone = next.settings.tone;
      }
    });

    return fake;
  }

  if (mode == 'direct') {
    return DirectAiService(http: client);
  }

  // 默认：proxy（兼容网关）
  if (config.useProxy || mode == 'proxy') {
    final auth = ref.read(authControllerProvider);
    return ProxyAiService(
      http: client,
      getAccessToken: () => auth.getValidAccessToken(),
      refreshAccessToken: () => auth.refreshAccessToken(),
    );
  }

  // 兜底：直连
  return DirectAiService(http: client);
});
