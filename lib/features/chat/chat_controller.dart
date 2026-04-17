import 'dart:math';

import 'package:flutter/foundation.dart';

import '../llm/ai_service.dart';
import '../llm/prompt/system_prompt.dart';
import '../settings/models/settings.dart';
import '../tasks/task_controller.dart';
import '../tasks/task_extraction_engine.dart';
import 'chat_repository.dart';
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
    required TaskController taskController,
    required TaskExtractionEngine extractionEngine,
    required ChatRepository repository,
    AiTone tone = AiTone.warm,
  })  : _ai = aiService,
        _taskCtrl = taskController,
        _extractor = extractionEngine,
        _repo = repository,
        _tone = tone;

  final AiService _ai;
  final TaskController _taskCtrl;
  final TaskExtractionEngine _extractor;
  final ChatRepository _repo;

  AiTone _tone;

  final List<ChatMessage> _messages = <ChatMessage>[];
  bool _isLoading = false;
  bool _isInitialized = false;
  String _errorMessage = '';

  List<ChatMessage> get messages => List.unmodifiable(_messages);
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  String get errorMessage => _errorMessage;

  /// 外部更新语气（由 SettingsController 变化时触发）
  void updateTone(AiTone tone) {
    if (_tone == tone) return;
    _tone = tone;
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
      final systemPrompt = buildSystemPrompt(_tone);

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
        _extractAndSuggestTasks();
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
    await _repo.clearMessages();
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

  void _extractAndSuggestTasks() {
    final suggestions = _extractor.extractFromLatestAiReply(_messages);
    if (suggestions.isEmpty) return;

    final existingTitles =
        _taskCtrl.tasks.map((t) => t.title.trim()).toSet();

    for (final title in suggestions) {
      if (!existingTitles.contains(title)) {
        _taskCtrl.addTask(title);
      }
    }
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
