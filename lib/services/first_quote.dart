import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../database/database.dart';
import '../dtos/quote_dto.dart';
import '../service_locator/init_service_locators.dart';
import '../util/profanity.dart';
import 'drift_quote_service.dart';
import 'first_run.dart';
import 'retractions.dart';

/// A quote to open Today on when today's quote isn't there in time
/// (offline, or a slow network on the very first open): one from the local
/// database if it has any, else one of the quotes bundled with the app.
/// The same pick all day, a different one the next.
abstract final class FirstQuote {
  /// How long Today waits for today's quote before opening on this instead.
  static const grace = Duration(milliseconds: 1500);

  static const asset = 'assets/data/starter_quotes.json';

  /// Used only if the bundled file can't be read.
  static final _lastResort = (
    content: 'Well done is better than well said.',
    author: 'Benjamin Franklin',
  );

  /// Long lines read badly as the very first thing someone sees.
  static const _maxLength = 180;

  /// [local] replaces the database read and [bundle] the asset bundle
  /// (tests).
  static Future<({QuoteDto quote, String source})> pick(
    DateTime day, {
    Future<List<QuoteDto>> Function()? local,
    AssetBundle? bundle,
  }) async {
    final index = _dayIndex(day);
    try {
      final rows = [
        for (final q in await (local ?? _local)())
          if (q.content.trim().isNotEmpty &&
              q.content.length <= _maxLength &&
              isClean(q.content) &&
              !Retractions.isRetracted('quote:${q.id}'))
            q,
      ];
      if (rows.isNotEmpty) {
        return (quote: rows[index % rows.length], source: ContentSource.cache);
      }
    } catch (e) {
      debugPrint('FirstQuote: local read failed: $e');
    }
    final seed = await bundled(bundle: bundle);
    return (quote: seed[index % seed.length], source: ContentSource.seed);
  }

  /// The bundled quotes; never empty.
  static Future<List<QuoteDto>> bundled({AssetBundle? bundle}) async {
    try {
      final raw = await (bundle ?? rootBundle).loadString(asset);
      final list = json.decode(raw) as List<dynamic>;
      final quotes = [
        for (var i = 0; i < list.length; i++)
          _quote(
            i,
            (list[i] as Map<String, dynamic>)['content'] as String,
            (list[i] as Map<String, dynamic>)['author'] as String,
            [
              for (final t in (list[i] as Map)['tags'] as List? ?? const [])
                '$t',
            ],
          ),
      ];
      if (quotes.isNotEmpty) return quotes;
    } catch (e) {
      debugPrint('FirstQuote: bundled quotes unreadable: $e');
    }
    return [_quote(0, _lastResort.content, _lastResort.author, const [])];
  }

  static QuoteDto _quote(
    int i,
    String content,
    String author,
    List<String> tags,
  ) {
    final d = DateTime.utc(2026);
    return QuoteDto(
      id: 'starter-$i',
      author: author,
      content: content,
      tags: tags,
      // No author page for these; the attribution isn't a link.
      authorSlug: '',
      length: content.length,
      dateAdded: d,
      dateModified: d,
    );
  }

  static int _dayIndex(DateTime day) => DateTime.utc(
    day.year,
    day.month,
    day.day,
  ).difference(DateTime.utc(2026)).inDays.abs();

  static Future<List<QuoteDto>> _local() async {
    if (!getIt.isRegistered<AppDatabase>()) return const [];
    final rows = await DriftQuoteService.getLocalQuotesWithPagination(
      pageNumber: 1,
      pageSize: 60,
      tags: const [],
    );
    return QuoteDto.fromQuoteList(rows);
  }
}
