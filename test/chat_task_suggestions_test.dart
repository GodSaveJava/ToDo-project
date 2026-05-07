import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:adhd_friendly_chat/core/storage/local_storage.dart';
import 'package:adhd_friendly_chat/features/chat/chat_controller.dart';
import 'package:adhd_friendly_chat/features/chat/chat_repository.dart';
import 'package:adhd_friendly_chat/features/llm/ai_service.dart';
import 'package:adhd_friendly_chat/features/tasks/task_extraction_engine.dart';

class _FakeAiService implements AiService {
  _FakeAiService(this._reply);
  final String _reply;

  @override
  Future<AiChatReply> sendChat(AiChatRequest request) async {
    return AiChatReply(text: _reply);
  }
}

void main() {
  test('ChatController: extracts task suggestions from latest AI reply and exposes them', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final storage = await LocalStorage.init();
    final repo = ChatRepository(storage, userId: '1');

    final ai = _FakeAiService('''
第一步：打开文档
第二步：整理要点
第三步：拆成小任务
''');

    final chat = ChatController(
      aiService: ai,
      extractionEngine: const TaskExtractionEngine(),
      repository: repo,
    );

    await chat.init();
    chat.addUserMessage('我需要一个计划');
    await chat.requestAiReply();

    expect(chat.taskSuggestions.length, 3);
    expect(chat.taskSuggestions[0].title, isNotEmpty);
  });

  test('ChatController: clearTaskSuggestions clears pending suggestions', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final storage = await LocalStorage.init();
    final repo = ChatRepository(storage, userId: '1');

    final ai = _FakeAiService('第一步：打开文档\n第二步：整理要点\n第三步：拆成小任务');

    final chat = ChatController(
      aiService: ai,
      extractionEngine: const TaskExtractionEngine(),
      repository: repo,
    );

    await chat.init();
    chat.addUserMessage('x');
    await chat.requestAiReply();

    expect(chat.taskSuggestions, isNotEmpty);
    chat.clearTaskSuggestions();
    expect(chat.taskSuggestions, isEmpty);
  });
}
