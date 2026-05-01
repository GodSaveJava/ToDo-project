import 'dart:math';

import 'package:flutter/foundation.dart';

import '../rewards/reward_notifier.dart';
import 'models/task.dart';
import 'task_repository.dart';

/// 任务控制器
/// - 启动时从持久化加载任务列表
/// - 每次变更后自动保存
/// - markDone 后触发奖励反馈
class TaskController extends ChangeNotifier {
  TaskController({
    required TaskRepository repository,
    required RewardNotifier rewardNotifier,
  })  : _repo = repository,
        _rewardNotifier = rewardNotifier;

  final TaskRepository _repo;
  final RewardNotifier _rewardNotifier;

  final List<TaskItem> _tasks = <TaskItem>[];
  bool _isInitialized = false;

  List<TaskItem> get tasks => List.unmodifiable(_tasks);
  bool get isInitialized => _isInitialized;

  /// 今日已完成数量（用于奖励强度升级）
  int get doneCount => _tasks.where((t) => t.isDone).length;

  /// 启动时调用：从本地加载任务
  Future<void> init() async {
    if (_isInitialized) return;
    final saved = _repo.loadTasks();
    _tasks.addAll(saved);
    _isInitialized = true;
    notifyListeners();
  }

  String addTask(String title) {
    final t = title.trim();
    if (t.isEmpty) return '';
    final TaskItem item = TaskItem(
      id: _id(),
      title: t,
      createdAt: DateTime.now(),
    );
    _tasks.add(item);
    notifyListeners();
    _persist();
    return item.id;
  }

  /// 标记完成，同时触发奖励反馈
  void markDone(String id) {
    final idx = _tasks.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    final current = _tasks[idx];
    if (current.isDone) return;

    _tasks[idx] = current.copyWith(isDone: true, doneAt: DateTime.now());
    notifyListeners();
    _persist();

    // 触发奖励（完成后 doneCount 已 +1）
    _rewardNotifier.trigger(
      title: current.title,
      doneCount: doneCount,
    );
  }

  /// 删除单条任务
  void removeTask(String id) {
    _tasks.removeWhere((t) => t.id == id);
    notifyListeners();
    _persist();
  }

  /// 清空所有已完成任务
  Future<void> clearDone() async {
    _tasks.removeWhere((t) => t.isDone);
    notifyListeners();
    await _repo.saveTasks(_tasks);
  }

  // ─── 私有 ────────────────────────────────────────────────

  void _persist() {
    _repo.saveTasks(_tasks);
  }

  String _id() {
    final ms = DateTime.now().millisecondsSinceEpoch;
    final r = Random().nextInt(9999).toString().padLeft(4, '0');
    return '$ms$r';
  }
}
