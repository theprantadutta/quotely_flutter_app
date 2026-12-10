import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quotely_flutter_app/constants/notification_types.dart';
import 'package:quotely_flutter_app/constants/series.dart';
import 'package:quotely_flutter_app/constants/shared_preference_keys.dart';
import 'package:quotely_flutter_app/dtos/series_entry_dto.dart';
import 'package:quotely_flutter_app/navigation/routes.dart';
import 'package:quotely_flutter_app/riverpods/series_providers.dart';
import 'package:quotely_flutter_app/services/notification_policy.dart';
import 'package:quotely_flutter_app/services/notification_service.dart';
import 'package:quotely_flutter_app/services/series_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'series_fixtures.dart';

Response _res(int status, [Object? body]) => Response(
  requestOptions: RequestOptions(),
  statusCode: status,
  data: body is String ? body : (body == null ? null : json.encode(body)),
);

/// Dio throws for a 404 by default; the real HttpService rethrows it.
DioException _dio404(String url) => DioException(
  requestOptions: RequestOptions(path: url),
  type: DioExceptionType.badResponse,
  response: Response(
    requestOptions: RequestOptions(path: url),
    statusCode: 404,
    data: '{"errorMessage":"Nothing live"}',
  ),
);

class _FakeHttp {
  final List<String> urls = [];
  Future<Response> Function(String url) handler;
  _FakeHttp(this.handler);

  Future<Response> call(String url) {
    urls.add(url);
    return handler(url);
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('SeriesEntry parsing', () {
    test('a full entry', () {
      final e = SeriesEntry.fromJson(entryJson());
      expect(e.id, 'ul-0001');
      expect(e.seriesKey, 'unsung-legends');
      expect(e.seriesTitle, 'Unsung Legends');
      expect(e.weekStart, DateTime.utc(2026, 12, 7));
      expect(e.isLive, isTrue);
      expect(e.subject.name, 'Vincent van Gogh');
      expect(e.subject.authorSlug, 'vincent-van-gogh');
      expect(e.subject.years, '1853 – 1890');
      expect(e.subject.caption, 'Painting · 1853 – 1890');
      expect(e.headline, startsWith('He sold'));
      expect(e.paragraphs, hasLength(2));
      expect(e.sourceUrl, contains('wikipedia.org'));
      expect(e.quoteCount, 7);
      expect(e.todayDayIndex, 3);
      expect(e.quotes.map((q) => q.dayIndex), [0, 1, 2, 3, 4, 5, 6]);
      expect(e.quotes.first.quote.id, 'q0');
      expect(e.quotes.first.quote.tags, ['Art']);
      expect(e.todayQuote!.quote.id, 'q3');
      expect(e.isFirstDay, isFalse);
    });

    test('nulls everywhere but id and name still parse', () {
      final e = SeriesEntry.fromJson({
        'id': 'ul-0002',
        'seriesKey': null,
        'seriesTitle': null,
        'weekStart': null,
        'isLive': null,
        'subject': {
          'name': 'Emily Dickinson',
          'authorSlug': null,
          'bornYear': null,
          'diedYear': null,
          'field': null,
          'imageUrl': null,
        },
        'headline': null,
        'thenLine': null,
        'nowLine': null,
        'story': null,
        'sourceUrl': null,
        'quoteCount': null,
        'todayDayIndex': null,
        'quotes': null,
      });
      expect(e.subject.name, 'Emily Dickinson');
      expect(e.subject.authorSlug, isNull);
      expect(e.subject.years, isNull);
      expect(e.subject.caption, '');
      expect(e.weekStart, isNull);
      expect(e.isLive, isFalse);
      expect(e.headline, '');
      expect(e.paragraphs, isEmpty);
      expect(e.quotes, isEmpty);
      expect(e.quoteCount, 0);
      expect(e.todayDayIndex, isNull);
      expect(e.todayQuote, isNull);
      expect(e.dateOfDay(2), isNull);
    });

    test('empty strings count as missing; years read either way', () {
      final s = SeriesSubject.fromJson({
        'name': ' Ada Lovelace ',
        'authorSlug': '',
        'imageUrl': '  ',
        'bornYear': '1815',
        'diedYear': null,
      });
      expect(s.name, 'Ada Lovelace');
      expect(s.authorSlug, isNull);
      expect(s.imageUrl, isNull);
      expect(s.years, 'Born 1815');
      expect(
        const SeriesSubject(name: 'Sappho', diedYear: -570).years,
        'Died 570 BC',
      );
    });

    test('no id or no subject name is a FormatException', () {
      expect(
        () => SeriesEntry.fromJson({
          'id': '',
          'subject': {'name': 'X'},
        }),
        throwsFormatException,
      );
      expect(
        () => SeriesEntry.fromJson({'id': 'a', 'subject': null}),
        throwsFormatException,
      );
    });

    test('missing days, bad quotes and duplicates are dropped', () {
      final e = SeriesEntry.fromJson(
        entryJson(
          days: [4, 1],
          extraQuotes: [
            {'dayIndex': 9, 'quote': quoteJson('bad-day')},
            {'dayIndex': 2, 'quote': null},
            {
              'dayIndex': 3,
              'quote': {'id': 'no-text', 'content': ''},
            },
            {'dayIndex': 1, 'quote': quoteJson('dup')},
            'not a map',
          ],
        ),
      );
      expect(e.quotes.map((q) => q.dayIndex), [1, 4]);
      expect(e.quotes.first.quote.id, 'q1');
    });

    test('a quote with nulls gets defaults', () {
      final q = SeriesDayQuote.quoteFromJson({
        'id': 'abc',
        'content': 'Hope is the thing with feathers.',
        'author': null,
        'tags': null,
        'authorSlug': null,
        'length': null,
        'dateAdded': null,
        'dateModified': 'garbage',
      })!;
      expect(q.author, '');
      expect(q.tags, isEmpty);
      expect(q.authorSlug, '');
      expect(q.length, q.content.length);
      expect(q.dateAdded, DateTime.utc(1970));
    });

    test('toJson round-trips', () {
      final e = SeriesEntry.fromJson(entryJson());
      final back = SeriesEntry.fromJson(
        json.decode(json.encode(e.toJson())) as Map<String, dynamic>,
      );
      expect(back.id, e.id);
      expect(back.weekStart, e.weekStart);
      expect(back.quotes.length, e.quotes.length);
      expect(back.subject.years, e.subject.years);
    });

    test('a GetAll page skips broken entries and knows if there is more', () {
      final page = SeriesPage.fromJson({
        'entries': [
          entryJson(id: 'a', withQuotes: false),
          {'id': 'broken'},
          entryJson(id: 'b', withQuotes: false),
        ],
        'pagination': {'pageNumber': 1, 'pageSize': 2, 'totalItemCount': 5},
      });
      expect(page.entries.map((e) => e.id), ['a', 'b']);
      expect(page.entries.first.quotes, isEmpty);
      expect(page.entries.first.quoteCount, 7);
      expect(page.hasMore, isTrue);
      expect(
        SeriesPage.fromJson({
          'entries': [entryJson(withQuotes: false)],
          'pagination': {'pageNumber': 3, 'pageSize': 2, 'totalItemCount': 5},
        }).hasMore,
        isFalse,
      );
      expect(SeriesPage.fromJson({}).entries, isEmpty);
    });
  });

  group('day quote fallback', () {
    SeriesEntry week(List<int> days) =>
        SeriesEntry.fromJson(entryJson(days: days));

    test('the exact day when it is there', () {
      expect(week([0, 1, 2, 3, 4, 5, 6]).quoteForDay(5)!.dayIndex, 5);
    });

    test('a missing day falls back to the nearest earlier day', () {
      final e = week([0, 2, 5]);
      expect(e.quoteForDay(4)!.dayIndex, 2);
      expect(e.quoteForDay(6)!.dayIndex, 5);
      expect(e.quoteForDay(1)!.dayIndex, 0);
    });

    test('no earlier day: any (the nearest later one)', () {
      final e = week([3, 6]);
      expect(e.quoteForDay(0)!.dayIndex, 3);
      expect(e.quoteForDay(2)!.dayIndex, 3);
    });

    test('no quotes at all: null', () {
      expect(week([]).quoteForDay(3), isNull);
    });

    test('todayQuote uses todayDayIndex, else Monday', () {
      final e = SeriesEntry.fromJson(entryJson(days: [0, 4], today: 5));
      expect(e.todayQuote!.dayIndex, 4);
      final past = SeriesEntry.fromJson(entryJson(days: [1, 4], today: null));
      expect(past.todayQuote!.dayIndex, 1);
    });

    test('day index from the week start and today', () {
      final monday = DateTime.utc(2026, 12, 7);
      expect(SeriesEntry.dayIndexFor(monday, DateTime.utc(2026, 12, 7, 1)), 0);
      expect(
        SeriesEntry.dayIndexFor(monday, DateTime.utc(2026, 12, 13, 23)),
        6,
      );
      expect(SeriesEntry.dayIndexFor(monday, DateTime.utc(2026, 12, 14)), null);
      expect(SeriesEntry.dayIndexFor(monday, DateTime.utc(2026, 12, 6)), null);
    });
  });

  group('registry', () {
    test('Unsung Legends is registered with its key, topic and route', () {
      expect(kSeries, contains(kUnsungLegends));
      expect(seriesByKey('unsung-legends'), kUnsungLegends);
      expect(seriesByKey('nope'), isNull);
      expect(seriesByKey(null), isNull);
      expect(kUnsungLegends.title, 'Unsung Legends');
      expect(kUnsungLegends.storyEyebrow, 'Unsung Legends');
      expect(kUnsungLegends.quoteEyebrow, 'This week’s legend');
      expect(kUnsungLegends.topic, 'unsung-legends');
      expect(seriesByTopic('unsung-legends'), kUnsungLegends);
      expect(seriesByPushRoute('/unsung-legends'), kUnsungLegends);
      expect(kUnsungLegends.notificationKind, 'weekly_unsung_legends');
    });

    test('keys are unique, and each series has its notification type', () {
      expect(kSeries.map((s) => s.key).toSet(), hasLength(kSeries.length));
      for (final s in kSeries) {
        expect(kNotificationTypes, contains(s.notification), reason: s.key);
        expect(s.notification.group, NotificationGroup.series);
        expect(s.notification.topic, s.key);
        expect(kSeriesDefaultOnPrefKeys, contains(s.notification.prefKey));
        expect(
          NotificationService.calmDefaultOn,
          contains(s.notification.prefKey),
        );
      }
      expect(NotificationService.allTopics, contains('unsung-legends'));
      expect(NotificationGroup.series.label, 'Stories');
    });

    test('share text fills the template and drops empty lines', () {
      final full = kUnsungLegends.shareTextFor(
        name: 'Vincent van Gogh',
        years: '1853 – 1890',
        headline: 'He sold one painting in his lifetime.',
        thenLine: 'Sold one painting',
        nowLine: 'Among the most valued artists',
      );
      expect(full, startsWith('Vincent van Gogh (1853 – 1890)\n'));
      expect(full, contains('Then: Sold one painting\n'));
      expect(full, contains('Now: Among the most valued artists\n'));
      expect(full, endsWith('Unsung Legends, on Quotely\n'));

      final bare = kUnsungLegends.shareTextFor(name: 'Emily Dickinson');
      expect(bare, 'Emily Dickinson\n\nUnsung Legends, on Quotely\n');
    });

    test('push routes, topics and kinds map to the series', () {
      expect(kLegacyRedirects['/unsung-legends'], startsWith('/series/'));
      expect(
        kLegacyRedirects['/unsung-legends'],
        Routes.series('unsung-legends', from: 'push'),
      );
      expect(
        NotificationKind.of(data: {'routeName': '/unsung-legends'}),
        'weekly_unsung_legends',
      );
      expect(
        NotificationKind.of(from: '/topics/unsung-legends'),
        'weekly_unsung_legends',
      );
      expect(Routes.series('unsung-legends'), '/series/unsung-legends');
      expect(
        Routes.series('unsung-legends', entryId: 'ul-1', from: 'past'),
        '/series/unsung-legends/entry/ul-1?from=past',
      );
      expect(
        Routes.seriesPast('unsung-legends'),
        '/series/unsung-legends/past',
      );
    });
  });

  group('notifications', () {
    Future<Set<String>> launch(Map<String, Object> stored) async {
      SharedPreferences.setMockInitialValues(stored);
      await NotificationService.resolveDefaults();
      final subscribed = <String>{};
      await NotificationService(
        subscribe: (t) async => subscribed.add(t),
        unsubscribe: (_) async {},
        dailyQuote: (_) async => true,
      ).initializeNotificationPreferencesOnce();
      return subscribed;
    }

    test(
      'an updated install that never had the toggle is subscribed',
      () async {
        final topics = await launch({
          kNotificationsInitializedKey: true,
          kHasSeenNotificationPrompt: true,
          kNotificationEnabled: true,
          kNotificationQuoteOfTheDay: true,
          kNotificationDailyInspiration: false,
          kNotificationTrimShownKey: true,
        });
        expect(topics, contains('unsung-legends'));
      },
    );

    test('an updated calm install is subscribed too', () async {
      final topics = await launch({
        kNotificationDefaultsKey: 'calm',
        kNotificationsInitializedKey: true,
        kNotificationQuoteOfTheDay: true,
      });
      expect(topics, contains('unsung-legends'));
    });

    test('turned off, or everything off: not subscribed', () async {
      expect(
        await launch({
          kNotificationsInitializedKey: true,
          kNotificationEnabled: true,
          kNotificationUnsungLegends: false,
        }),
        isNot(contains('unsung-legends')),
      );
      expect(
        await launch({
          kNotificationsInitializedKey: true,
          kNotificationEnabled: false,
        }),
        isEmpty,
      );
    });
  });

  group('SeriesService', () {
    SeriesService service(_FakeHttp http, {DateTime? now}) => SeriesService(
      fetch: http.call,
      baseUrl: 'https://api.test/api/v1',
      now: () => now ?? DateTime.utc(2026, 12, 10, 9),
    );

    test('getCurrent asks for the series and parses the entry', () async {
      final http = _FakeHttp((_) async => _res(200, entryJson()));
      final e = await service(http).getCurrent('unsung-legends');
      expect(e!.id, 'ul-0001');
      expect(
        http.urls.single,
        'https://api.test/api/v1/Series/GetCurrent?seriesKey=unsung-legends',
      );
    });

    test('a 404 (thrown by Dio) means nothing is live', () async {
      final http = _FakeHttp((url) async => throw _dio404(url));
      expect(await service(http).getCurrent('unsung-legends'), isNull);
    });

    test(
      'a 404 response means nothing is live, and forgets the copy',
      () async {
        var status = 200;
        final http = _FakeHttp(
          (_) async => status == 200 ? _res(200, entryJson()) : _res(404),
        );
        final s = service(http);
        expect(await s.getCurrent('unsung-legends'), isNotNull);
        status = 404;
        expect(await s.getCurrent('unsung-legends'), isNull);
        // Offline afterwards: the pulled entry must not come back.
        http.handler = (_) async => throw Exception('offline');
        expect(s.getCurrent('unsung-legends'), throwsException);
      },
    );

    test('offline: the saved copy of this week, its day moved on', () async {
      final http = _FakeHttp((_) async => _res(200, entryJson(today: 3)));
      await service(http).getCurrent('unsung-legends');

      http.handler = (_) async => throw Exception('offline');
      final saturday = await service(
        http,
        now: DateTime.utc(2026, 12, 12, 8),
      ).getCurrent('unsung-legends');
      expect(saturday!.id, 'ul-0001');
      expect(saturday.todayDayIndex, 5);

      // Next week the copy is stale: the error surfaces instead.
      expect(
        service(
          http,
          now: DateTime.utc(2026, 12, 15),
        ).getCurrent('unsung-legends'),
        throwsException,
      );
    });

    test('other failures throw', () async {
      final http = _FakeHttp((_) async => _res(500, 'oops'));
      expect(service(http).getCurrent('unsung-legends'), throwsException);
      expect(service(http).getAll('unsung-legends'), throwsException);
      expect(service(http).getById('x'), throwsException);
    });

    test('getAll pages, getById finds one or null', () async {
      final http = _FakeHttp((url) async {
        if (url.contains('GetAll')) {
          return _res(200, {
            'entries': [entryJson(id: 'b', withQuotes: false)],
            'pagination': {'pageNumber': 2, 'pageSize': 1, 'totalItemCount': 3},
          });
        }
        if (url.contains('id=missing')) throw _dio404(url);
        return _res(200, entryJson(id: 'b', today: null));
      });
      final s = service(http);
      final page = await s.getAll('unsung-legends', pageNumber: 2, pageSize: 1);
      expect(page.entries.single.id, 'b');
      expect(page.hasMore, isTrue);
      expect(http.urls.last, contains('pageNumber=2&pageSize=1'));
      expect(http.urls.last, contains('seriesKey=unsung-legends'));

      expect((await s.getById('b'))!.quotes, hasLength(7));
      expect(await s.getById('missing'), isNull);
    });
  });

  group('providers', () {
    test('the current entry is shared, and by-id reuses it', () async {
      final http = _FakeHttp((url) async {
        if (url.contains('GetCurrent')) return _res(200, entryJson());
        return _res(200, entryJson(id: 'ul-0000', today: null));
      });
      final container = ProviderContainer(
        overrides: [
          seriesServiceProvider.overrideWithValue(
            SeriesService(fetch: http.call, baseUrl: 'https://api.test'),
          ),
        ],
      );
      addTearDown(container.dispose);

      final current = await container.read(
        currentSeriesEntryProvider('unsung-legends').future,
      );
      expect(current!.id, 'ul-0001');
      await container.read(currentSeriesEntryProvider('unsung-legends').future);
      expect(http.urls.where((u) => u.contains('GetCurrent')), hasLength(1));

      final same = await container.read(
        seriesEntryByIdProvider('ul-0001').future,
      );
      expect(same!.id, 'ul-0001');
      expect(http.urls.where((u) => u.contains('GetById')), isEmpty);

      final past = await container.read(
        seriesEntryByIdProvider('ul-0000').future,
      );
      expect(past!.id, 'ul-0000');
      expect(http.urls.last, contains('GetById?id=ul-0000'));
    });

    test('nothing live is null, not an error', () async {
      final container = ProviderContainer(
        overrides: [
          seriesServiceProvider.overrideWithValue(
            SeriesService(
              fetch: (url) async => throw _dio404(url),
              baseUrl: 'https://api.test',
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      expect(
        await container.read(
          currentSeriesEntryProvider('unsung-legends').future,
        ),
        isNull,
      );
    });

    test('stories read are remembered across launches', () async {
      var container = ProviderContainer();
      container.read(seriesStoriesReadProvider);
      await container
          .read(seriesStoriesReadProvider.notifier)
          .markRead('ul-0001');
      expect(container.read(seriesStoriesReadProvider), {'ul-0001'});
      container.dispose();

      container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(seriesStoriesReadProvider);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(seriesStoriesReadProvider), contains('ul-0001'));
    });
  });
}
