import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_tokens.dart';
import 'voice_providers.dart';
import 'widgets/celebration_overlay.dart';
import 'widgets/hold_to_talk_button.dart';
import 'widgets/voice_chat_area.dart';
import 'widgets/voice_header.dart';

class VoiceScreen extends ConsumerWidget {
  const VoiceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const _VoiceScreenBody();
  }
}

class _VoiceScreenBody extends ConsumerWidget {
  const _VoiceScreenBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(voiceServiceProvider);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppTokens.backgroundGradient),
        child: SafeArea(
          child: Stack(
            children: [
              const Column(
                children: [
                  SizedBox(height: 8),
                  VoiceHeader(),
                  SizedBox(height: 10),
                  Expanded(child: VoiceChatArea()),
                  _BottomBar(),
                ],
              ),
              CelebrationOverlay(nonce: service.celebrationNonce),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      decoration: BoxDecoration(
        color: AppTokens.bgCard,
        borderRadius: BorderRadius.circular(AppTokens.rCard),
        border: AppTokens.appBorder(),
      ),
      child: const HoldToTalkButton(),
    );
  }
}
