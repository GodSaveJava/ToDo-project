import 'dart:math';

import 'package:flutter/foundation.dart';

import '../settings/models/settings.dart';
import '../llm/ai_service.dart';
import '../llm/prompt/system_prompt.dart';
import '../tasks/task_extraction_engine.dart';
import '../tasks/models/task.dart';
import 'chat_repository.dart';
import 'coaching_api.dart';
import 'coaching_rule_engine.dart';
import 'models/message.dart';

/// 聊天核心状态
/// - 维护消息列表
/// - 启动时从持久化加载历史消息
/// - AI 回复时根据当前 AiTone 动态选择 system prompt
/// - AI 回复后自动提取任务建议并推送到 TaskController
/// - 每次消息变更后自动保存
class ChatController extends ChangeNotifier {
  ChatController({
    required AiService aiService,
    required TaskExtractionEngine extractionEngine,
    required ChatRepository repository,
    CoachingApi? coachingApi,
    CoachingRuleEngine ruleEngine = const CoachingRuleEngine(),
    AiTone tone = AiTone.warm,
    CoachingIntensity coachingIntensity = CoachingIntensity.balanced,
  })  : _ai = aiService,
        _extractor = extractionEngine,
        _repo = repository,
        _coachingApi = coachingApi {
    _tone = tone;
    _coachingIntensity = coachingIntensity;
    _ruleEngine = ruleEngine;
  }

  final AiService _ai;
  final TaskExtractionEngine _extractor;
  final ChatRepository _repo;
  final CoachingApi? _coachingApi;
  late final CoachingRuleEngine _ruleEngine;

  late AiTone _tone;
  late CoachingIntensity _coachingIntensity;

  final List<ChatMessage> _messages = <ChatMessage>[];
  final List<TaskSuggestion> _taskSuggestions = <TaskSuggestion>[];
  bool _isLoading = false;
  bool _isInitialized = false;
  String _errorMessage = '';

  List<ChatMessage> get messages => List.unmodifiable(_messages);
  List<TaskSuggestion> get taskSuggestions => List.unmodifiable(_taskSuggestions);
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  String get errorMessage => _errorMessage;

  /// 外部更新语气（由 SettingsController 变化时触发）
  void updateTone(AiTone tone) {
    if (_tone == tone) return;
    _tone = tone;
  }

  void updateCoachingIntensity(CoachingIntensity intensity) {
    if (_coachingIntensity == intensity) return;
    _coachingIntensity = intensity;
  }

  /// 启动时调用：从本地加载历史消息
  Future<void> init() async {
    if (_isInitialized) return;
    final saved = _repo.loadMessages();
    _messages.addAll(saved);
    _isInitialized = true;
    notifyListeners();
  }

  void addUserMessage(String text) {
    final t = text.trim();
    if (t.isEmpty) return;
    // 新消息开始：清掉上一次 AI 提取的任务建议，避免悬挂在输入框下方。
    _taskSuggestions.clear();
    _taskSuggestions.clear();
    _messages.add(
      ChatMessage(
        id: _id(),
        role: ChatRole.user,
        text: t,
        createdAt: DateTime.now(),
      ),
    );
    notifyListeners();
    _persist();
  }

  Future<void> requestAiReply() async {
    if (_isLoading) return;
    if (_messages.isEmpty) return;

    _isLoading = true;
    _errorMessage = '';
    notifyListeners();

    try {
      // 根据当前语气动态选 system prompt
      final latestUser = _messages.lastWhere(
        (m) => m.role == ChatRole.user,
        orElse: () => _messages.last,
      );
      final latestUserText = latestUser.text;
      final cloudAnalysis = await _coachingApi?.analyze(latestUserText);
      if (cloudAnalysis != null) {
        _taskSuggestions
          ..clear()
          ..addAll(cloudAnalysis.suggestions);
        final ruleMessage = cloudAnalysis.ruleMessage?.trim() ?? '';
        if (ruleMessage.isNotEmpty) {
          _messages.add(
            ChatMessage(
              id: _id(),
              role: ChatRole.ai,
              text: ruleMessage,
              createdAt: DateTime.now(),
            ),
          );
          _persist();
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
        _extractAndQueueTaskSuggestions();
        _persist();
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
        _extractAndQueueTaskSuggestions();
        _persist();
      }
    } catch (e) {
      _errorMessage = '我这边刚刚卡了一下…我们再试一次好不好？';
      if (kDebugMode) {
        // ignore: avoid_print
        print('AI reply error type: ${e.runtimeType}');
        print('AI reply error detail: $e');
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// 清空聊天记录（含持久化）
  Future<void> clearHistory() async {
    _messages.clear();
    _taskSuggestions.clear();
    await _repo.clearMessages();
    notifyListeners();
  }

  /// 用户选择“不用加入任务”时调用
  void clearTaskSuggestions() {
    if (_taskSuggestions.isEmpty) return;
    _taskSuggestions.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    if (kDebugMode) {
      // ignore: avoid_print
      print('ChatController disposed');
    }
    super.dispose();
  }

  // ─── 私有 ────────────────────────────────────────────────

  void _extractAndQueueTaskSuggestions() {
    final suggestions = _extractor.suggestTasksFromMessages(_messages);
    _taskSuggestions
      ..clear()
      ..addAll(suggestions);
  }

  void _persist() {
    _repo.saveMessages(_messages);
  }

  String _id() {
    final ms = DateTime.now().millisecondsSinceEpoch;
    final r = Random().nextInt(9999).toString().padLeft(4, '0');
    return '$ms$r';
  }
}
