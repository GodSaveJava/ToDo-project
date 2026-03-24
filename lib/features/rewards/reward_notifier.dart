import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'reward_engine.dart';

/// 当前激活的奖励状态
/// null 表示没有正在展示的奖励
class RewardState {
  const RewardState({
    required this.result,
    required this.nonce,
  });

  final RewardResult result;

  /// 每次触发自增，让 UI 感知到「同一标题连续完成」也要重新播放
  final int nonce;
}

/// 全局奖励状态管理
/// - TaskController 调用 [trigger] 推入新奖励
/// - UI 监听 state 变化，驱动动画 + 文案展示
class RewardNotifier extends StateNotifier<RewardState?> {
  RewardNotifier(this._engine) : super(null);

  final RewardEngine _engine;
  int _nonce = 0;

  /// 触发一次完成奖励
  void trigger({required String title, int doneCount = 1}) {
    final result = _engine.onTaskCompleted(
      title: title,
      doneCount: doneCount,
    );
    _nonce++;
    state = RewardState(result: result, nonce: _nonce);
  }

  /// 手动清除（动画结束后可调用，可选）
  void dismiss() => state = null;
}
