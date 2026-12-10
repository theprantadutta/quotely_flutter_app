import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/series.dart';
import '../../dtos/series_entry_dto.dart';
import '../../navigation/routes.dart';
import '../../services/series_events.dart';
import '../thread/thread.dart';

/// Whether Today shows [entry]'s story card rather than the day's quote:
/// on the first day (or a day the server didn't say), after that until the
/// story is opened, and whenever there is no quote to show. Null: nothing
/// to show (nothing live).
bool? seriesTodayShowsStory(SeriesEntry? entry, {required bool storyRead}) {
  if (entry == null || !entry.isLive) return null;
  if (entry.isFirstDay || entry.todayDayIndex == null) return true;
  return !storyRead || entry.todayQuote == null;
}

/// Today's page for a weekly series, in the Spotlight layout.
///
/// - [SeriesTodayCard.story]: the entry's first day (and until the story is
///   opened): photo, name, years, the headline, then and now, and "Read
///   their story".
/// - [SeriesTodayCard.quote]: the other days: that day's quote under "This
///   week's legend"; tapping it opens the entry.
class SeriesTodayCard extends StatefulWidget {
  final SeriesDef series;
  final SeriesEntry entry;

  /// The day's quote; null for the story card.
  final ThreadMessage? message;

  const SeriesTodayCard.story({
    super.key,
    required this.series,
    required this.entry,
  }) : message = null;

  const SeriesTodayCard.quote({
    super.key,
    required this.series,
    required this.entry,
    required ThreadMessage this.message,
  });

  bool get isStory => message == null;

  @override
  State<SeriesTodayCard> createState() => _SeriesTodayCardState();
}

class _SeriesTodayCardState extends State<SeriesTodayCard> {
  String get _card => widget.isStory ? 'story' : 'quote';

  @override
  void initState() {
    super.initState();
    SeriesEvents.cardShown(
      series: widget.series.key,
      entryId: widget.entry.id,
      card: _card,
      day: widget.entry.todayDayIndex,
    );
  }

  void _open() {
    HapticFeedback.selectionClick();
    SeriesEvents.cardOpened(series: widget.series.key, card: _card);
    context.push(Routes.series(widget.series.key, from: 'today_$_card'));
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.message;
    if (m != null) {
      return SpotlightEntry(
        message: m,
        eyebrow: widget.series.quoteEyebrow,
        onTap: _open,
        footer: SeriesLink(
          label: 'Their story: ${widget.entry.subject.name}',
          onTap: _open,
        ),
      );
    }
    return _StoryCard(
      series: widget.series,
      entry: widget.entry,
      onOpen: _open,
    );
  }
}

class _StoryCard extends StatelessWidget {
  final SeriesDef series;
  final SeriesEntry entry;
  final VoidCallback onOpen;

  const _StoryCard({
    required this.series,
    required this.entry,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    final qt = context.qt;
    final subject = entry.subject;
    // Big type scales a little with the system setting, like the Spotlight
    // line; the rest scales fully and scrolls if it must.
    final clamp = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final headline = entry.headline;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SeriesSubjectRow(subject: subject, nameScaler: clamp),
        if (headline.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text(
            headline,
            style: qt.quoteSpotlight.copyWith(
              fontSize: qt.quoteSpotlight.fontSize! * 0.66,
              height: 1.12,
            ),
            textScaler: clamp,
          ),
        ],
        const SizedBox(height: 20),
        SeriesThenNow(entry: entry),
      ],
    );

    return Semantics(
      container: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 24, 76, 36),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                series.storyEyebrow.toUpperCase(),
                style: qt.overline.copyWith(color: t.ink),
              ),
              const SizedBox(height: 22),
              Flexible(child: SingleChildScrollView(child: content)),
              const SizedBox(height: 24),
              SeriesLink(label: series.readStoryLabel, onTap: onOpen),
            ],
          ),
        ),
      ),
    );
  }
}

/// Photo (initials when there is none), name, and "FIELD · YEARS".
class SeriesSubjectRow extends StatelessWidget {
  final SeriesSubject subject;
  final TextScaler? nameScaler;

  const SeriesSubjectRow({super.key, required this.subject, this.nameScaler});

  @override
  Widget build(BuildContext context) {
    final qt = context.qt;
    final caption = subject.caption;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: QNetworkImage(
              url: subject.imageUrl,
              width: 64,
              height: 80,
              initials: initialsOf(subject.name),
              initialsSize: 20,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                subject.name,
                style: qt.titlePush.copyWith(fontSize: 28, height: 1.05),
                textScaler: nameScaler,
              ),
              if (caption.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(caption.toUpperCase(), style: qt.overline),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// "THEN  Sold one painting in his lifetime" / "NOW  Among the most valued
/// artists in history". Either line may be missing.
class SeriesThenNow extends StatelessWidget {
  final SeriesEntry entry;

  const SeriesThenNow({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    final rows = [
      if (entry.thenLine.isNotEmpty) ('Then', entry.thenLine),
      if (entry.nowLine.isNotEmpty) ('Now', entry.nowLine),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    final t = context.q;
    final qt = context.qt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < rows.length; i++)
          MergeSemantics(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: t.ink.withValues(alpha: 0.14)),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(rows[i].$1.toUpperCase(), style: qt.overline),
                  const SizedBox(height: 4),
                  Text(
                    rows[i].$2,
                    style: qt.chip.copyWith(fontSize: 15, height: 1.4),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// A text link with an arrow, in the accent: the colour that means "tap".
class SeriesLink extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final IconData icon;

  /// The header size (next to Follow) rather than the Today size.
  final bool small;

  const SeriesLink({
    super.key,
    required this.label,
    required this.onTap,
    this.icon = Icons.arrow_forward_rounded,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style:
                      (small
                              ? context.qt.chip.copyWith(
                                  fontWeight: FontWeight.w600,
                                )
                              : context.qt.rowTitle)
                          .copyWith(color: t.accInk),
                ),
              ),
              SizedBox(width: small ? 3 : 6),
              Icon(icon, size: small ? 15 : 18, color: t.accInk),
            ],
          ),
        ),
      ),
    );
  }
}
