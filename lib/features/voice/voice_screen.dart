import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'voice_providers.dart';
import 'widgets/celebration_overlay.dart';
import 'widgets/hold_to_talk_button.dart';
import 'widgets/voice_chat_area.dart';
import 'widgets/voice_header.dart';

/// 临时测试页面（后续会集成到 chat_screen）
///
/// 功能目标：
/// - 按住麦克风说话 → 实时转文字 → 以“用户气泡”展示
/// - 暗黑默认 + 柔和蓝粉渐变 + 大圆角 + 轻微动效（多巴胺但不吵）
///
/// 结构概览：
/// - `VoiceScreen`：注入 `VoiceService`
/// - `_VoiceScreenBody`：页面骨架（Header / ChatArea / MicArea）
/// - `VoiceHeader`：顶部头像与状态提示
/// - `VoiceChatArea`：历史消息 + 实时转写
/// - `HoldToTalkButton`：长按说话按钮（呼吸光晕 + 星星微动画）
/// - `CelebrationOverlay`：松手后的短庆祝动画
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
      backgroundColor: const Color(0xFF050815),
      body: SafeArea(
        child: Stack(
          children: [
            Container(
              // 背景：暗黑 + 轻柔渐变，保证文字与彩色元素不刺眼。
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF101428),
                    Color(0xFF1B1230),
                  ],
                ),
              ),
              child: const Column(
                children: [
                  // 顶部：AI 头像 + 状态提示（初始化/可用/正在听）
                  VoiceHeader(),
                  SizedBox(height: 16),
                  // 中间：聊天区域（历史消息 + 实时转写）
                  Expanded(child: VoiceChatArea()),
                  // 底部：长按麦克风触发语音识别 + 动效
                  _BottomBar(),
                ],
              ),
            ),

            // 松手后的短庆祝（星星/彩带感点缀）
            CelebrationOverlay(nonce: service.celebrationNonce),
          ],
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: HoldToTalkButton(),
    );
  }
}
