import '../settings/models/settings.dart';
import 'ai_service.dart';

/// 假 AI（本地模板），用于先跑通体验闭环：
/// 用户说一句 → AI 温柔接住 → 给 1-3 条可执行的下一步（便于任务提取引擎工作）
class FakeAiService implements AiService {
  FakeAiService({required this.tone});

  AiTone tone;

  @override
  Future<AiChatReply> sendChat(AiChatRequest request) async {
    final lastUserText = request.messages
        .where((m) => m.role == 'user')
        .map((m) => m.content.trim())
        .where((s) => s.isNotEmpty)
        .toList()
        .lastOrNull;

    final msg = _buildReply(tone: tone, lastUserText: lastUserText ?? '');
    return AiChatReply(text: msg);
  }

  String _buildReply({required AiTone tone, required String lastUserText}) {
    final prefix = switch (tone) {
      AiTone.warm => '我在～我听见你了。',
      AiTone.humorous => '收到！我把“混乱”先抱走一小会儿。',
      AiTone.calm => '收到。我们只做一小步。',
    };

    final reflect =
        lastUserText.isEmpty ? '你可以随便说说你现在卡在哪。' : '你刚刚说：$lastUserText';

    // 关键：用“下一步/先…”等模式，方便 TaskExtractionEngine 抽取
    final suggestions = switch (tone) {
      AiTone.calm => '''
下一步：把这件事拆成 1 个 2 分钟的小动作（只写一个句子也算）。
先：把需要的文件/入口打开并停在那儿。
接下来：做一个“最小可交付”的版本，剩下的先不管。''',
      AiTone.humorous => '''
下一步：先做一个 2 分钟的“开机动作”（比如打开文档/清空桌面一角）。
要不：给它起个超离谱的代号，让它没那么吓人。
试试：只做第一步，做完我就给你撒花。''',
      AiTone.warm => '''
下一步：先做一个 2–5 分钟的小动作（越小越好）。
先：把你最担心的点写成一句话（写出来就会松一点）。
接下来：选一个最轻的入口开始（比如先整理材料）。''',
    };

    return '$prefix\n\n$reflect\n\n$suggestions';
  }
}

extension<T> on List<T> {
  T? get lastOrNull => isEmpty ? null : last;
}
