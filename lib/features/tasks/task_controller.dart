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
  Future<void> _saveQueue = Future<void>.value();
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

  Future<String> addTask(
    String title, {
    TaskKind kind = TaskKind.mainline,
  }) async {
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
    await _persist();
    return item.id;
  }

  Future<void> markDone(String id) async {
    final idx = _tasks.indexWhere((task) => task.id == id);
    if (idx == -1) return;
    final current = _tasks[idx];
    if (current.isDone) return;

    _tasks[idx] = current.copyWith(isDone: true, doneAt: DateTime.now());
    notifyListeners();
    await _persist();
    _rewardNotifier.trigger(title: current.title, doneCount: todayDoneCount);
    await refreshTodayDoneSummary();
    notifyListeners();
  }

  Future<void> undoDone(String id) async {
    final idx = _tasks.indexWhere((task) => task.id == id);
    if (idx == -1) return;
    final current = _tasks[idx];
    if (!current.isDone) return;

    _tasks[idx] = current.copyWith(isDone: false, clearDoneAt: true);
    _todayDoneSummary = _buildLocalTodayDoneSummary();
    notifyListeners();
    await _persist();
  }

  Future<void> removeTask(String id) async {
    _tasks.removeWhere((task) => task.id == id);
    notifyListeners();
    await _persist();
  }

  Future<void> clearDone() async {
    _tasks.removeWhere((task) => task.isDone);
    await refreshTodayDoneSummary();
    notifyListeners();
    await _persist();
  }

  Future<void> flushPersistence() => _saveQueue;

  int get streakMilestone {
    if (doneCount >= 14) return 14;
    if (doneCount >= 7) return 7;
    if (doneCount >= 3) return 3;
    return 0;
  }

  Future<void> refreshTodayDoneSummary() async {
    final local = _buildLocalTodayDoneSummary();
    if (todayDoneTasks.isNotEmpty) {
      _todayDoneSummary = local;
      return;
    }
    final cloud = await _doneSummaryApi?.fetchTodaySummary();
    _todayDoneSummary = cloud ?? local;
  }

  String _buildLocalTodayDoneSummary() {
    final doneToday = todayDoneTasks;
    if (doneToday.isEmpty) {
      return 'Start with one small thing today. We can come back and adjust anytime.';
    }
    final preview =
        doneToday.take(5).map((task) => '- ${task.title}').join('\n');
    return 'Today you completed ${doneToday.length} task(s):\n$preview\nKeep this steady pace.';
  }

  Future<void> _persist() {
    final snapshot = List<TaskItem>.of(_tasks);
    _saveQueue =
        _saveQueue.catchError((_) {}).then((_) => _repo.saveTasks(snapshot));
    return _saveQueue;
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
