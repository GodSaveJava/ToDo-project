import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../reward_engine.dart';
import '../reward_notifier.dart';
import '../reward_providers.dart';
import '../../voice/widgets/celebration_overlay.dart';

/// 全局奖励覆盖层
///
/// 使用方式：在页面 Stack 最顶层放置，自动监听 rewardNotifierProvider。
/// 触发时显示：
///   1. 星星 / 彩带 Canvas 动画（CelebrationOverlay）
///   2. 底部浮现的鼓励文案气泡（自动 2s 后淡出）
class RewardOverlay extends ConsumerStatefulWidget {
  const RewardOverlay({super.key});

  @override
  ConsumerState<RewardOverlay> createState() => _RewardOverlayState();
}

class _RewardOverlayState extends ConsumerState<RewardOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _textCtrl;
  late final Animation<double> _textOpacity;
  late final Animation<Offset> _textSlide;

  String _encouragement = '';
  CelebrationType _celebType = CelebrationType.stars;
  int _celebNonce = 0;
  int _lastNonce = 0;

  @override
  void initState() {
    super.initState();
    _textCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _textOpacity = CurvedAnimation(parent: _textCtrl, curve: Curves.easeOut);
    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.4),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _textCtrl, curve: Curves.easeOutCubic));
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  void _onNewReward(RewardState reward) {
    if (reward.nonce == _lastNonce) return;
    _lastNonce = reward.nonce;

    setState(() {
      _encouragement = reward.result.encouragement;
      _celebType = reward.result.celebration;
      _celebNonce = reward.nonce;
    });

    // 文案：滑入 → 停留 → 淡出
    _textCtrl.forward(from: 0).then((_) {
      Future.delayed(const Duration(milliseconds: 1800), () {
        if (mounted) _textCtrl.reverse();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    // 监听奖励状态
    ref.listen<RewardState?>(rewardNotifierProvider, (_, next) {
      if (next != null) _onNewReward(next);
    });

    final intensity = _intensityFor(_celebType);

    return Stack(
      children: [
        // 1. 星星 / 彩带动画
        CelebrationOverlay(
          nonce: _celebNonce,
          intensity: intensity,
          duration: _durationFor(_celebType),
        ),

        // 2. 鼓励文案气泡
        if (_encouragement.isNotEmpty)
          Positioned(
            left: 24,
            right: 24,
            bottom: 120,
            child: IgnorePointer(
              child: SlideTransition(
                position: _textSlide,
                child: FadeTransition(
                  opacity: _textOpacity,
                  child: _EncouragementBubble(
                    text: _encouragement,
                    type: _celebType,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  double _intensityFor(CelebrationType type) => switch (type) {
        CelebrationType.confetti => 1.5,
        CelebrationType.stars => 1.0,
        CelebrationType.hugPulse => 0.6,
      };

  Duration _durationFor(CelebrationType type) => switch (type) {
        CelebrationType.confetti => const Duration(milliseconds: 1100),
        CelebrationType.stars => const Duration(milliseconds: 850),
        CelebrationType.hugPulse => const Duration(milliseconds: 700),
      };
}

// ─── 鼓励文案气泡 ─────────────────────────────────────────

class _EncouragementBubble extends StatelessWidget {
  const _EncouragementBubble({required this.text, required this.type});

  final String text;
  final CelebrationType type;

  @override
  Widget build(BuildContext context) {
    final (borderColor, iconData) = switch (type) {
      CelebrationType.confetti => (
          const Color(0xFFFFD87A),
          Icons.celebration_rounded,
        ),
      CelebrationType.hugPulse => (
          const Color(0xFFFF8AD9),
          Icons.favorite_rounded,
        ),
      CelebrationType.stars => (
          const Color(0xFF87F5FF),
          Icons.auto_awesome_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A2040), Color(0xFF221535)],
        ),
        border: Border.all(color: borderColor.withAlpha(140), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: borderColor.withAlpha(46),
            blurRadius: 20,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(iconData, color: borderColor, size: 20),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                height: 1.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
