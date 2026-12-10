import 'app_analytics.dart';

/// Analytics for the weekly series (docs/analytics.md). Every event carries
/// `series` (the key, e.g. unsung-legends); entry ids are never sent.
abstract final class SeriesEvents {
  /// Today cards already logged this run, so paging back and forth over a
  /// card logs it once.
  static final Set<String> _shown = {};

  /// A Today card came on screen. [card]: story or quote.
  static void cardShown({
    required String series,
    required String entryId,
    required String card,
    required int? day,
  }) {
    if (!_shown.add('$entryId:$card')) return;
    logAppEvent('series_card_shown', {
      'series': series,
      'card': card,
      'day': ?day,
    });
  }

  /// A Today card was tapped through to the entry.
  static void cardOpened({required String series, required String card}) =>
      logAppEvent('series_card_opened', {'series': series, 'card': card});

  /// The entry screen opened. [source]: today_story, today_quote, push,
  /// past, author, link. [live]: this week's entry or a past one.
  static void entryViewed({
    required String series,
    required String source,
    required bool live,
  }) => logAppEvent('series_entry_viewed', {
    'series': series,
    'source': source,
    'live': live.toString(),
  });

  /// The end of the story scrolled into view.
  static void storyRead({required String series, required bool live}) =>
      logAppEvent('series_story_read', {
        'series': series,
        'live': live.toString(),
      });

  /// The past list opened. [source]: entry, past_messages, link.
  static void pastOpened({required String series, required String source}) =>
      logAppEvent('series_past_opened', {'series': series, 'source': source});

  /// The source link (Wikipedia) was opened.
  static void sourceOpened({required String series}) =>
      logAppEvent('series_source_opened', {'series': series});

  /// "More from (name)" or the Follow button on the entry screen.
  static void authorAction({required String series, required String action}) =>
      logAppEvent('series_author_action', {'series': series, 'action': action});

  /// Testing only: forget which cards were logged.
  static void resetForTest() => _shown.clear();
}
