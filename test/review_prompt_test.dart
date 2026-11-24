import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quotely_flutter_app/components/review_prompt.dart';
import 'package:quotely_flutter_app/services/app_analytics.dart';
import 'package:quotely_flutter_app/services/review_prompt_policy.dart';
import 'package:quotely_flutter_app/services/store_review.dart' as store;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 11, 2, 10);
  late int reviewRequests;
  late List<AppEvent> events;
  late StreamSubscription<AppEvent> sub;

  /// Third distinct day of use, never asked: due.
  Map<String, Object> dueState() => {
    ReviewPromptPolicy.kFirstOpen: now
        .subtract(const Duration(days: 5))
        .toIso8601String(),
    ReviewPromptPolicy.kActiveDays: 3,
    ReviewPromptPolicy.kLastActiveDay: '2026-11-02',
  };

  Future<void> moment(ReviewTrigger trigger, {bool Function()? isCalm}) =>
      ReviewPrompt.onPositiveMoment(
        trigger,
        settle: Duration.zero,
        retryEvery: Duration.zero,
        attempts: 1,
        isCalm: isCalm ?? () => true,
      );

  List<AppEvent> named(String name) =>
      events.where((e) => e.name == name).toList();

  setUp(() {
    SharedPreferences.setMockInitialValues(dueState());
    ReviewPrompt.clock = () => now;
    ReviewPrompt.resetSession();
    reviewRequests = 0;
    store.requestInAppReview = () async => reviewRequests++;
    events = [];
    sub = AppEvents.stream.listen(events.add);
  });

  tearDown(() => sub.cancel());

  test('asks the OS right after a positive moment and logs it', () async {
    await moment(ReviewTrigger.save);
    await pumpEventQueue();

    expect(reviewRequests, 1);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(ReviewPromptPolicy.kTimesAsked), 1);
    expect(prefs.getString(ReviewPromptPolicy.kLastAsked), isNotNull);
    expect(named('review_requested').single.params, {
      'trigger': 'save',
      'active_days': 3,
      'times_asked': 1,
    });
  });

  test('trigger names', () async {
    await moment(ReviewTrigger.factCorrect);
    await pumpEventQueue();
    expect(named('review_requested').single.params['trigger'], 'fact_correct');
  });

  test('never in the first session', () async {
    ReviewPrompt.resetSession(firstSession: true);
    await moment(ReviewTrigger.share);
    expect(reviewRequests, 0);
  });

  test('at most once per session', () async {
    await moment(ReviewTrigger.save);
    // Even with the policy's own limits cleared, the session one holds.
    SharedPreferences.setMockInitialValues(dueState());
    await moment(ReviewTrigger.share);
    expect(reviewRequests, 1);
  });

  test('not before the 3rd day of use', () async {
    SharedPreferences.setMockInitialValues({
      ...dueState(),
      ReviewPromptPolicy.kActiveDays: 2,
    });
    await moment(ReviewTrigger.save);
    expect(reviewRequests, 0);
    expect(named('review_requested'), isEmpty);
  });

  test('not within 60 days of the last request', () async {
    SharedPreferences.setMockInitialValues({
      ...dueState(),
      ReviewPromptPolicy.kTimesAsked: 1,
      ReviewPromptPolicy.kLastAsked: now
          .subtract(const Duration(days: 59))
          .toIso8601String(),
    });
    await moment(ReviewTrigger.save);
    expect(reviewRequests, 0);
  });

  test('a busy moment does not use up the session', () async {
    await moment(ReviewTrigger.save, isCalm: () => false);
    expect(reviewRequests, 0);
    await moment(ReviewTrigger.save);
    expect(reviewRequests, 1);
  });

  test('start logs review_prompt_eligible once, on the 3rd day', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({
      ReviewPromptPolicy.kFirstOpen: now
          .subtract(const Duration(days: 4))
          .toIso8601String(),
      ReviewPromptPolicy.kActiveDays: 2,
      ReviewPromptPolicy.kLastActiveDay: '2026-11-01',
    });
    await ReviewPrompt.start();
    await pumpEventQueue();
    expect(named('review_prompt_eligible').single.params, {
      'active_days': 3,
      'days_since_install': 4,
    });

    await ReviewPrompt.start();
    await pumpEventQueue();
    expect(named('review_prompt_eligible'), hasLength(1));

    // Not the first session: a request may follow.
    await moment(ReviewTrigger.save);
    expect(reviewRequests, 1);
  });

  testWidgets('waits for an open sheet to close, then asks', (tester) async {
    final key = GlobalKey<NavigatorState>();
    ReviewPrompt.navigatorKey = key;
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              builder: (_) => const Text('a sheet'),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(ReviewPrompt.appIsCalm(), isFalse);

    var done = false;
    // Not awaited: its delays only advance while the tester pumps.
    unawaited(
      ReviewPrompt.onPositiveMoment(
        ReviewTrigger.save,
        settle: const Duration(seconds: 1),
        retryEvery: const Duration(seconds: 1),
        attempts: 10,
      ).whenComplete(() => done = true),
    );
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(reviewRequests, 0, reason: 'sheet still open');

    key.currentState!.pop();
    await tester.pumpAndSettle();
    expect(ReviewPrompt.appIsCalm(), isTrue);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(done, isTrue);
    expect(reviewRequests, 1);
  });
}
