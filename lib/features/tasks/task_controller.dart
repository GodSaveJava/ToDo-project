import 'dart:math';

import 'package:flutter/foundation.dart';

import '../rewards/reward_notifier.dart';
import 'done_summary_api.dart';
import 'models/task.dart';
import 'task_repository.dart';

class TaskController extends ChangeNotifier {
  TaskController({
    required TaskRepository repository,
    required RewardNotifier rewardNotifier,
    DoneSummaryApi? doneSummaryApi,
  })  : _repo = repository,
        _rewardNotifier = rewardNotifier,
        _doneSummaryApi = doneSummaryApi;

  final TaskRepository _repo;
  final RewardNotifier _rewardNotifier;
  final DoneSummaryApi? _doneSummaryApi;

  final List<TaskItem> _tasks = <TaskItem>[];
  bool _isInitialized = false;
  String _todayDoneSummary = '';

  List<TaskItem> get tasks => List.unmodifiable(_tasks);
  bool get isInitialized => _isInitialized;
  int get doneCount => _tasks.where((task) => task.isDone).length;
  List<TaskItem> get todayDoneTasks =>
      _tasks.where((task) => task.isDone && _isToday(task.doneAt)).toList();
  int get todayDoneCount => todayDoneTasks.length;
  String get todayDoneSummary => _todayDoneSummary.isEmpty
      ? _buildLocalTodayDoneSummary()
      : _todayDoneSummary;

  Future<void> init() async {
    if (_isInitialized) return;
    final saved = _repo.loadTasks();
    _tasks.addAll(saved);
    await refreshTodayDoneSummary();
    _isInitialized = true;
    notifyListeners();
  }

  String addTask(String title, {TaskKind kind = TaskKind.mainline}) {
    final t = title.trim();
    if (t.isEmpty) return '';
    final item = TaskItem(
      id: _id(),
      title: t,
      createdAt: DateTime.now(),
      kind: kind,
    );
    _tasks.add(item);
    notifyListeners();
    _persist();
    return item.id;
  }

  void markDone(String id) {
    final idx = _tasks.indexWhere((task) => task.id == id);
    if (idx == -1) return;
    final current = _tasks[idx];
    if (current.isDone) return;

    _tasks[idx] = current.copyWith(isDone: true, doneAt: DateTime.now());
    notifyListeners();
    _persist();
    _rewardNotifier.trigger(title: current.title, doneCount: todayDoneCount);
    Future.microtask(() async {
      await refreshTodayDoneSummary();
      notifyListeners();
    });
  }

  void undoDone(String id) {
    final idx = _tasks.indexWhere((task) => task.id == id);
    if (idx == -1) return;
    final current = _tasks[idx];
    if (!current.isDone) return;

    _tasks[idx] = current.copyWith(isDone: false, clearDoneAt: true);
    _todayDoneSummary = _buildLocalTodayDoneSummary();
    notifyListeners();
    _persist();
  }

  void removeTask(String id) {
    _tasks.removeWhere((task) => task.id == id);
    notifyListeners();
    _persist();
  }

  Future<void> clearDone() async {
    _tasks.removeWhere((task) => task.isDone);
    await refreshTodayDoneSummary();
    notifyListeners();
    await _repo.saveTasks(_tasks);
  }

  int get streakMilestone {
    if (doneCount >= 14) return 14;
    if (doneCount >= 7) return 7;
    if (doneCount >= 3) return 3;
    return 0;
  }

  Future<void> refreshTodayDoneSummary() async {
    final cloud = await _doneSummaryApi?.fetchTodaySummary();
    _todayDoneSummary = cloud ?? _buildLocalTodayDoneSummary();
  }

  String _buildLocalTodayDoneSummary() {
    final doneToday = todayDoneTasks;
    if (doneToday.isEmpty) {
      return '今天先从一件最小的事开始，我们随时可以再回来推进。';
    }
    final preview =
        doneToday.take(5).map((task) => '• ${task.title}').join('\n');
    return '今天你完成了 ${doneToday.length} 件事：\n$preview\n继续保持这个节奏就很好。';
  }

  void _persist() {
    _repo.saveTasks(_tasks);
  }

  String _id() {
    final ms = DateTime.now().millisecondsSinceEpoch;
    final rand = Random().nextInt(9999).toString().padLeft(4, '0');
    return '$ms$rand';
  }

  bool _isToday(DateTime? date) {
    if (date == null) return false;
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }
}
