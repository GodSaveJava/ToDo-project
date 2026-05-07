import '../settings/models/settings.dart';

enum RuleDecisionType { hardBlock, softNudge, recoverySuggestion }

class RuleDecision {
  const RuleDecision({
    required this.type,
    required this.message,
  });

  final RuleDecisionType type;
  final String message;
}

class CoachingRuleEngine {
  const CoachingRuleEngine();

  RuleDecision? evaluate(
    String input, {
    required CoachingIntensity intensity,
  }) {
    final text = input.trim().toLowerCase();
    if (text.isEmpty) return null;

    if (_containsAny(text, const ['不想', '拖延', '等会', '刷手机', '摆烂', '躺平'])) {
      return RuleDecision(
        type: RuleDecisionType.softNudge,
        message: _buildNudge(intensity),
      );
    }
    if (_containsAny(text, const ['崩溃', '太累', '做不动', '卡住'])) {
      return RuleDecision(
        type: RuleDecisionType.recoverySuggestion,
        message: _buildRecovery(intensity),
      );
    }
    return null;
  }

  bool _containsAny(String text, List<String> keywords) {
    return keywords.any(text.contains);
  }

  String _buildNudge(CoachingIntensity intensity) {
    return switch (intensity) {
      CoachingIntensity.gentle => '我懂你现在有点想躲开，我们先做一个2分钟最小动作：把第一步标题写出来。做完再决定下一步。',
      CoachingIntensity.balanced => '我理解你现在想回避。先给自己一个最小动作：只做第一步 3 分钟；如果还是难，我们切到替代动作。',
      CoachingIntensity.focused => '先别拉长战线：现在只做主线第一步 3 分钟。完成后你可以选择继续，或切换到一个恢复动作。',
    };
  }

  String _buildRecovery(CoachingIntensity intensity) {
    return switch (intensity) {
      CoachingIntensity.gentle => '先别硬扛，我们做个恢复脚本：喝一口水，深呼吸三次，然后只做一个最小步骤。',
      CoachingIntensity.balanced => '先恢复一下：离开屏幕 60 秒，做三次慢呼吸，再回来只推进主线第一步。',
      CoachingIntensity.focused => '执行恢复脚本：60 秒呼吸 + 站起活动，然后回到主线第一步，限时 3 分钟。',
    };
  }
}
