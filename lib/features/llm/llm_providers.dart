import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/env/env_config.dart';
import '../../core/network/http_client.dart';
import '../../core/network/network_config.dart';
import 'ai_service.dart';
import 'ai_service_direct.dart';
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

  if (config.useProxy) {
    return ProxyAiService(http: client);
  }
  return DirectAiService(http: client);
});
