import 'package:adhd_friendly_chat/core/storage/local_storage.dart';
import 'package:adhd_friendly_chat/core/network/http_client.dart';
import 'package:adhd_friendly_chat/features/tasks/done_summary_api.dart';
import 'package:adhd_friendly_chat/features/rewards/reward_engine.dart';
import 'package:adhd_friendly_chat/features/rewards/reward_notifier.dart';
import 'package:adhd_friendly_chat/features/tasks/models/task.dart';
import 'package:adhd_friendly_chat/features/tasks/task_controller.dart';
import 'package:adhd_friendly_chat/features/tasks/task_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeDoneSummaryApi extends DoneSummaryApi {
  _FakeDoneSummaryApi(this.summary)
      : super(http: HttpClient.create(), getAccessToken: () async => 'token');

  final String? summary;

  @override
  Future<String?> fetchTodaySummary() async => summary;
}

void main() {
  test('todayDoneCount only counts tasks completed today', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final storage = await LocalStorage.init();
    final repo = TaskRepository(storage, userId: 'u1');
    final now = DateTime.now();

    await repo.saveTasks([
      TaskItem(
        id: 'old',
        title: 'old done',
        createdAt: now.subtract(const Duration(days: 2)),
        isDone: true,
        doneAt: now.subtract(const Duration(days: 1)),
      ),
      TaskItem(
        id: 'today',
        title: 'today done',
        createdAt: now,
        isDone: true,
        doneAt: now,
      ),
    ]);

    final controller = TaskController(
      repository: repo,
      rewardNotifier: RewardNotifier(const RewardEngine()),
    );
    await controller.init();

    expect(controller.doneCount, 2);
    expect(controller.todayDoneCount, 1);
    expect(controller.todayDoneTasks.map((task) => task.id), ['today']);
  });

  test('undoDone restores a completed task and updates today count', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final storage = await LocalStorage.init();
    final controller = TaskController(
      repository: TaskRepository(storage, userId: 'u1'),
      rewardNotifier: RewardNotifier(const RewardEngine()),
    );
    await controller.init();

    final id = await controller.addTask('make tea');
    await controller.markDone(id);
    expect(controller.todayDoneCount, 1);

    await controller.undoDone(id);

    expect(controller.todayDoneCount, 0);
    expect(controller.tasks.single.isDone, isFalse);
    expect(controller.tasks.single.doneAt, isNull);
  });

  test('local completed tasks win over backend done summary', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final storage = await LocalStorage.init();
    final now = DateTime.now();
    final repo = TaskRepository(storage, userId: 'u1');
    await repo.saveTasks([
      TaskItem(
        id: 'today',
        title: 'brew tea',
        createdAt: now,
        isDone: true,
        doneAt: now,
      ),
    ]);

    final controller = TaskController(
      repository: repo,
      rewardNotifier: RewardNotifier(const RewardEngine()),
      doneSummaryApi: _FakeDoneSummaryApi('backend empty day placeholder'),
    );
    await controller.init();

    expect(controller.todayDoneSummary, contains('brew tea'));
    expect(controller.todayDoneSummary, isNot(contains('backend empty')));
  });
}
