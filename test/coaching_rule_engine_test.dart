import 'package:flutter_test/flutter_test.dart';

import 'package:adhd_friendly_chat/features/chat/coaching_rule_engine.dart';
import 'package:adhd_friendly_chat/features/settings/models/settings.dart';

void main() {
  const engine = CoachingRuleEngine();

  test('returns soft nudge for avoidant input', () {
    final decision = engine.evaluate(
      '我现在只想刷手机，先不做了',
      intensity: CoachingIntensity.balanced,
    );
    expect(decision, isNotNull);
    expect(decision!.type, RuleDecisionType.softNudge);
  });

  test('returns recovery suggestion for overload input', () {
    final decision = engine.evaluate(
      '我有点崩溃，做不动',
      intensity: CoachingIntensity.gentle,
    );
    expect(decision, isNotNull);
    expect(decision!.type, RuleDecisionType.recoverySuggestion);
  });
}
