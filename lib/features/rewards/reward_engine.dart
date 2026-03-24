import 'dart:math';

/// 奖励引擎
/// - 多条文案库，随机选取，避免每次一样
/// - 根据完成数量动态升级庆祝强度
class RewardEngine {
  const RewardEngine();

  static final _rng = Random();

  // ─── 文案库 ──────────────────────────────────────────────
  static const _starsLines = [
    '耶！「{title}」搞定了！你真的很厉害～',
    '哇哦！你刚刚完成了「{title}」！给你一个大大的虚拟抱抱 🤗',
    '「{title}」done！你今天已经走出很重要的一步了。',
    '完成「{title}」了！我就知道你可以的～',
    '「{title}」✓！每一小步都算数，你做到了！',
  ];

  static const _confettiLines = [
    '哇！连续完成好几件事了！你今天状态超好！',
    '你简直无敌！「{title}」又被你拿下了！撒花🎉',
    '太棒了！「{title}」完成！今天的你闪闪发光～',
  ];

  static const _hugLines = [
    '「{title}」完成啦～你已经努力很久了，给自己一点温柔。',
    '慢慢来，你已经做到了「{title}」。这就很了不起。',
    '不管用了多久，「{title}」现在完成了。你值得被夸。',
  ];

  // ─── 核心方法 ────────────────────────────────────────────

  /// [doneCount]：今天累计完成数（用于动态升级庆祝类型）
  RewardResult onTaskCompleted({
    required String title,
    int doneCount = 1,
  }) {
    final type = _pickType(doneCount);
    final line = _pickLine(type, title);
    return RewardResult(
      encouragement: line,
      celebration: type,
      shouldSpeak: false,
    );
  }

  CelebrationType _pickType(int doneCount) {
    if (doneCount >= 5) return CelebrationType.confetti;
    if (doneCount >= 3) {
      // 三件以上随机 confetti 或 stars
      return _rng.nextBool() ? CelebrationType.confetti : CelebrationType.stars;
    }
    // 偶尔给 hugPulse（更温柔）
    if (_rng.nextInt(5) == 0) return CelebrationType.hugPulse;
    return CelebrationType.stars;
  }

  String _pickLine(CelebrationType type, String title) {
    final pool = switch (type) {
      CelebrationType.confetti => _confettiLines,
      CelebrationType.hugPulse => _hugLines,
      CelebrationType.stars    => _starsLines,
    };
    final template = pool[_rng.nextInt(pool.length)];
    return template.replaceAll('{title}', title);
  }
}

// ─── 数据类 ─────────────────────────────────────────────

class RewardResult {
  const RewardResult({
    required this.encouragement,
    required this.celebration,
    required this.shouldSpeak,
  });

  final String encouragement;
  final CelebrationType celebration;
  final bool shouldSpeak;
}

enum CelebrationType { stars, confetti, hugPulse }
