import 'package:flutter_test/flutter_test.dart';
import 'package:quotely_flutter_app/services/review_prompt_policy.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late DateTime now;
  late ReviewPromptPolicy policy;

  Future<void> make() async {
    policy = ReviewPromptPolicy(
      await SharedPreferences.getInstance(),
      clock: () => now,
    );
  }

  /// Opens the app once a day for [days] days, starting today.
  Future<void> useDaily(int days) async {
    for (var i = 0; i < days; i++) {
      await policy.recordAppOpen();
      now = now.add(const Duration(days: 1));
    }
    now = now.subtract(const Duration(days: 1));
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 1, 1, 10);
    await make();
  });

  test('opens on the same day count once; first open is kept', () async {
    expect(await policy.recordAppOpen(), isTrue, reason: 'first open');
    now = now.add(const Duration(hours: 5));
    expect(await policy.recordAppOpen(), isFalse);
    expect(policy.activeDays, 1);
    now = now.add(const Duration(days: 1));
    await policy.recordAppOpen();
    expect(policy.activeDays, 2);
    expect(policy.firstOpen, DateTime(2026, 1, 1, 10));
    expect(policy.daysSinceInstall, 1);
  });

  test('not due before any use', () {
    expect(policy.isDue, isFalse);
  });

  test('not due on the 2nd active day, due on the 3rd', () async {
    await useDaily(2);
    expect(policy.isDue, isFalse);
    now = now.add(const Duration(days: 1));
    await policy.recordAppOpen();
    expect(policy.activeDays, 3);
    expect(policy.isDue, isTrue);
  });

  test('calendar time alone does not make it due', () async {
    await policy.recordAppOpen();
    now = now.add(const Duration(days: 90));
    await policy.recordAppOpen();
    expect(policy.activeDays, 2);
    expect(policy.isDue, isFalse);
  });

  test('asked again only after 60 days', () async {
    await useDaily(3);
    await policy.recordAsked();
    expect(policy.isDue, isFalse);

    now = now.add(const Duration(days: 59));
    expect(policy.isDue, isFalse);
    now = now.add(const Duration(days: 1));
    expect(policy.isDue, isTrue);
  });

  test('asked at most 3 times ever', () async {
    await useDaily(3);
    for (var i = 0; i < ReviewPromptPolicy.maxAsks; i++) {
      expect(policy.isDue, isTrue, reason: 'ask ${i + 1}');
      await policy.recordAsked();
      now = now.add(const Duration(days: 61));
    }
    expect(policy.timesAsked, 3);
    now = now.add(const Duration(days: 365));
    expect(policy.isDue, isFalse);
  });

  test('asks of the old sheet count toward the limits', () async {
    SharedPreferences.setMockInitialValues({
      ReviewPromptPolicy.kFirstOpen: DateTime(2025, 6, 1).toIso8601String(),
      ReviewPromptPolicy.kActiveDays: 20,
      ReviewPromptPolicy.kTimesAsked: 1,
      ReviewPromptPolicy.kLastAsked: now
          .subtract(const Duration(days: 30))
          .toIso8601String(),
      'review-prompt-last-yes': now.toIso8601String(),
      'review-prompt-last-answer': 'yes',
    });
    await make();
    expect(policy.isDue, isFalse, reason: 'asked 30 days ago');
    now = now.add(const Duration(days: 30));
    expect(policy.isDue, isTrue);

    await policy.recordAppOpen();
    final prefs = await SharedPreferences.getInstance();
    for (final key in ReviewPromptPolicy.obsoleteKeys) {
      expect(prefs.containsKey(key), isFalse, reason: key);
    }
  });

  test('first eligibility is claimed once', () async {
    await useDaily(2);
    expect(await policy.claimFirstEligible(), isFalse);
    now = now.add(const Duration(days: 1));
    await policy.recordAppOpen();
    expect(await policy.claimFirstEligible(), isTrue);
    expect(await policy.claimFirstEligible(), isFalse);
    await make();
    expect(await policy.claimFirstEligible(), isFalse);
  });

  test('state survives a restart', () async {
    await useDaily(3);
    await policy.recordAsked();
    await make(); // a new instance over the same SharedPreferences
    expect(policy.activeDays, 3);
    expect(policy.timesAsked, 1);
    expect(policy.isDue, isFalse);
  });
}
