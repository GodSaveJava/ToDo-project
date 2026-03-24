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
    return NetworkConfig(
      baseUrl: EnvConfig.llmBaseUrl,
      useProxy: EnvConfig.useProxy,
    );
  }
}

