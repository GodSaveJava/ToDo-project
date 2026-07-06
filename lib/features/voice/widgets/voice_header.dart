import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_tokens.dart';
import '../voice_providers.dart';
import '../voice_service_base.dart';

class VoiceHeader extends ConsumerWidget {
  const VoiceHeader({super.key, this.textMode = false});

  final bool textMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final service = ref.watch(voiceServiceProvider);
    final (text, color) = _resolveStatus(service: service, textMode: textMode);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTokens.bgCard,
        borderRadius: BorderRadius.circular(AppTokens.rCard),
        border: AppTokens.appBorder(),
        boxShadow: const [AppTokens.cardShadow],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppTokens.primaryGradient,
            ),
            child: const Icon(
              Icons.auto_awesome,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '语音小助手',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: Text(
                    text,
                    key: ValueKey(text),
                    style: theme.textTheme.bodySmall?.copyWith(color: color),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static (String, Color) _resolveStatus({
    required VoiceServiceBase service,
    required bool textMode,
  }) {
    if (textMode) return ('打字也可以，我会继续帮你整理。', AppTokens.accentBlue);
    if (service.isInitializing) return ('正在初始化麦克风…', Colors.white70);
    if (!service.isAvailable) {
      return ('麦克风暂时不可用，可先切回文字聊天。', Colors.orangeAccent);
    }
    if (service.isListening) return ('我在听，你可以继续说。', AppTokens.accentBlue);
    return ('按住下方按钮说话，松开后自动整理到聊天。', Colors.white54);
  }
}
