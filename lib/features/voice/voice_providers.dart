import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/env/env_config.dart';
import '../auth/auth_providers.dart';
import '../chat/chat_providers.dart';
import '../settings/settings_providers.dart';
import 'cloud_voice_service.dart';
import 'voice_service.dart';
import 'voice_service_base.dart';

final voiceServiceProvider = ChangeNotifierProvider<VoiceServiceBase>((ref) {
  final settings = ref.read(settingsControllerProvider);
  final auth = ref.read(authControllerProvider);

  final String mode = EnvConfig.asrMode;
  final VoiceServiceBase service = mode == 'system'
      ? SystemVoiceService(
          preferredLocale: settings.settings.voiceLocale,
          onFinalText: (text) {
            final chat = ref.read(chatControllerProvider);
            chat.addUserMessage(text);
            chat.requestAiReply();
          },
        )
      : CloudVoiceService(
          authController: auth,
          preferredLocale: settings.settings.voiceLocale,
          onFinalText: (text) {
            final chat = ref.read(chatControllerProvider);
            chat.addUserMessage(text);
            chat.requestAiReply();
          },
        );

  // 设置变化时同步语音 locale（不重建 service，避免打断正在说话）
  ref.listen(settingsControllerProvider, (prev, next) {
    if (prev?.settings.voiceLocale != next.settings.voiceLocale) {
      if (service is SystemVoiceService) {
        service.setPreferredLocale(next.settings.voiceLocale);
      } else if (service is CloudVoiceService) {
        service.setPreferredLocale(next.settings.voiceLocale);
      }
    }
  });

  Future.microtask(service.init);
  return service;
});
