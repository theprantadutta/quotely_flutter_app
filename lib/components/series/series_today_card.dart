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
    // One gesture owner: the vertical PageView. The story route carries
    // the full article. Prioritize the two milestones over the teaser.
    return Semantics(
      container: true,
      button: true,
      onTap: onOpen,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpen,
        excludeFromSemantics: true,
        child: LayoutBuilder(
          builder: (context, box) {
            final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
            final compact = box.maxHeight / scale < 490;
            final tiny = box.maxHeight < 290;
            final milestones = [
              if (entry.thenLine.isNotEmpty) ('Then', entry.thenLine),
              if (entry.nowLine.isNotEmpty) ('Now', entry.nowLine),
            ];
            return Center(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: tiny ? 0 : 8,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 530),
                  child: Container(
                    decoration: BoxDecoration(
                      color: t.surf,
                      border: Border.all(color: t.line),
                      borderRadius: BorderRadius.circular(26),
                    ),
                    padding: EdgeInsets.all(
                      tiny
                          ? 10
                          : compact
                          ? 16
                          : 22,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!tiny) ...[
                          Row(
                            children: [
                              Icon(
                                Icons.auto_stories_outlined,
                                size: 18,
                                color: t.acc,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  series.storyEyebrow.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: qt.overline.copyWith(color: t.acc),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: compact ? 10 : 18),
                        ],
                        Flexible(
                          flex: 3,
                          child: Row(
                            children: [
                              if (!tiny) ...[
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: QNetworkImage(
                                    url: subject.imageUrl,
                                    width: compact ? 48 : 66,
                                    height: compact ? 58 : 76,
                                    initials: initialsOf(subject.name),
                                    initialsSize: 20,
                                  ),
                                ),
                                const SizedBox(width: 14),
                              ],
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Flexible(
                                      flex: 3,
                                      child: Text(
                                        subject.name,
                                        style: qt.quoteHero.copyWith(
                                          fontSize: compact ? 20 : 22,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (!tiny &&
                                        scale <= 1.35 &&
                                        subject.caption.isNotEmpty)
                                      Flexible(
                                        child: Text(
                                          subject.caption.toUpperCase(),
                                          style: qt.overline,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!compact && entry.headline.isNotEmpty)
                          Flexible(
                            flex: 4,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: _WholeLines(
                                entry.headline,
                                style: qt.quoteBody,
                              ),
                            ),
                          ),
                        if (!tiny)
                          Divider(height: compact ? 18 : 30, color: t.line),
                        for (final milestone in milestones)
                          Flexible(
                            flex: 3,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: scale > 1.25 ? 68 : 52,
                                    child: Text(
                                      milestone.$1.toUpperCase(),
                                      style: qt.overline.copyWith(
                                        color: t.acc,
                                        height: 1.8,
                                      ),
                                      maxLines: 1,
                                    ),
                                  ),
                                  Expanded(
                                    child: _WholeLines(
                                      milestone.$2,
                                      style: qt.body.copyWith(
                                        color: t.ink,
                                        height: 1.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        SizedBox(height: tiny ? 2 : 12),
                        PrimaryButton(
                          label: series.readStoryLabel,
                          onPressed: onOpen,
                          icon: Icons.arrow_forward_rounded,
                          height: 48,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Up to four lines, and never part of one: when the space is short the text
/// ends with an ellipsis on the last line that fits.
class _WholeLines extends StatelessWidget {
  final String text;
  final TextStyle style;
  const _WholeLines(this.text, {required this.style});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final line =
          MediaQuery.textScalerOf(context).scale(style.fontSize ?? 15) *
          (style.height ?? 1.3);
      final fits = box.maxHeight.isFinite
          ? ((box.maxHeight + .5) / line).floor()
          : 4;
      return Text(
        text,
        style: style,
        maxLines: fits.clamp(1, 4),
        overflow: TextOverflow.ellipsis,
      );
    },
  );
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
                  Text(
                    rows[i].$1.toUpperCase(),
                    style: qt.overline.copyWith(color: t.acc),
                  ),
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
