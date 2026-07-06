import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'reward_engine.dart';
import 'reward_notifier.dart';

final rewardEngineProvider = Provider<RewardEngine>((ref) {
  return const RewardEngine();
});

final rewardNotifierProvider =
    StateNotifierProvider<RewardNotifier, RewardState?>((ref) {
  final engine = ref.watch(rewardEngineProvider);
  return RewardNotifier(engine);
});
