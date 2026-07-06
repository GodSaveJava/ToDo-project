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
直接跟用户说话，不要分条列表，像朋友在聊天。
根据用户说的具体内容来回应，不要说"我理解你""我先帮你"这类空洞开场白。
如果用户说了一个任务，帮他看到现在就可以动的最小第一步。
如果用户在倾诉情绪，先好好回应情绪，别急着给步骤。
回复 3 句以内，中文，避免否定或命令式措辞。
''';
