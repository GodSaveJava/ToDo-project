import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../chat/chat_providers.dart';
import '../settings/settings_providers.dart';
import 'voice_service.dart';

final voiceServiceProvider = ChangeNotifierProvider<VoiceService>((ref) {
  final chat = ref.read(chatControllerProvider);
  final settings = ref.read(settingsControllerProvider);

  final service = VoiceService(
    preferredLocale: settings.settings.voiceLocale,
    onFinalText: (text) {
      chat.addUserMessage(text);
      chat.requestAiReply();
    },
  );

  // 设置变化时同步语音 locale（不重建 service，避免打断正在说话）
  ref.listen(settingsControllerProvider, (prev, next) {
    if (prev?.settings.voiceLocale != next.settings.voiceLocale) {
      service.setPreferredLocale(next.settings.voiceLocale);
    }
  });

  Future.microtask(service.init);
  return service;
});

