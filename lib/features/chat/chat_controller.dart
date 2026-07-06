import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../settings/models/settings.dart';
import '../llm/ai_service.dart';
import '../llm/prompt/system_prompt.dart';
import '../tasks/models/task.dart';
import 'chat_repository.dart';
import 'coaching_api.dart';
import 'coaching_rule_engine.dart';
import 'models/message.dart';

/// Chat flow coordinator.
///
/// Responsibilities:
/// - maintain message history
/// - request coaching replies
/// - keep task suggestions in sync with the latest AI turn
/// - persist chat history locally
class ChatController extends ChangeNotifier {
  ChatController({
    required AiService aiService,
    required ChatRepository repository,
    CoachingApi? coachingApi,
    CoachingRuleEngine ruleEngine = const CoachingRuleEngine(),
    AiTone tone = AiTone.warm,
    CoachingIntensity coachingIntensity = CoachingIntensity.balanced,
  })  : _ai = aiService,
        _repo = repository,
        _coachingApi = coachingApi {
    _tone = tone;
    _coachingIntensity = coachingIntensity;
    _ruleEngine = ruleEngine;
  }

  final AiService _ai;
  final ChatRepository _repo;
  final CoachingApi? _coachingApi;
  late final CoachingRuleEngine _ruleEngine;

  late AiTone _tone;
  late CoachingIntensity _coachingIntensity;

  final List<ChatMessage> _messages = <ChatMessage>[];
  final List<TaskSuggestion> _taskSuggestions = <TaskSuggestion>[];
  final List<CoachingAction> _pendingActions = <CoachingAction>[];
  Future<void> _saveQueue = Future<void>.value();
  bool _isLoading = false;
  bool _isInitialized = false;
  String _errorMessage = '';
  String _currentGoal = '';
  String _currentFocusDomain = '';
  CoachingStage? _currentStage;
  bool _planLocked = false;
  String _currentPanelHint = '';

  List<ChatMessage> get messages => List.unmodifiable(_messages);
  List<TaskSuggestion> get taskSuggestions =>
      List.unmodifiable(_taskSuggestions);
  List<CoachingAction> get pendingActions => List.unmodifiable(_pendingActions);
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  String get errorMessage => _errorMessage;
  String get currentGoal => _currentGoal;
  String get currentFocusDomain => _currentFocusDomain;
  CoachingStage? get currentStage => _currentStage;
  String get currentPanelHint => _currentPanelHint;

  void updateTone(AiTone tone) {
    if (_tone == tone) return;
    _tone = tone;
  }

  void updateCoachingIntensity(CoachingIntensity intensity) {
    if (_coachingIntensity == intensity) return;
    _coachingIntensity = intensity;
  }

  Future<void> init() async {
    if (_isInitialized) return;
    final saved = _repo.loadMessages();
    _messages.addAll(saved);
    _isInitialized = true;
    notifyListeners();
  }

  Future<bool> addUserMessage(String text) async {
    final t = text.trim();
    if (t.isEmpty) return false;
    ChatMessage? lastUserMessage;
    for (final message in _messages.reversed) {
      if (message.role == ChatRole.user) {
        lastUserMessage = message;
        break;
      }
    }
    if (lastUserMessage != null &&
        lastUserMessage.text.trim() == t &&
        DateTime.now().difference(lastUserMessage.createdAt) <
            const Duration(seconds: 3)) {
      return false;
    }
    _taskSuggestions.clear();
    _pendingActions.clear();
    _currentGoal = '';
    _currentFocusDomain = '';
    _currentStage = null;
    _messages.add(
      ChatMessage(
        id: _id(),
        role: ChatRole.user,
        text: t,
        createdAt: DateTime.now(),
      ),
    );
    notifyListeners();
    await _persist();
    return true;
  }

  Future<void> requestAiReply() async {
    if (_isLoading || _messages.isEmpty) return;

    _isLoading = true;
    _errorMessage = '';
    notifyListeners();

    try {
      final latestUser = _messages.lastWhere(
        (m) => m.role == ChatRole.user,
        orElse: () => _messages.last,
      );
      final latestUserText = latestUser.text;

      // Build conversation history from the last 4 messages before the current
      // user turn, so the LLM can produce contextually-aware replies.
      final recentHistory = _messages
          .where((m) => m.role != ChatRole.system)
          .toList()
          .reversed
          .skip(1) // skip the current user message just added
          .take(4)
          .toList()
          .reversed
          .map(
            (m) => <String, String>{
              'role': m.role == ChatRole.user ? 'user' : 'assistant',
              'content': m.text,
            },
          )
          .toList();

      final cloudAnalysis = await _coachingApi?.analyze(
        latestUserText,
        planLocked: _planLocked,
        history: recentHistory,
      );
      final cloudSuggestions = cloudAnalysis?.reply?.suggestions ??
          cloudAnalysis?.suggestions ??
          const <TaskSuggestion>[];
      final cloudActions = cloudAnalysis?.reply?.actions ??
          cloudAnalysis?.actions ??
          const <CoachingAction>[];
      final cloudReplyText = cloudAnalysis?.reply?.text.trim() ?? '';

      if (cloudReplyText.isNotEmpty) {
        _planLocked = cloudAnalysis?.planLocked ?? _planLocked;
        _currentStage = cloudAnalysis?.stage;
        _messages.add(
          ChatMessage(
            id: _id(),
            role: ChatRole.ai,
            text: cloudReplyText,
            createdAt: DateTime.now(),
          ),
        );
        _currentGoal = cloudAnalysis?.focusGoal.trim().isNotEmpty == true
            ? cloudAnalysis!.focusGoal.trim()
            : cloudAnalysis?.reply?.goal.trim() ?? '';
        _currentFocusDomain = cloudAnalysis?.focusDomain.trim() ?? '';
        _currentPanelHint = cloudAnalysis?.panelHint.trim() ?? '';
        _setTaskSuggestions(
          primary: cloudSuggestions,
          fallback: const <TaskSuggestion>[],
        );
        _setPendingActions(cloudActions, latestInput: latestUserText);
        await _persist();
        return;
      }

      if (cloudAnalysis != null) {
        final ruleMessage = cloudAnalysis.ruleMessage?.trim() ?? '';
        if (ruleMessage.isNotEmpty) {
          _planLocked = cloudAnalysis.planLocked;
          _currentStage = cloudAnalysis.stage;
          _messages.add(
            ChatMessage(
              id: _id(),
              role: ChatRole.ai,
              text: ruleMessage,
              createdAt: DateTime.now(),
            ),
          );
          _currentGoal = cloudAnalysis.focusGoal.trim();
          _currentFocusDomain = cloudAnalysis.focusDomain.trim();
          _currentPanelHint = cloudAnalysis.panelHint.trim();
          _setTaskSuggestions(
            primary: cloudSuggestions,
            fallback: const <TaskSuggestion>[],
          );
          _setPendingActions(cloudActions, latestInput: latestUserText);
          await _persist();
          return;
        }
      }

      final ruleDecision = _ruleEngine.evaluate(
        latestUserText,
        intensity: _coachingIntensity,
      );
      if (ruleDecision != null) {
        _messages.add(
          ChatMessage(
            id: _id(),
            role: ChatRole.ai,
            text: ruleDecision.message,
            createdAt: DateTime.now(),
          ),
        );
        _currentStage = null;
        _currentFocusDomain = '';
        _setTaskSuggestions(
          primary: cloudSuggestions,
          fallback: _buildFallbackSuggestions(latestUserText),
        );
        _currentGoal = '';
        _setFallbackPendingActions(latestInput: latestUserText);
        await _persist();
        return;
      }

      final systemPrompt = buildSystemPrompt(_tone, _coachingIntensity);
      final req = AiChatRequest(
        messages: [
          AiMessage(role: 'system', content: systemPrompt),
          for (final m in _messages)
            AiMessage(
              role: switch (m.role) {
                ChatRole.user => 'user',
                ChatRole.ai => 'assistant',
                ChatRole.system => 'system',
              },
              content: m.text,
            ),
        ],
      );

      final reply = await _ai.sendChat(req);
      final text = reply.text.trim();
      if (text.isNotEmpty) {
        _messages.add(
          ChatMessage(
            id: _id(),
            role: ChatRole.ai,
            text: text,
            createdAt: DateTime.now(),
          ),
        );
        _currentStage = null;
        _currentFocusDomain = '';
        _setTaskSuggestions(
          primary: cloudSuggestions,
          fallback: _buildFallbackSuggestions(latestUserText),
        );
        _currentGoal = '';
        _setFallbackPendingActions(latestInput: latestUserText);
        await _persist();
      }
    } catch (e) {
      _errorMessage = '我这边刚刚卡住了一下，我们再试一次好不好？';
      if (kDebugMode) {
        print('AI reply error type: ${e.runtimeType}');
        print('AI reply error detail: $e');
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> clearHistory() async {
    _messages.clear();
    _taskSuggestions.clear();
    _pendingActions.clear();
    _currentGoal = '';
    _currentFocusDomain = '';
    _currentStage = null;
    _planLocked = false;
    _currentPanelHint = '';
    await _repo.clearMessages();
    notifyListeners();
  }

  void clearTaskSuggestions() {
    if (_taskSuggestions.isEmpty && _pendingActions.isEmpty) return;
    _taskSuggestions.clear();
    _pendingActions.clear();
    _currentGoal = '';
    _currentFocusDomain = '';
    _currentStage = null;
    _currentPanelHint = '';
    notifyListeners();
  }

  Future<void> makeSuggestionsLighter() async {
    if (_taskSuggestions.isEmpty) return;
    final lighter = _buildLighterSuggestions(_taskSuggestions);
    if (lighter.isEmpty) return;
    _currentStage = CoachingStage.refineOnly;
    _currentPanelHint = '';

    _messages.add(
      ChatMessage(
        id: _id(),
        role: ChatRole.ai,
        text: _buildLighterReplyText(lighter),
        createdAt: DateTime.now(),
      ),
    );
    _setTaskSuggestions(primary: lighter, fallback: const <TaskSuggestion>[]);
    _setPendingActions(_lockedPendingActions());
    await _persist();
    notifyListeners();
  }

  Future<void> correctWrongGoal() async {
    final goal = _currentGoal.trim();
    final text = goal.isEmpty
        ? '好，我可能抓偏了。你直接告诉我这次最想推进的那一件事，或者现在最急的是哪件，我按那个帮你整理。'
        : '好，我先不按“$goal”走。你直接告诉我这次最想推进的那一件事，或者现在最急的是哪件，我按那个帮你重新整理。';
    _messages.add(
      ChatMessage(
        id: _id(),
        role: ChatRole.ai,
        text: text,
        createdAt: DateTime.now(),
      ),
    );
    clearTaskSuggestions();
    await _persist();
  }

  Future<void> keepTalking() async {
    final goal = _currentGoal.trim();
    final text = goal.isEmpty
        ? '可以，我们先不急着进计划。你继续告诉我：你现在最卡的是哪一步，或者最不想碰的是哪一块？'
        : '可以，我们先不急着进计划。围绕“$goal”，你现在最卡的是哪一步，或者最不想碰的是哪一块？';
    _messages.add(
      ChatMessage(
        id: _id(),
        role: ChatRole.ai,
        text: text,
        createdAt: DateTime.now(),
      ),
    );
    clearTaskSuggestions();
    await _persist();
  }

  @override
  void dispose() {
    if (kDebugMode) {
      print('ChatController disposed');
    }
    super.dispose();
  }

  List<CoachingAction> _defaultPendingActions() {
    return const <CoachingAction>[
      CoachingAction.joinPlan,
      CoachingAction.makeLighter,
      CoachingAction.wrongGoal,
      CoachingAction.keepTalking,
    ];
  }

  List<CoachingAction> _lockedPendingActions() {
    return const <CoachingAction>[
      CoachingAction.keepTalking,
      CoachingAction.makeLighter,
      CoachingAction.wrongGoal,
    ];
  }

  /// softRefineWithJoinAvailable 阶段的按钮顺序：joinPlan 在末位
  /// 后端契约：[keepTalking, makeLighter, wrongGoal, joinPlan]
  List<CoachingAction> _softRefinePendingActions() {
    return const <CoachingAction>[
      CoachingAction.keepTalking,
      CoachingAction.makeLighter,
      CoachingAction.wrongGoal,
      CoachingAction.joinPlan,
    ];
  }

  List<CoachingAction> _actionsForCurrentPlanState() {
    return _actionsForStage(_currentStage) ??
        (_planLocked ? _lockedPendingActions() : _defaultPendingActions());
  }

  void _setPendingActions(
    List<CoachingAction> actions, {
    String latestInput = '',
  }) {
    final shouldRefineOnly = _currentStage == CoachingStage.refineOnly
        ? true
        : _shouldPreferRefineOnlyForInput(latestInput);
    final fallbackActions = shouldRefineOnly
        ? _lockedPendingActions()
        : _actionsForCurrentPlanState();
    final effectiveActions = actions.isEmpty
        ? fallbackActions
        : shouldRefineOnly
            ? actions.where((it) => it != CoachingAction.joinPlan).toList()
            : actions;
    _pendingActions
      ..clear()
      ..addAll(effectiveActions);
  }

  List<CoachingAction>? _actionsForStage(CoachingStage? stage) {
    switch (stage) {
      case CoachingStage.refineOnly:
        // [keepTalking, makeLighter, wrongGoal]，无 joinPlan
        return _lockedPendingActions();
      case CoachingStage.softRefineWithJoinAvailable:
        // [keepTalking, makeLighter, wrongGoal, joinPlan]，joinPlan 在末位
        return _softRefinePendingActions();
      case CoachingStage.planReady:
        // [joinPlan, makeLighter, wrongGoal, keepTalking]，joinPlan 在首位
        return _defaultPendingActions();
      case null:
        return null;
    }
  }

  void _setTaskSuggestions({
    required List<TaskSuggestion> primary,
    required List<TaskSuggestion> fallback,
  }) {
    final merged = _mergeSuggestions(primary, fallback);
    _taskSuggestions
      ..clear()
      ..addAll(merged);
  }

  List<TaskSuggestion> _mergeSuggestions(
    List<TaskSuggestion> primary,
    List<TaskSuggestion> fallback,
  ) {
    final List<TaskSuggestion> ordered = <TaskSuggestion>[];
    final Set<String> seen = <String>{};

    void append(List<TaskSuggestion> source) {
      for (final TaskSuggestion item in source) {
        final key = item.title
            .toLowerCase()
            .replaceAll(RegExp(r'\s+'), '')
            .replaceAll(RegExp(r'[^\w\u4e00-\u9fff]'), '');
        if (key.isEmpty || !seen.add(key)) continue;
        ordered.add(item);
        if (ordered.length >= 8) return;
      }
    }

    append(primary);
    if (ordered.length < 2) append(fallback);
    return ordered;
  }

  List<TaskSuggestion> _buildLighterSuggestions(List<TaskSuggestion> source) {
    final domainBased = _buildDomainBasedLighterSuggestions();
    if (domainBased.isNotEmpty) {
      return domainBased;
    }

    final lighter = <TaskSuggestion>[];
    for (final entry in source.take(3).toList().asMap().entries) {
      final title = _lightenTitle(entry.value.title, index: entry.key);
      if (title.trim().isEmpty) continue;
      lighter.add(TaskSuggestion(title: title.trim(), kind: entry.value.kind));
    }
    if (lighter.isEmpty && _currentGoal.trim().isNotEmpty) {
      lighter.add(
        TaskSuggestion(title: '先把$_currentGoal再缩小一点', kind: TaskKind.mainline),
      );
    }
    return lighter;
  }

  List<TaskSuggestion> _buildDomainBasedLighterSuggestions() {
    final titles = <String>[];
    switch (_currentFocusDomain.trim()) {
      case 'report':
        titles.addAll(const <String>['先确定这份内容最想回答的1个问题', '先写下1个你已经知道的要点']);
      case 'ppt':
        titles.addAll(const <String>['先确定这次只讲哪1个部分', '先写下1句最想让人记住的话']);
      case 'email':
        titles.addAll(const <String>['先写下这封邮件最想回复的1点', '先写1句最普通的回复']);
      case 'contact':
        titles.addAll(const <String>['先写下这次最想问的1个问题', '先写1句最普通的问法']);
      case 'resume':
        titles.addAll(const <String>['先挑1段最相关的经历', '先改1行最关键的内容']);
      case 'organize':
        titles.addAll(const <String>['先挑1小块开始整理', '先处理1样最显眼的杂物']);
    }

    if (titles.isEmpty) {
      final goal = _currentGoal.trim();
      if (goal.isNotEmpty) {
        titles.add('先把$goal再缩小一点');
      }
    }

    return titles
        .map((title) => TaskSuggestion(title: title, kind: TaskKind.mainline))
        .toList(growable: false);
  }

  List<TaskSuggestion> _buildFallbackSuggestions(String latestUserText) {
    if (_shouldPreferRefineOnlyForInput(latestUserText)) {
      return const <TaskSuggestion>[
        TaskSuggestion(title: '确定先推进哪一部分', kind: TaskKind.mainline),
        TaskSuggestion(title: '写下现在最急的1件事', kind: TaskKind.mainline),
      ];
    }
    return const <TaskSuggestion>[
      TaskSuggestion(title: '先说说现在最想推进的那一件事', kind: TaskKind.mainline),
    ];
  }

  void _setFallbackPendingActions({required String latestInput}) {
    _setPendingActions(_lockedPendingActions(), latestInput: latestInput);
  }

  bool _shouldPreferRefineOnlyForInput(String input) {
    if (_planLocked) return true;
    final text = input.trim();
    if (text.isEmpty) return false;
    if (_hasExplicitOrganizeInvite(text)) return false;
    if (_hasExplicitPriorityFocus(text)) return false;
    if (_hasMixedTaskDomainsWithoutPriority(text)) return true;
    return _containsAny(text, const <String>[
      '很乱',
      '乱掉了',
      '很多事情压着',
      '不知道先做哪个',
      '不知道先动哪个',
      '不知道先做哪件',
      '不知道先做哪部分',
      '不知道先弄哪个',
      '不知道先弄哪件',
    ]);
  }

  bool _hasExplicitOrganizeInvite(String input) {
    return _containsAny(input, const <String>[
      '帮我理一下',
      '帮我整理',
      '你也可以帮我',
      '该怎么开始',
      '怎么开始',
      '怎么开',
      '理成两步',
      '理成两三步',
      '拆成两步',
      '拆成两三步',
      '拆第一步',
      '先帮我拆第一步',
      '第一步就行',
      '先看看怎么开',
    ]);
  }

  bool _hasExplicitPriorityFocus(String input) {
    return _containsAny(input, const <String>[
      '最急的是',
      '最急的那件',
      '其实更想先',
      '但其实更想先',
      '其实更卡在',
      '我其实卡在',
      '我现在卡在',
    ]);
  }

  bool _hasMixedTaskDomainsWithoutPriority(String input) {
    final text = input.toLowerCase();
    if (_hasExplicitPriorityFocus(text)) return false;
    var domainCount = 0;
    if (_containsAny(text, const <String>['简历', '履历', '投岗', '投简历'])) {
      domainCount++;
    }
    if (_containsAny(text, const <String>[
      '邮件',
      '邮箱',
      '回邮件',
      '回复',
      'email',
      'message',
      '发消息',
      '联系',
    ])) {
      domainCount++;
    }
    if (_containsAny(text, const <String>['ppt', '汇报', '演示', 'slides'])) {
      domainCount++;
    }
    if (_containsAny(text, const <String>[
      '报告',
      '文档',
      '文章',
      '周报',
      '总结',
      '方案',
    ])) {
      domainCount++;
    }
    if (_containsAny(text, const <String>['整理', '收拾', '桌面', '文件夹'])) {
      domainCount++;
    }
    return domainCount >= 2;
  }

  bool _containsAny(String text, List<String> needles) {
    for (final needle in needles) {
      if (text.contains(needle)) return true;
    }
    return false;
  }

  String _lightenTitle(String title, {required int index}) {
    var value = title.trim();
    if (value.isEmpty) return value;
    value = value.replaceAll('3个', '1个');
    value = value.replaceAll('三个', '一个');
    value = value.replaceAll('3页', '1页');
    value = value.replaceAll('三页', '一页');
    value = value.replaceAll('3段', '1段');
    value = value.replaceAll('三段', '一段');
    if (value.startsWith('确定') && !value.startsWith('先确定')) {
      value = '先$value';
    }
    if (index == 0 && !value.startsWith('打开') && !value.startsWith('先')) {
      value = '先做这一步：$value';
    }
    return value;
  }

  String _buildLighterReplyText(List<TaskSuggestion> lighter) {
    final intro = _currentGoal.trim().isEmpty
        ? '好，我们把它再缩小一点。'
        : '好，我们把“$_currentGoal”再缩小一点。';
    final lines = <String>[intro, '', '先试这几步：'];
    for (final entry in lighter.asMap().entries) {
      lines.add('${entry.key + 1}. ${entry.value.title}');
    }
    lines.add('');
    if (_planLocked) {
      lines.add('如果还是重，我们就继续缩小一点。你现在最想先试哪一步？');
    } else {
      lines.add('要不要我把这几步整理进计划里？如果还是重，我们可以继续缩小。');
    }
    return lines.join('\n');
  }

  Future<void> _persist() {
    final snapshot = List<ChatMessage>.of(_messages);
    _saveQueue =
        _saveQueue.catchError((_) {}).then((_) => _repo.saveMessages(snapshot));
    return _saveQueue;
  }

  String _id() {
    final ms = DateTime.now().millisecondsSinceEpoch;
    final r = Random().nextInt(9999).toString().padLeft(4, '0');
    return '$ms$r';
  }
}
