import 'package:flutter_test/flutter_test.dart';

import 'package:adhd_friendly_chat/features/chat/models/message.dart';
import 'package:adhd_friendly_chat/features/tasks/task_extraction_engine.dart';

void main() {
  const TaskExtractionEngine engine = TaskExtractionEngine();

  test('splits chinese step blocks into task items', () {
    final List<ChatMessage> messages = <ChatMessage>[
      ChatMessage(
        id: '1',
        role: ChatRole.ai,
        text: '''
第一步：先把桌面上明显的垃圾丢掉，减少视觉负担。
第二步：把衣服分成“要洗/要挂/不要”三堆。
第三步：把床铺铺平并把枕头摆好。''',
        createdAt: DateTime(2026, 1, 1),
      ),
    ];

    final List<String> output = engine.extractFromLatestAiReply(messages);
    expect(output.length, greaterThanOrEqualTo(3));
    expect(output.join(' '), contains('垃圾'));
    expect(output.join(' '), contains('衣服'));
    expect(output.join(' '), contains('床铺'));
  });

  test('normalizes title and removes long explanations', () {
    final List<ChatMessage> messages = <ChatMessage>[
      ChatMessage(
        id: '1',
        role: ChatRole.ai,
        text: '''
下一步：
你可以先打开待办文档（先不用写完整内容），然后只写一个标题来启动。''',
        createdAt: DateTime(2026, 1, 1),
      ),
    ];

    final List<String> output = engine.extractFromLatestAiReply(messages);
    expect(output, isNotEmpty);
    expect(output.first.startsWith('打开待办文档'), true);
    expect(output.first.contains('（'), false);
  });

  test('can extract more than 3 tasks when reply has more steps', () {
    final List<ChatMessage> messages = <ChatMessage>[
      ChatMessage(
        id: '1',
        role: ChatRole.ai,
        text: '''
1. 打开任务清单
2. 选一个最轻任务
3. 做两分钟
4. 记录完成
5. 给自己一个奖励''',
        createdAt: DateTime(2026, 1, 1),
      ),
    ];

    final List<String> output = engine.extractFromLatestAiReply(messages);
    expect(output.length, 5);
  });

  test('splits one line into multiple sub tasks', () {
    final List<ChatMessage> messages = <ChatMessage>[
      ChatMessage(
        id: '1',
        role: ChatRole.ai,
        text: '下一步：先打开文档，然后列出要点，并且排优先级',
        createdAt: DateTime(2026, 1, 1),
      ),
    ];

    final List<String> output = engine.extractFromLatestAiReply(messages);
    expect(output.length, greaterThanOrEqualTo(3));
    expect(output.join(' '), contains('打开文档'));
    expect(output.join(' '), contains('列出要点'));
  });

  test('deduplicates near identical task titles', () {
    final List<ChatMessage> messages = <ChatMessage>[
      ChatMessage(
        id: '1',
        role: ChatRole.ai,
        text: '''
1. 打开文档
2. 打开 文档
3. 打开文档。''',
        createdAt: DateTime(2026, 1, 1),
      ),
    ];

    final List<String> output = engine.extractFromLatestAiReply(messages);
    expect(output.length, 1);
  });
}
