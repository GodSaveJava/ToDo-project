import 'package:flutter_test/flutter_test.dart';

import 'package:adhd_friendly_chat/features/chat/models/message.dart';
import 'package:adhd_friendly_chat/features/tasks/task_extraction_engine.dart';

void main() {
  const TaskExtractionEngine engine = TaskExtractionEngine();

  test('extracts numbered steps like 1）2）3）', () {
    final List<ChatMessage> messages = <ChatMessage>[
      ChatMessage(
        id: '1',
        role: ChatRole.ai,
        text: '''
当然可以，我们把“整理房间”拆成 3 步：
1）先把桌面上明显的垃圾丢掉
2）把衣服分成“要洗/要挂/不要”的三堆
3）把床铺整理好（只要铺平就算完成）
''',
        createdAt: DateTime(2026, 1, 1),
      ),
    ];

    final List<String> output = engine.extractFromLatestAiReply(messages);
    expect(output.length, 3);
    expect(output[0], contains('垃圾'));
    expect(output[1], contains('衣服'));
    expect(output[2], contains('床'));
  });

  test('extracts header with next line content', () {
    final List<ChatMessage> messages = <ChatMessage>[
      ChatMessage(
        id: '1',
        role: ChatRole.ai,
        text: '''
下一步：
打开你要处理的文档，然后只写一个标题。
''',
        createdAt: DateTime(2026, 1, 1),
      ),
    ];

    final List<String> output = engine.extractFromLatestAiReply(messages);
    expect(output, isNotEmpty);
    expect(output.first, contains('打开'));
  });

  test('extracts bullets and caps at 3 tasks', () {
    final List<ChatMessage> messages = <ChatMessage>[
      ChatMessage(
        id: '1',
        role: ChatRole.ai,
        text: '''
你可以先做这些：
- 打开待办列表
- 选一个最轻的任务
- 只做 2 分钟
- 做完就停
''',
        createdAt: DateTime(2026, 1, 1),
      ),
    ];

    final List<String> output = engine.extractFromLatestAiReply(messages);
    expect(output.length, 3);
  });
}

