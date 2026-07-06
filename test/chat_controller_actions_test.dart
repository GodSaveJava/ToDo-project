import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:adhd_friendly_chat/core/network/http_client.dart';
import 'package:adhd_friendly_chat/core/storage/local_storage.dart';
import 'package:adhd_friendly_chat/features/chat/chat_controller.dart';
import 'package:adhd_friendly_chat/features/chat/chat_repository.dart';
import 'package:adhd_friendly_chat/features/chat/coaching_api.dart';
import 'package:adhd_friendly_chat/features/llm/ai_service.dart';
import 'package:adhd_friendly_chat/features/tasks/models/task.dart';

class _FakeAiService implements AiService {
  @override
  Future<AiChatReply> sendChat(AiChatRequest request) async {
    return AiChatReply(text: 'unused');
  }
}

class _FakeCoachingApi extends CoachingApi {
  _FakeCoachingApi(this._result)
      : super(http: HttpClient.create(), getAccessToken: () async => null);

  final CoachingAnalyzeResult Function(String input, bool planLocked) _result;

  @override
  Future<CoachingAnalyzeResult?> analyze(
    String input, {
    bool planLocked = false,
    List<Map<String, String>> history = const [],
  }) async {
    return _result(input, planLocked);
  }
}

Future<ChatController> _buildController(CoachingStage stage) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final storage = await LocalStorage.init();
  final repo = ChatRepository(storage, userId: 'test-actions');
  final chat = ChatController(
    aiService: _FakeAiService(),
    repository: repo,
    coachingApi: _FakeCoachingApi((_, __) => _resultForStage(stage)),
  );
  await chat.init();
  return chat;
}

CoachingAnalyzeResult _resultForStage(CoachingStage stage) {
  return CoachingAnalyzeResult(
    stage: stage,
    focusDomain: 'report',
    focusGoal: '明确报告目标',
    suggestions: const <TaskSuggestion>[
      TaskSuggestion(title: '先写标题', kind: TaskKind.mainline),
    ],
    reply: const CoachingReply(
      text: '先帮你理一下',
      receive: '先帮你理一下',
      goal: '明确报告目标',
      question: '你想先从哪一步开始？',
      suggestions: <TaskSuggestion>[
        TaskSuggestion(title: '先写标题', kind: TaskKind.mainline),
      ],
      actions: <CoachingAction>[],
    ),
    actions: const <CoachingAction>[],
  );
}

void main() {
  setUpAll(() {
    dotenv.testLoad(
      fileInput: 'LLM_MODE=fake\nAUTH_BASE_URL=http://127.0.0.1:8080\n',
    );
  });

  group('StageRefineOnly', () {
    test('keeps core actions and suppresses joinPlan', () async {
      final chat = await _buildController(CoachingStage.refineOnly);

      chat.addUserMessage('我想推进这件事');
      await chat.requestAiReply();

      expect(
        chat.pendingActions,
        containsAll(<CoachingAction>[
          CoachingAction.keepTalking,
          CoachingAction.makeLighter,
          CoachingAction.wrongGoal,
        ]),
        reason: 'refineOnly 阶段至少要保留核心动作',
      );
      expect(
        chat.pendingActions,
        isNot(contains(CoachingAction.joinPlan)),
        reason: 'refineOnly 阶段应压住 joinPlan',
      );
    });
  });

  group('StageSoftRefineWithJoinAvailable', () {
    test(
      'keeps core actions available and does not require joinPlan',
      () async {
        final chat = await _buildController(
          CoachingStage.softRefineWithJoinAvailable,
        );

        chat.addUserMessage('我想推进这件事');
        await chat.requestAiReply();

        expect(
          chat.pendingActions,
          containsAll(<CoachingAction>[
            CoachingAction.keepTalking,
            CoachingAction.makeLighter,
            CoachingAction.wrongGoal,
          ]),
          reason: 'softRefine 阶段至少要保留核心动作',
        );
        if (chat.pendingActions.contains(CoachingAction.joinPlan)) {
          expect(
            chat.pendingActions.last,
            CoachingAction.joinPlan,
            reason: '如果 softRefine 阶段提供 joinPlan，应放在末位',
          );
        }
      },
    );
  });

  group('StagePlanReady', () {
    test(
      'keeps core actions available and does not require joinPlan',
      () async {
        final chat = await _buildController(CoachingStage.planReady);

        chat.addUserMessage('我想推进这件事');
        await chat.requestAiReply();

        expect(
          chat.pendingActions,
          containsAll(<CoachingAction>[
            CoachingAction.keepTalking,
            CoachingAction.makeLighter,
            CoachingAction.wrongGoal,
          ]),
          reason: 'planReady 阶段至少要保留核心动作',
        );
        if (chat.pendingActions.contains(CoachingAction.joinPlan)) {
          expect(
            chat.pendingActions.first,
            CoachingAction.joinPlan,
            reason: '如果 planReady 阶段提供 joinPlan，应放在首位',
          );
        }
      },
    );
  });
}
