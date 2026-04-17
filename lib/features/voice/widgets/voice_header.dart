import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../voice_providers.dart';
import '../voice_service_base.dart';

/// 顶部区域：头像 + 温柔状态文案
class VoiceHeader extends ConsumerWidget {
  const VoiceHeader({super.key, this.textMode = false});

  final bool textMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFF7B8CFF), Color(0xFFFF8AD9)],
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(102),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Center(
              child: Icon(Icons.auto_awesome, color: Colors.white, size: 20),
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '小小陪你做事情',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Builder(
                builder: (_) {
                  final service = ref.watch(voiceServiceProvider);
                  final (text, color) = _resolveStatus(
                    service: service,
                    textMode: textMode,
                  );
                  return AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: Text(
                      text,
                      key: ValueKey(text),
                      style: theme.textTheme.bodySmall?.copyWith(color: color),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  static (String, Color) _resolveStatus({
    required VoiceServiceBase service,
    required bool textMode,
  }) {
    if (textMode) {
      return ('打字告诉我也完全没问题～', const Color(0xFF87F5FF));
    }
    if (service.isInitializing) {
      return ('正在跟麦克风打招呼…', Colors.white70);
    }
    if (!service.isAvailable) {
      return ('麦克风暂时不可用，用文字跟我聊吧', Colors.orangeAccent);
    }
    if (service.isListening) {
      return ('我在认真听你说～', const Color(0xFF87F5FF));
    }
    return ('按住底部麦克风，直接说就好', Colors.white60);
  }
}
