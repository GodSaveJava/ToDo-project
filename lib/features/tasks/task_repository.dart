import '../../core/storage/local_storage.dart';
import '../../core/storage/scoped_keys.dart';
import 'models/task.dart';

/// 任务持久化仓库
///
/// - 存储 key：`task_items`
/// - 同时保存 pending 和 done 任务（done list 是产品核心价值之一）
/// - 自动清理超过 [_maxDoneDays] 天的已完成任务，防止无限增长
class TaskRepository {
  TaskRepository(this._storage, {required this.userId});

  final LocalStorage _storage;
  final String? userId;
  Future<void> _saveChain = Future<void>.value();
  int _saveGeneration = 0;

  static const _kKey = 'task_items';

  /// 已完成任务保留天数（30 天内的 done list 可供回顾）
  static const _maxDoneDays = 30;

  /// 从本地读取任务列表
  List<TaskItem> loadTasks() {
    final scopedKey = _key(_kKey);
    var list = _storage.readList(scopedKey);

    // 兼容：旧版本未做 userId 隔离时，数据存储在未加前缀的 key 上。
    // 只在“已登录 + 当前用户 scopedKey 为空”时做一次迁移，避免串号。
    final uid = (userId ?? '').trim();
    if (uid.isNotEmpty && list.isEmpty) {
      final legacy = _storage.readList(_kKey);
      if (legacy.isNotEmpty) {
        list = legacy;
        Future.microtask(() async {
          try {
            await _storage.writeList(scopedKey, legacy);
            await _storage.remove(_kKey);
          } catch (_) {}
        });
      }
    }
    final tasks = <TaskItem>[];
    for (final json in list) {
      try {
        tasks.add(TaskItem.fromJson(json));
      } catch (_) {
        // 跳过损坏的数据，不崩溃
      }
    }
    return _pruneOldDone(tasks);
  }

  /// 保存任务列表
  Future<void> saveTasks(List<TaskItem> tasks) async {
    final generation = ++_saveGeneration;
    final pruned = _pruneOldDone(tasks);
    final snapshot = pruned.map((t) => t.toJson()).toList();
    final key = _key(_kKey);

    _saveChain = _saveChain.catchError((_) {}).then((_) async {
      if (generation != _saveGeneration) return;
      await _storage.writeList(key, snapshot);
    });
    await _saveChain;
  }

  /// 清空所有任务
  Future<void> clearTasks() async {
    final generation = ++_saveGeneration;
    final key = _key(_kKey);
    _saveChain = _saveChain.catchError((_) {}).then((_) async {
      if (generation != _saveGeneration) return;
      await _storage.remove(key);
    });
    await _saveChain;
  }

  String _key(String baseKey) =>
      scopedStorageKey(baseKey: baseKey, userId: userId);

  /// 移除超过保留期的已完成任务
  List<TaskItem> _pruneOldDone(List<TaskItem> tasks) {
    final cutoff = DateTime.now().subtract(const Duration(days: _maxDoneDays));
    return tasks.where((t) {
      if (!t.isDone) return true;
      final doneAt = t.doneAt;
      if (doneAt == null) return false;
      return doneAt.isAfter(cutoff);
    }).toList();
  }
}
