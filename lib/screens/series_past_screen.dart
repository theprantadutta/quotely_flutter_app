import 'package:material_ui/material_ui.dart';

import '../components/series/series_past_list.dart';
import '../components/thread/thread.dart';
import '../constants/series.dart';
import '../services/series_events.dart';

/// Every week of a series so far ("Past legends"), newest first.
class SeriesPastScreen extends StatefulWidget {
  final String seriesKey;

  /// Analytics source: entry, link.
  final String source;

  const SeriesPastScreen({
    super.key,
    required this.seriesKey,
    this.source = 'link',
  });

  @override
  State<SeriesPastScreen> createState() => _SeriesPastScreenState();
}

class _SeriesPastScreenState extends State<SeriesPastScreen> {
  @override
  void initState() {
    super.initState();
    // The entry screen logs its own taps (with the source) before pushing.
    if (widget.source != 'entry' && seriesByKey(widget.seriesKey) != null) {
      SeriesEvents.pastOpened(series: widget.seriesKey, source: widget.source);
    }
  }

  @override
  Widget build(BuildContext context) {
    final series = seriesByKey(widget.seriesKey);
    if (series == null) {
      return const ThreadPage(
        body: EmptyState(pill: 'Not found', message: 'This page has moved.'),
      );
    }
    return ThreadPage(
      section: JournalSection.saved,
      title: series.pastTitle,
      subtitle: series.tagline,
      body: SeriesPastList(series: series),
    );
  }
}
