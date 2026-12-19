import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/series.dart';
import '../../dtos/series_entry_dto.dart';
import '../../navigation/routes.dart';
import '../../riverpods/series_providers.dart';
import '../thread/thread.dart';

/// Every entry of a series, newest first, paged from `Series/GetAll`.
/// Tapping one opens it. Used by the series' past screen and by its chip
/// in Past messages.
class SeriesPastList extends ConsumerStatefulWidget {
  final SeriesDef series;

  /// Around the rows.
  final EdgeInsets padding;

  const SeriesPastList({
    super.key,
    required this.series,
    this.padding = const EdgeInsets.fromLTRB(16, 10, 16, 24),
  });

  @override
  ConsumerState<SeriesPastList> createState() => _SeriesPastListState();
}

class _SeriesPastListState extends ConsumerState<SeriesPastList> {
  static const _pageSize = 10;
  final _scroll = ScrollController();
  final List<SeriesEntry> _items = [];
  int _page = 1;
  bool _loading = false;
  bool _hasMore = true;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final p = _scroll.position;
      if (p.pixels > p.maxScrollExtent - 500) _fetch();
    });
    _fetch();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final page = await ref.read(
        seriesPageProvider(widget.series.key, _page, _pageSize).future,
      );
      if (!mounted) return;
      setState(() {
        _hasMore = page.hasMore;
        _page++;
        _items.addAll(
          page.entries.where((e) => !_items.any((x) => x.id == e.id)),
        );
      });
    } catch (e) {
      if (kDebugMode) print(e);
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refresh() async {
    for (var p = 1; p < _page; p++) {
      ref.invalidate(seriesPageProvider(widget.series.key, p, _pageSize));
    }
    setState(() {
      _items.clear();
      _page = 1;
      _hasMore = true;
      _loading = false;
    });
    await _fetch();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator.adaptive(
      onRefresh: _refresh,
      child: ListView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: widget.padding,
        children: [
          for (var i = 0; i < _items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Entrance(
                index: i % 8,
                child: SeriesPastRow(series: widget.series, entry: _items[i]),
              ),
            ),
          if (_error && _items.isEmpty)
            ErrorBubble(
              message:
                  'Failed to load ${widget.series.pastTitle.toLowerCase()}.',
              onRetry: _fetch,
            )
          else if (_loading)
            _items.isEmpty
                ? const ThreadSkeleton(count: 3)
                : const LoadMoreIndicator()
          else if (_items.isEmpty)
            EmptyState(
              pill: 'Nothing here yet',
              message: widget.series.emptyMessage,
            ),
        ],
      ),
    );
  }
}

/// One past entry: photo, name, "FIELD · YEARS", the headline, its week.
class SeriesPastRow extends StatelessWidget {
  final SeriesDef series;
  final SeriesEntry entry;

  const SeriesPastRow({super.key, required this.series, required this.entry});

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    final qt = context.qt;
    final s = entry.subject;
    final week = entry.weekStart;
    final weekLabel = entry.isLive
        ? series.liveOverline
        : week == null
        ? null
        : 'Week of ${DateFormat.yMMMd().format(week)}';
    return Semantics(
      button: true,
      label: [
        s.name,
        s.caption,
        entry.headline,
        ?weekLabel,
      ].where((x) => x.isNotEmpty).join('. '),
      excludeSemantics: true,
      child: Pressable(
        pressedScale: 0.985,
        onTap: () => context.push(
          Routes.series(series.key, entryId: entry.id, from: 'past'),
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: t.surf,
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: t.line),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: QNetworkImage(
                  url: s.imageUrl,
                  width: 52,
                  height: 64,
                  initials: initialsOf(s.name),
                  initialsSize: 16,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (weekLabel != null) ...[
                      Text(weekLabel.toUpperCase(), style: qt.overline),
                      const SizedBox(height: 6),
                    ],
                    Text(s.name, style: qt.sectionTitle.copyWith(fontSize: 22)),
                    if (s.caption.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(s.caption, style: qt.meta),
                    ],
                    if (entry.headline.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        entry.headline,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: qt.body.copyWith(color: t.ink),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 16,
                  color: t.mute,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
