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
  _FakeAiService(this._reply);

  final String _reply;

  @override
  Future<AiChatReply> sendChat(AiChatRequest request) async {
    return AiChatReply(text: _reply);
  }
}

class _FakeCoachingApi extends CoachingApi {
  _FakeCoachingApi(this._result)
      : super(
          http: HttpClient.create(),
          getAccessToken: () async => null,
        );

  final CoachingAnalyzeResult Function(String input, bool planLocked) _result;

  @override
  Future<CoachingAnalyzeResult?> analyze(
    String input, {
    bool planLocked = false,
    List<Map<String, String>> history = const [],
  }) async =>
      _result(input, planLocked);
}

Future<ChatController> _buildChatController({
  required AiService aiService,
  CoachingApi? coachingApi,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final storage = await LocalStorage.init();
  final repo = ChatRepository(storage, userId: '1');
  final chat = ChatController(
    aiService: aiService,
    repository: repo,
    coachingApi: coachingApi,
  );
  await chat.init();
  return chat;
}

void main() {
  setUpAll(() {
    dotenv.testLoad(
      fileInput: 'LLM_MODE=fake\nAUTH_BASE_URL=http://127.0.0.1:8080\n',
    );
  });

  test(
    'ChatController: local free-form AI reply does not synthesize semantic task suggestions',
    () async {
      final chat = await _buildChatController(
        aiService: _FakeAiService(
          '第一步：打开文档\n第二步：整理要点\n第三步：拆成小任务',
        ),
      );

      chat.addUserMessage('我需要一个计划');
      await chat.requestAiReply();

      expect(chat.messages.last.text, isNotEmpty);
      expect(chat.taskSuggestions.length, 1);
      expect(
        chat.taskSuggestions.first.title,
        '先说说现在最想推进的那一件事',
      );
      expect(chat.pendingActions, isNot(contains(CoachingAction.joinPlan)));
    },
  );

  test(
    'ChatController: clearTaskSuggestions clears pending suggestions',
    () async {
      final chat = await _buildChatController(
        aiService: _FakeAiService(
          '第一步：打开文档\n第二步：整理要点\n第三步：拆成小任务',
        ),
      );

      chat.addUserMessage('x');
      await chat.requestAiReply();

      expect(chat.taskSuggestions, isNotEmpty);
      chat.clearTaskSuggestions();
      expect(chat.taskSuggestions, isEmpty);
      expect(chat.pendingActions, isEmpty);
    },
  );

  test(
    'ChatController: prefers cloud reply text and exposes pending actions',
    () async {
      final chat = await _buildChatController(
        aiService: _FakeAiService('本地回复不会被用到'),
        coachingApi: _FakeCoachingApi(
          (_, __) => const CoachingAnalyzeResult(
            stage: CoachingStage.planReady,
            focusDomain: 'report',
            suggestions: <TaskSuggestion>[
              TaskSuggestion(title: '打开报告文档', kind: TaskKind.mainline),
              TaskSuggestion(title: '列出三个要点', kind: TaskKind.bait),
            ],
            reply: CoachingReply(
              text: '你现在不是不想做，而是这件事有点重。我们可以先从打开报告文档开始。',
              receive: '你现在不是不想做，而是这件事有点重。',
              goal: '打开报告文档',
              question: '要不要我把这几步整理进计划里？',
              suggestions: <TaskSuggestion>[
                TaskSuggestion(title: '打开报告文档', kind: TaskKind.mainline),
                TaskSuggestion(title: '列出三个要点', kind: TaskKind.bait),
              ],
              actions: <CoachingAction>[
                CoachingAction.joinPlan,
                CoachingAction.makeLighter,
                CoachingAction.keepTalking,
              ],
            ),
            actions: <CoachingAction>[
              CoachingAction.joinPlan,
              CoachingAction.makeLighter,
              CoachingAction.keepTalking,
            ],
          ),
        ),
      );

      chat.addUserMessage('我要写报告');
      await chat.requestAiReply();

      expect(chat.messages.last.text, contains('打开报告文档'));
      expect(chat.taskSuggestions.length, 2);
      expect(chat.taskSuggestions.first.title, '打开报告文档');
      expect(chat.pendingActions, contains(CoachingAction.makeLighter));
      if (chat.pendingActions.contains(CoachingAction.joinPlan)) {
        expect(
          chat.pendingActions.first,
          CoachingAction.joinPlan,
          reason: '如果 planReady 阶段提供 joinPlan，应放在首位',
        );
      }
      expect(chat.currentGoal, '打开报告文档');
    },
  );

  test(
    'ChatController: makeSuggestionsLighter returns to refine-only with domain-based suggestions',
    () async {
      final chat = await _buildChatController(
        aiService: _FakeAiService('本地回复不会被用到'),
        coachingApi: _FakeCoachingApi(
          (_, __) => const CoachingAnalyzeResult(
            stage: CoachingStage.planReady,
            focusDomain: 'report',
            suggestions: <TaskSuggestion>[
              TaskSuggestion(title: '确定报告要回答的3个问题', kind: TaskKind.mainline),
              TaskSuggestion(title: '列出3个核心要点', kind: TaskKind.bait),
            ],
            reply: CoachingReply(
              text: '我们先把报告开起来。',
              receive: '我们先把报告开起来。',
              goal: '确定报告要回答的3个问题',
              question: '要不要我帮你再缩小一点？',
              suggestions: <TaskSuggestion>[
                TaskSuggestion(title: '确定报告要回答的3个问题', kind: TaskKind.mainline),
                TaskSuggestion(title: '列出3个核心要点', kind: TaskKind.bait),
              ],
              actions: <CoachingAction>[
                CoachingAction.makeLighter,
              ],
            ),
            actions: <CoachingAction>[
              CoachingAction.makeLighter,
            ],
          ),
        ),
      );

      chat.addUserMessage('我要写报告');
      await chat.requestAiReply();
      expect(chat.currentFocusDomain, 'report');
      await chat.makeSuggestionsLighter();

      expect(chat.messages.last.text, contains('再缩小一点'));
      expect(chat.taskSuggestions.first.title, contains('1个'));
      expect(chat.currentStage, CoachingStage.refineOnly);
      expect(chat.pendingActions, isNot(contains(CoachingAction.joinPlan)));
    },
  );

  test(
    'ChatController: correctWrongGoal references current goal and clears suggestions',
    () async {
      final chat = await _buildChatController(
        aiService: _FakeAiService('unused'),
        coachingApi: _FakeCoachingApi(
          (_, __) => const CoachingAnalyzeResult(
            suggestions: <TaskSuggestion>[
              TaskSuggestion(title: '打开报告文档', kind: TaskKind.mainline),
            ],
            reply: CoachingReply(
              text: '我先帮你把报告开起来。',
              receive: '我先帮你把报告开起来。',
              goal: '打开报告文档',
              question: '要不要放进计划里？',
              suggestions: <TaskSuggestion>[
                TaskSuggestion(title: '打开报告文档', kind: TaskKind.mainline),
              ],
              actions: <CoachingAction>[
                CoachingAction.wrongGoal,
              ],
            ),
            actions: <CoachingAction>[
              CoachingAction.wrongGoal,
            ],
          ),
        ),
      );

      chat.addUserMessage('x');
      await chat.requestAiReply();

      chat.correctWrongGoal();

      expect(chat.messages.last.text, contains('打开报告文档'));
      expect(chat.messages.last.text, contains('最想推进'));
      expect(chat.taskSuggestions, isEmpty);
      expect(chat.pendingActions, isEmpty);
      expect(chat.currentGoal, isEmpty);
    },
  );

  test(
    'ChatController: keepTalking asks for blocked step and clears suggestions',
    () async {
      final chat = await _buildChatController(
        aiService: _FakeAiService('unused'),
        coachingApi: _FakeCoachingApi(
          (_, __) => const CoachingAnalyzeResult(
            suggestions: <TaskSuggestion>[
              TaskSuggestion(
                title: '确定这封邮件最需要回复的2点',
                kind: TaskKind.mainline,
              ),
            ],
            reply: CoachingReply(
              text: '我先陪你把邮件这件事理一理。',
              receive: '我先陪你把邮件这件事理一理。',
              goal: '确定这封邮件最需要回复的2点',
              question: '要不要继续聊一下？',
              suggestions: <TaskSuggestion>[
                TaskSuggestion(
                  title: '确定这封邮件最需要回复的2点',
                  kind: TaskKind.mainline,
                ),
              ],
              actions: <CoachingAction>[
                CoachingAction.keepTalking,
              ],
            ),
            actions: <CoachingAction>[
              CoachingAction.keepTalking,
            ],
          ),
        ),
      );

      chat.addUserMessage('x');
      await chat.requestAiReply();

      chat.keepTalking();

      expect(chat.messages.last.text, contains('确定这封邮件最需要回复的2点'));
      expect(chat.messages.last.text, contains('最卡'));
      expect(chat.taskSuggestions, isEmpty);
      expect(chat.pendingActions, isEmpty);
      expect(chat.currentGoal, isEmpty);
    },
  );

  test(
    'ChatController: generic mixed-task fallback stays refine-only without join plan',
    () async {
      final chat = await _buildChatController(
        aiService: _FakeAiService(
          '我在，我听见你了。\n\n你刚刚说：我今天还要改简历，还得准备明天汇报。\n\n我们先别急着一下子定下来。',
        ),
      );

      chat.addUserMessage('我今天要改简历、回邮件、还得准备明天汇报，现在脑子很乱，不知道先动哪个。');
      await chat.requestAiReply();

      expect(
        chat.pendingActions,
        isNot(contains(CoachingAction.joinPlan)),
      );
      expect(
        chat.pendingActions,
        containsAll(<CoachingAction>[
          CoachingAction.keepTalking,
          CoachingAction.makeLighter,
          CoachingAction.wrongGoal,
        ]),
      );
      expect(chat.taskSuggestions, isNotEmpty);
      expect(chat.taskSuggestions.first.title, '确定先推进哪一部分');
      expect(
        chat.taskSuggestions.map((item) => item.title),
        contains('写下现在最急的1件事'),
      );
    },
  );

  test(
    'ChatController: strips join plan from cloud actions for generic mixed-task refine-only input',
    () async {
      final chat = await _buildChatController(
        aiService: _FakeAiService('unused'),
        coachingApi: _FakeCoachingApi(
          (_, __) => const CoachingAnalyzeResult(
            suggestions: <TaskSuggestion>[
              TaskSuggestion(title: '确定先推进哪一部分', kind: TaskKind.mainline),
              TaskSuggestion(title: '写下现在最急的1件事', kind: TaskKind.mainline),
            ],
            reply: CoachingReply(
              text: '你现在不是没想法，更像是这件事一下子太重了。',
              receive: '你现在不是没想法，更像是这件事一下子太重了。',
              goal: '确定先推进哪一部分',
              question: '要不我先陪你挑出现在最该先动的那一件，再把它缩小一点？',
              suggestions: <TaskSuggestion>[
                TaskSuggestion(title: '确定先推进哪一部分', kind: TaskKind.mainline),
                TaskSuggestion(title: '写下现在最急的1件事', kind: TaskKind.mainline),
              ],
              actions: <CoachingAction>[
                CoachingAction.joinPlan,
                CoachingAction.keepTalking,
                CoachingAction.makeLighter,
                CoachingAction.wrongGoal,
              ],
            ),
            actions: <CoachingAction>[
              CoachingAction.joinPlan,
              CoachingAction.keepTalking,
              CoachingAction.makeLighter,
              CoachingAction.wrongGoal,
            ],
          ),
        ),
      );

      chat.addUserMessage('我今天要改简历、回邮件、还得准备明天汇报，现在脑子很乱，不知道先动哪个。');
      await chat.requestAiReply();

      expect(chat.pendingActions, isNot(contains(CoachingAction.joinPlan)));
      expect(
        chat.pendingActions,
        containsAll(<CoachingAction>[
          CoachingAction.keepTalking,
          CoachingAction.makeLighter,
          CoachingAction.wrongGoal,
        ]),
      );
    },
  );

  test(
    'ChatController: preserves no-plan-yet lock across turns until explicitly released',
    () async {
      final chat = await _buildChatController(
        aiService: _FakeAiService('unused'),
        coachingApi: _FakeCoachingApi((input, planLocked) {
          if (input.contains('先别给我计划')) {
            return const CoachingAnalyzeResult(
              planLocked: true,
              suggestions: <TaskSuggestion>[
                TaskSuggestion(title: '打开文档写标题', kind: TaskKind.mainline),
              ],
              reply: CoachingReply(
                text: '那我们先不急着定下来，先陪你把它理顺一点。',
                receive: '那我们先不急着定下来，先陪你把它理顺一点。',
                goal: '打开文档写标题',
                question: '你现在最卡的是哪一块？',
                suggestions: <TaskSuggestion>[
                  TaskSuggestion(title: '打开文档写标题', kind: TaskKind.mainline),
                ],
                actions: <CoachingAction>[
                  CoachingAction.keepTalking,
                  CoachingAction.makeLighter,
                  CoachingAction.wrongGoal,
                ],
              ),
              actions: <CoachingAction>[
                CoachingAction.keepTalking,
                CoachingAction.makeLighter,
                CoachingAction.wrongGoal,
              ],
            );
          }
          return CoachingAnalyzeResult(
            planLocked: planLocked,
            suggestions: const <TaskSuggestion>[
              TaskSuggestion(title: '先把第一步缩小一点', kind: TaskKind.mainline),
            ],
            reply: CoachingReply(
              text: '我们先继续把它缩小一点。',
              receive: '我们先继续把它缩小一点。',
              goal: '先把第一步缩小一点',
              question: '你想先试哪一步？',
              suggestions: const <TaskSuggestion>[
                TaskSuggestion(title: '先把第一步缩小一点', kind: TaskKind.mainline),
              ],
              actions: planLocked
                  ? const <CoachingAction>[
                      CoachingAction.keepTalking,
                      CoachingAction.makeLighter,
                      CoachingAction.wrongGoal,
                    ]
                  : const <CoachingAction>[
                      CoachingAction.joinPlan,
                      CoachingAction.makeLighter,
                      CoachingAction.keepTalking,
                    ],
            ),
            actions: planLocked
                ? const <CoachingAction>[
                    CoachingAction.keepTalking,
                    CoachingAction.makeLighter,
                    CoachingAction.wrongGoal,
                  ]
                : const <CoachingAction>[
                    CoachingAction.joinPlan,
                    CoachingAction.makeLighter,
                    CoachingAction.keepTalking,
                  ],
          );
        }),
      );

      chat.addUserMessage('你先别给我计划，我只是想说一说');
      await chat.requestAiReply();
      expect(chat.pendingActions, isNot(contains(CoachingAction.joinPlan)));

      chat.addUserMessage('启动阶段');
      await chat.requestAiReply();
      expect(chat.pendingActions, isNot(contains(CoachingAction.joinPlan)));
    },
  );

  test(
    'ChatController: stores explicit stage and focus fields from cloud analysis',
    () async {
      final chat = await _buildChatController(
        aiService: _FakeAiService('unused'),
        coachingApi: _FakeCoachingApi(
          (_, __) => const CoachingAnalyzeResult(
            stage: CoachingStage.planReady,
            focusDomain: 'report',
            focusGoal: '打开报告文档',
            suggestions: <TaskSuggestion>[
              TaskSuggestion(
                title: '打开报告文档',
                kind: TaskKind.mainline,
              ),
            ],
            reply: CoachingReply(
              text: '我们可以先打开报告文档。',
              receive: '我们可以先打开报告文档。',
              goal: '打开报告文档',
              question: '要不要我把这几步整理进计划里？',
              suggestions: <TaskSuggestion>[
                TaskSuggestion(
                  title: '打开报告文档',
                  kind: TaskKind.mainline,
                ),
              ],
              actions: <CoachingAction>[CoachingAction.joinPlan],
            ),
            actions: <CoachingAction>[CoachingAction.joinPlan],
          ),
        ),
      );

      chat.addUserMessage('我要写报告');
      await chat.requestAiReply();

      expect(chat.currentStage, CoachingStage.planReady);
      expect(chat.currentFocusDomain, 'report');
      expect(chat.currentGoal, '打开报告文档');
    },
  );

  test(
    'ChatController: explicit refine-only stage suppresses join plan even without local heuristic trigger',
    () async {
      final chat = await _buildChatController(
        aiService: _FakeAiService('unused'),
        coachingApi: _FakeCoachingApi(
          (_, __) => const CoachingAnalyzeResult(
            stage: CoachingStage.refineOnly,
            focusDomain: 'report',
            focusGoal: '先找到最容易动的第一步',
            suggestions: <TaskSuggestion>[
              TaskSuggestion(
                title: '先找到最容易动的第一步',
                kind: TaskKind.mainline,
              ),
            ],
            reply: CoachingReply(
              text: '那我们先不急着定下来，先把它理顺一点。',
              receive: '那我们先不急着定下来，先把它理顺一点。',
              goal: '先找到最容易动的第一步',
              question: '你现在最卡的是哪一块？',
              suggestions: <TaskSuggestion>[
                TaskSuggestion(
                  title: '先找到最容易动的第一步',
                  kind: TaskKind.mainline,
                ),
              ],
              actions: <CoachingAction>[
                CoachingAction.joinPlan,
                CoachingAction.keepTalking,
                CoachingAction.makeLighter,
                CoachingAction.wrongGoal,
              ],
            ),
            actions: <CoachingAction>[
              CoachingAction.joinPlan,
              CoachingAction.keepTalking,
              CoachingAction.makeLighter,
              CoachingAction.wrongGoal,
            ],
          ),
        ),
      );

      chat.addUserMessage('我想先推进这件事');
      await chat.requestAiReply();

      expect(chat.currentStage, CoachingStage.refineOnly);
      expect(chat.pendingActions, isNot(contains(CoachingAction.joinPlan)));
      expect(
        chat.pendingActions,
        containsAll(<CoachingAction>[
          CoachingAction.keepTalking,
          CoachingAction.makeLighter,
          CoachingAction.wrongGoal,
        ]),
      );
    },
  );

  test(
    'ChatController: emotional input keeps a stable stage and core actions',
    () async {
      final chat = await _buildChatController(
        aiService: _FakeAiService('unused'),
        coachingApi: _FakeCoachingApi(
          (_, __) => const CoachingAnalyzeResult(
            stage: CoachingStage.refineOnly,
            focusDomain: 'emotion',
            focusGoal: '先把现在这阵难过缓一缓',
            suggestions: <TaskSuggestion>[
              TaskSuggestion(
                title: '先把这阵情绪稳一稳',
                kind: TaskKind.recovery,
              ),
              TaskSuggestion(
                title: '找出让自己难过的原因',
                kind: TaskKind.mainline,
              ),
            ],
            reply: CoachingReply(
              text: '我先陪你把这段感受收一收，我们先不用急着定下来。',
              receive: '我先陪你把这段感受收一收，我们先不用急着定下来。',
              goal: '先把现在这阵难过缓一缓',
              question: '你想先说说发生了什么，还是先缓一缓？',
              suggestions: <TaskSuggestion>[
                TaskSuggestion(
                  title: '先把这阵情绪稳一稳',
                  kind: TaskKind.recovery,
                ),
                TaskSuggestion(
                  title: '找出让自己难过的原因',
                  kind: TaskKind.mainline,
                ),
              ],
              actions: <CoachingAction>[
                CoachingAction.keepTalking,
                CoachingAction.makeLighter,
                CoachingAction.wrongGoal,
              ],
            ),
            actions: <CoachingAction>[
              CoachingAction.keepTalking,
              CoachingAction.makeLighter,
              CoachingAction.wrongGoal,
            ],
          ),
        ),
      );

      chat.addUserMessage('我好难过现在');
      await chat.requestAiReply();

      expect(chat.currentStage, CoachingStage.refineOnly);
      expect(chat.currentFocusDomain, 'emotion');
      expect(chat.currentGoal, '先把现在这阵难过缓一缓');
      expect(
        chat.pendingActions,
        containsAll(<CoachingAction>[
          CoachingAction.keepTalking,
          CoachingAction.makeLighter,
          CoachingAction.wrongGoal,
        ]),
      );
      expect(chat.pendingActions, isNot(contains(CoachingAction.joinPlan)));
      expect(chat.taskSuggestions.first.title, '先把这阵情绪稳一稳');
    },
  );

  test(
    'ChatController: contact-blocker input keeps stable focus and core actions',
    () async {
      final chat = await _buildChatController(
        aiService: _FakeAiService('unused'),
        coachingApi: _FakeCoachingApi(
          (_, __) => const CoachingAnalyzeResult(
            stage: CoachingStage.refineOnly,
            focusDomain: 'contact',
            focusGoal: '先给老师发消息问清楚要求',
            suggestions: <TaskSuggestion>[
              TaskSuggestion(
                title: '打开对话框写第一句',
                kind: TaskKind.mainline,
              ),
              TaskSuggestion(
                title: '写下这次最想问的1个问题',
                kind: TaskKind.mainline,
              ),
            ],
            reply: CoachingReply(
              text: '我先陪你把这件事理顺一下，先别急着往前跳。',
              receive: '我先陪你把这件事理顺一下，先别急着往前跳。',
              goal: '先给老师发消息问清楚要求',
              question: '你想先写开头，还是先把问题列出来？',
              suggestions: <TaskSuggestion>[
                TaskSuggestion(
                  title: '打开对话框写第一句',
                  kind: TaskKind.mainline,
                ),
                TaskSuggestion(
                  title: '写下这次最想问的1个问题',
                  kind: TaskKind.mainline,
                ),
              ],
              actions: <CoachingAction>[
                CoachingAction.keepTalking,
                CoachingAction.makeLighter,
                CoachingAction.wrongGoal,
              ],
            ),
            actions: <CoachingAction>[
              CoachingAction.keepTalking,
              CoachingAction.makeLighter,
              CoachingAction.wrongGoal,
            ],
          ),
        ),
      );

      chat.addUserMessage('我怕问老师显得很蠢');
      await chat.requestAiReply();

      expect(chat.currentStage, CoachingStage.refineOnly);
      expect(chat.currentFocusDomain, 'contact');
      expect(chat.currentGoal, '先给老师发消息问清楚要求');
      expect(
        chat.pendingActions,
        containsAll(<CoachingAction>[
          CoachingAction.keepTalking,
          CoachingAction.makeLighter,
          CoachingAction.wrongGoal,
        ]),
      );
      expect(chat.pendingActions, isNot(contains(CoachingAction.joinPlan)));
      expect(chat.taskSuggestions.first.title, '打开对话框写第一句');
    },
  );
}
