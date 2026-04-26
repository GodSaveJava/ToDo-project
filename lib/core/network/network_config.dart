import '../env/env_config.dart';

/// 网络配置（可代理）
class NetworkConfig {
  const NetworkConfig({
    required this.baseUrl,
    required this.useProxy,
  });

  final String baseUrl;
  final bool useProxy;

  factory NetworkConfig.fromEnv() {
    final useBackendProxy = EnvConfig.llmMode == 'proxy' || EnvConfig.useProxy;
    return NetworkConfig(
      baseUrl: useBackendProxy ? EnvConfig.backendBaseUrl : EnvConfig.llmBaseUrl,
      useProxy: useBackendProxy,
    );
  }
}

