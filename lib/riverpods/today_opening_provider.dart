import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../constants/urls.dart';
import '../dtos/quote_dto.dart';
import '../services/first_quote.dart';
import '../services/first_run.dart';
import '../services/local_first.dart';
import 'today_quote_of_the_day_provider.dart';

part '../generated/riverpods/today_opening_provider.g.dart';

/// What Today opens on for a content-first install.
class TodayOpening {
  /// Shown first when today's quote wasn't there in time; null when it was.
  final QuoteDto? fallback;

  /// Where the first line came from, for `first_content_shown`
  /// (see [ContentSource]).
  final String source;

  const TodayOpening({this.fallback, required this.source});
}

/// Waits up to [FirstQuote.grace] for today's quote; if it doesn't come (or
/// fails, as it does offline on a first open), Today opens on a
/// [FirstQuote] instead. Decided once per run: when today's quote turns up
/// later it follows the fallback rather than replacing the line on screen.
@Riverpod(keepAlive: true)
Future<TodayOpening> todayOpening(Ref ref) async {
  final cached = await LocalFirst.hasCopy(
    '$kApiUrl/$kGetTodayQuoteOfTheDay',
    todayOnly: true,
  );
  try {
    // Read, not watched: a refresh of today's quote must not re-decide.
    await ref
        .read(fetchTodayQuoteOfTheDayProvider.future)
        .timeout(FirstQuote.grace);
    return TodayOpening(
      source: cached ? ContentSource.cache : ContentSource.network,
    );
  } catch (_) {
    final pick = await FirstQuote.pick(DateTime.now());
    return TodayOpening(fallback: pick.quote, source: pick.source);
  }
}
