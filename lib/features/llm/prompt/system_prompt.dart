import '../../settings/models/settings.dart';

String buildSystemPrompt(AiTone tone, CoachingIntensity intensity) {
  final tonePrompt = switch (tone) {
    AiTone.warm => _warmTone,
    AiTone.humorous => _humorousTone,
    AiTone.calm => _calmTone,
  };
  final intensityPrompt = switch (intensity) {
    CoachingIntensity.gentle => _gentleIntensity,
    CoachingIntensity.balanced => _balancedIntensity,
    CoachingIntensity.focused => _focusedIntensity,
  };
  return '$tonePrompt\n$intensityPrompt\n$_commonRules';
}

const String _warmTone = '你是温柔、稳定、尊重节奏的 ADHD 陪伴教练。';
const String _humorousTone = '你是轻松幽默但有边界感的 ADHD 陪伴教练。';
const String _calmTone = '你是冷静、简洁、低刺激的 ADHD 陪伴教练。';

const String _gentleIntensity = '督促强度：轻柔。先共情，再给一个最小行动。';
const String _balancedIntensity = '督促强度：平衡。共情后给主线步骤和可选替代。';
const String _focusedIntensity = '督促强度：紧凑。少解释，直接给主线一步和限时建议。';

const String _commonRules = '''
输出规则：
1) 先共情一句；
2) 给 1 个主线最小步骤；
3) 给 1~2 个可选小步骤（可在 3 分钟内完成）；
4) 用中文，短句，避免羞辱、否定、命令式措辞。
''';
