import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../components/series/series_today_card.dart';
import '../components/thread/thread.dart';
import '../constants/series.dart';
import '../dtos/series_entry_dto.dart';
import '../navigation/routes.dart';
import '../riverpods/series_providers.dart';
import '../services/app_analytics.dart';
import '../services/series_events.dart';
import '../state_providers/scene_state.dart';

/// One week of a series: who, then and now, the story, the week's quotes,
/// Follow and "More from" (when they have an author page), the source and
/// a Report button. The current entry when [entryId] is null.
class SeriesEntryScreen extends ConsumerStatefulWidget {
  final String seriesKey;
  final String? entryId;

  /// Analytics source: today_story, today_quote, push, past, author, link.
  final String source;

  const SeriesEntryScreen({
    super.key,
    required this.seriesKey,
    this.entryId,
    this.source = 'link',
  });

  @override
  ConsumerState<SeriesEntryScreen> createState() => _SeriesEntryScreenState();
}

class _SeriesEntryScreenState extends ConsumerState<SeriesEntryScreen> {
  final _storyEnd = GlobalKey();
  String? _viewedId;
  bool _storyLogged = false;

  SeriesDef? get _series => seriesByKey(widget.seriesKey);

  AsyncValue<SeriesEntry?> _watch() => widget.entryId == null
      ? ref.watch(currentSeriesEntryProvider(widget.seriesKey))
      : ref.watch(seriesEntryByIdProvider(widget.entryId!));

  void _retry() => widget.entryId == null
      ? ref.invalidate(currentSeriesEntryProvider(widget.seriesKey))
      : ref.invalidate(seriesEntryByIdProvider(widget.entryId!));

  /// Once per entry: the view, the story counted as opened (Today then
  /// shows the day's quote), and the story-end check for short stories.
  void _onShown(SeriesDef series, SeriesEntry entry) {
    if (_viewedId == entry.id) return;
    _viewedId = entry.id;
    _storyLogged = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      SeriesEvents.entryViewed(
        series: series.key,
        source: widget.source,
        live: entry.isLive,
      );
      if (entry.isLive) {
        ref.read(seriesStoriesReadProvider.notifier).markRead(entry.id);
      }
      _checkStoryEnd(series, entry);
    });
  }

  void _checkStoryEnd(SeriesDef series, SeriesEntry entry) {
    if (_storyLogged) return;
    final box = _storyEnd.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final y = box.localToGlobal(Offset.zero).dy;
    if (y <= MediaQuery.sizeOf(context).height) {
      _storyLogged = true;
      SeriesEvents.storyRead(series: series.key, live: entry.isLive);
    }
  }

  Future<void> _share(
    BuildContext from,
    SeriesDef series,
    SeriesEntry e,
  ) async {
    HapticFeedback.selectionClick();
    logAppEvent('content_shared', {'kind': 'series_entry', 'format': 'text'});
    await shareThenMaybeAskForReview(
      ShareParams(
        text: series.shareTextFor(
          name: e.subject.name,
          years: e.subject.years,
          headline: e.headline,
          thenLine: e.thenLine,
          nowLine: e.nowLine,
        ),
        subject: '${series.title}: ${e.subject.name}',
        sharePositionOrigin: shareOriginOf(from),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final series = _series;
    if (series == null) {
      return const ThreadPage(
        body: EmptyState(pill: 'Not found', message: 'This page has moved.'),
      );
    }
    final async = _watch();
    final entry = async.value;
    if (entry != null) _onShown(series, entry);

    return ThreadPage(
      section: JournalSection.saved,
      trailing: entry == null
          ? null
          : Builder(
              builder: (button) => CircleIconButton(
                icon: kShareIcon,
                semanticLabel: 'Share ${entry.subject.name}’s story',
                onTap: () => _share(button, series, entry),
              ),
            ),
      body: async.isLoading && entry == null
          ? const DetailSkeleton(poster: false)
          : entry == null && async.hasError
          ? Center(
              child: ErrorBubble(
                message: 'Couldn’t load ${series.title}.',
                onRetry: _retry,
              ),
            )
          : entry == null
          ? _Empty(series: series)
          : NotificationListener<ScrollNotification>(
              onNotification: (_) {
                _checkStoryEnd(series, entry);
                return false;
              },
              child: _Body(series: series, entry: entry, storyEnd: _storyEnd),
            ),
    );
  }
}

class _Empty extends StatelessWidget {
  final SeriesDef series;
  const _Empty({required this.series});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: EmptyState(
          pill: 'Nothing this week yet',
          message: series.emptyMessage,
          action: SecondaryButton(
            label: series.pastTitle,
            expand: false,
            onPressed: () =>
                context.push(Routes.seriesPast(series.key, from: 'entry')),
          ),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  final SeriesDef series;
  final SeriesEntry entry;
  final GlobalKey storyEnd;

  const _Body({
    required this.series,
    required this.entry,
    required this.storyEnd,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.q;
    final qt = context.qt;
    final s = entry.subject;
    final slug = s.authorSlug;
    final following =
        slug != null &&
        ref.watch(followedAuthorsProvider.select((f) => f.contains(slug)));
    final week = entry.weekStart;
    final overline = entry.isLive
        ? series.liveOverline
        : week == null
        ? series.title
        : '${series.title} · ${DateFormat.yMMMd().format(week)}';

    // A live week shows the quotes delivered so far: one a day.
    final today = entry.todayDayIndex;
    final quotes = [
      for (final q in entry.quotes)
        if (!entry.isLive || today == null || q.dayIndex <= today) q,
    ];
    final highlighted = entry.isLive ? entry.todayQuote?.dayIndex : null;
    final moreToCome = entry.isLive && quotes.length < entry.quotes.length;

    final source = entry.sourceUrl;
    final sourceUri = source == null ? null : Uri.tryParse(source);

    return ListView(
      padding: const EdgeInsets.only(top: 4, bottom: 36),
      children: [
        BigNameHeader(
          name: s.name,
          imageUrl: s.imageUrl,
          overline: overline,
          caption: s.caption,
          actions: [
            if (slug != null) ...[
              InkPill(
                label: following ? '✓ Following' : 'Follow',
                filled: !following,
                toggled: following,
                semanticLabel: following
                    ? 'Following ${s.name}'
                    : 'Follow ${s.name}',
                onTap: () {
                  HapticFeedback.lightImpact();
                  SeriesEvents.authorAction(
                    series: series.key,
                    action: following ? 'unfollow' : 'follow',
                  );
                  ref.read(followedAuthorsProvider.notifier).toggle(slug);
                },
              ),
              // Wraps rather than overflowing with a long name at large text.
              SeriesLink(
                label: 'More from ${s.name}',
                small: true,
                onTap: () {
                  SeriesEvents.authorAction(series: series.key, action: 'more');
                  context.push(Routes.author(slug));
                },
              ),
            ],
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (entry.headline.isNotEmpty) ...[
                Semantics(
                  header: true,
                  child: Text(entry.headline, style: qt.quoteFeature),
                ),
                const SizedBox(height: 20),
              ],
              SeriesThenNow(entry: entry),
              const SizedBox(height: 18),
              for (final p in entry.paragraphs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(
                    p,
                    style: qt.body.copyWith(
                      color: t.ink,
                      fontSize: 16,
                      height: 1.6,
                    ),
                  ),
                ),
              SizedBox(key: storyEnd, height: 1),
              if (sourceUri != null)
                HeaderLink(
                  label: sourceUri.host.contains('wikipedia.org')
                      ? 'Source: Wikipedia'
                      : 'Source',
                  icon: Icons.north_east_rounded,
                  onTap: () async {
                    SeriesEvents.sourceOpened(series: series.key);
                    await launchUrl(
                      sourceUri,
                      mode: LaunchMode.externalApplication,
                    );
                  },
                ),
            ],
          ),
        ),
        if (quotes.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 28, 16, 2),
            child: SectionOverline(
              entry.isLive ? 'This week’s quotes' : 'Their quotes',
            ),
          ),
          for (final q in quotes)
            _DayQuote(
              entry: entry,
              quote: q,
              today: q.dayIndex == highlighted,
              imageUrl: s.imageUrl,
            ),
          if (moreToCome)
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 0),
              child: Text(
                'A new one each day this week, on Today.',
                style: qt.meta,
              ),
            ),
        ],
        const SizedBox(height: 26),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GroupedList(
            children: [
              GroupedRow(
                title: series.pastTitle,
                description: series.tagline,
                chevron: true,
                onTap: () {
                  SeriesEvents.pastOpened(series: series.key, source: 'entry');
                  context.push(Routes.seriesPast(series.key, from: 'entry'));
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: QTextButton(
            label: 'Report a problem with this story',
            onPressed: () => showReportSheetFor(
              context,
              ReportTarget.seriesEntry(
                entryId: entry.id,
                seriesTitle: series.title,
                name: s.name,
                headline: entry.headline,
                reasons: series.reportReasons,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One of the week's quotes under its day; today's outlined.
class _DayQuote extends StatelessWidget {
  final SeriesEntry entry;
  final SeriesDayQuote quote;
  final bool today;
  final String? imageUrl;

  const _DayQuote({
    required this.entry,
    required this.quote,
    required this.today,
    required this.imageUrl,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    final date = entry.dateOfDay(quote.dayIndex);
    final day = date == null
        ? 'Day ${quote.dayIndex + 1}'
        : DateFormat('EEE d MMM').format(date);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: t.surf,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(
            color: today ? t.acc : t.line,
            width: today ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              (today ? 'Today · $day' : day).toUpperCase(),
              style: context.qt.overline.copyWith(color: today ? t.acc : null),
            ),
            const SizedBox(height: 8),
            MessageBubble(
              message: ThreadMessage.fromQuote(
                quote.quote,
                senderImageUrl: imageUrl,
              ),
              variant: BubbleVariant.compact,
              showSender: false,
              avatarSize: 30,
            ),
          ],
        ),
      ),
    );
  }
}
