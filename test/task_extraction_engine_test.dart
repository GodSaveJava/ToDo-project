import 'package:flutter_test/flutter_test.dart';

import 'package:adhd_friendly_chat/features/chat/models/message.dart';
import 'package:adhd_friendly_chat/features/tasks/task_extraction_engine.dart';

void main() {
  const TaskExtractionEngine engine = TaskExtractionEngine();

  test('splits 第一步 第二步 第三步 into 3 task items', () {
    final List<ChatMessage> messages = <ChatMessage>[
      ChatMessage(
        id: '1',
        role: ChatRole.ai,
        text: '''
我们把它拆成三步：
第一步：先把桌面上明显的垃圾丢掉，减少视觉负担。
第二步：把衣服分成“要洗 / 要挂 / 不要”三堆。
第三步：把床铺铺平并把枕头摆好。
''',
        createdAt: DateTime(2026, 1, 1),
      ),
    ];

    final List<String> output = engine.extractFromLatestAiReply(messages);
    expect(output.length, 3);
    expect(output[0], contains('垃圾'));
    expect(output[1], contains('衣服'));
    expect(output[2], contains('床铺'));
  });

  test('normalizes title and removes long explanations', () {
    final List<ChatMessage> messages = <ChatMessage>[
      ChatMessage(
        id: '1',
        role: ChatRole.ai,
        text: '''
下一步：
你可以先打开待办文档（先不用写完整内容），然后只写一个标题来启动。
''',
        createdAt: DateTime(2026, 1, 1),
      ),
    ];

    final List<String> output = engine.extractFromLatestAiReply(messages);
    expect(output, isNotEmpty);
    expect(output.first.startsWith('打开待办文档'), true);
    expect(output.first.contains('（'), false);
  });

  test('caps extracted tasks at 3', () {
    final List<ChatMessage> messages = <ChatMessage>[
      ChatMessage(
        id: '1',
        role: ChatRole.ai,
        text: '''
1）打开任务清单
2）选一个最轻任务
3）做两分钟
4）记录完成
''',
        createdAt: DateTime(2026, 1, 1),
      ),
    ];

    final List<String> output = engine.extractFromLatestAiReply(messages);
    expect(output.length, 3);
  });
}

