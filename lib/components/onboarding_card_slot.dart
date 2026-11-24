import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../navigation/routes.dart';
import '../services/first_run_cards.dart';
import '../services/starter_path.dart';
import 'starter_path_card.dart';
import 'thread/thread.dart';

/// Copy for each setup card, taken from the page it opens.
typedef _CardCopy = ({String title, String hint, String action});

_CardCopy _copy(OnboardingCard card) => switch (card) {
  OnboardingCard.notifications => (
    title: 'A line a day, right on time.',
    hint:
        'Quote of the day, Friday night lines and a weird fact on '
        'Wednesdays. You choose.',
    action: 'Choose notifications',
  ),
  OnboardingCard.interests => (
    title: 'What should we talk about?',
    hint: 'Pick a few topics and Today and For you follow them.',
    action: 'Pick topics',
  ),
  OnboardingCard.widget => (
    title: 'Put Quotely on your home screen',
    hint: 'A new line every day, without opening the app.',
    action: 'Add widget',
  ),
  // Drawn by StarterPathCard.
  OnboardingCard.starter => (title: '', hint: '', action: ''),
};

/// The one card slot at the top of Today: a content-first setup card when
/// one is due (see [FirstRunCards]), else the starter path card. Legacy
/// installs never get a setup card, so for them this is the starter path
/// card exactly as before.
class OnboardingCardSlot extends StatelessWidget {
  /// Replace the singletons (tests).
  final FirstRunCards? cards;
  final StarterPath? starter;

  /// Replaces opening the card's page (tests).
  final Future<void> Function(OnboardingCard card)? onOpen;

  const OnboardingCardSlot({super.key, this.cards, this.starter, this.onOpen});

  @override
  Widget build(BuildContext context) {
    final setup = cards ?? FirstRunCards.instance;
    return ListenableBuilder(
      listenable: setup,
      builder: (context, _) {
        final card = setup.visibleCard;
        if (card == null) return StarterPathCard(path: starter);
        setup.markShown(card);
        return AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: _SetupCard(
            key: ValueKey(card),
            card: card,
            cards: setup,
            onOpen: onOpen ?? (c) => _open(context, c),
          ),
        );
      },
    );
  }

  /// The existing page for [card], over Today; it pops back when done.
  static Future<void> _open(BuildContext context, OnboardingCard card) async {
    final route = switch (card) {
      OnboardingCard.notifications => Routes.notificationsOnboarding,
      OnboardingCard.interests => Routes.interests,
      OnboardingCard.widget => Routes.widgetOnboarding,
      OnboardingCard.starter => null,
    };
    if (route == null) return;
    // extra: true opens the page on its own rather than as an onboarding
    // step (interests: its "edit" mode, which saves and pops back).
    await context.push(route, extra: true);
  }
}

class _SetupCard extends StatelessWidget {
  final OnboardingCard card;
  final FirstRunCards cards;
  final Future<void> Function(OnboardingCard card) onOpen;

  const _SetupCard({
    super.key,
    required this.card,
    required this.cards,
    required this.onOpen,
  });

  Future<void> _accept() async {
    cards.accept(card);
    await onOpen(card);
    cards.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    final qt = context.qt;
    final copy = _copy(card);
    // The starter path card's frame, so the two read as one family.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 6, 10),
        decoration: BoxDecoration(
          color: t.surf.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: t.line),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'GETTING STARTED',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: qt.overline.copyWith(color: t.accInk),
                  ),
                  const SizedBox(height: 6),
                  Text(copy.title, style: qt.rowTitle.copyWith(color: t.ink)),
                  const SizedBox(height: 2),
                  Text(copy.hint, style: qt.meta),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SecondaryButton(
                        label: copy.action,
                        expand: false,
                        height: 36,
                        icon: Icons.arrow_forward_rounded,
                        onPressed: _accept,
                      ),
                      QTextButton(
                        label: 'Not now',
                        onPressed: () => cards.later(card),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            CircleIconButton(
              icon: Icons.close_rounded,
              semanticLabel: 'Dismiss',
              size: 30,
              background: Colors.transparent,
              foreground: t.mute,
              onTap: () => cards.dismiss(card),
            ),
          ],
        ),
      ),
    );
  }
}
