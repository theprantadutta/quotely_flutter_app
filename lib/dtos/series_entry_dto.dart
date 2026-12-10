import 'pagination_dto.dart';
import 'quote_dto.dart';

// Weekly series entries (`Series/GetCurrent`, `GetAll`, `GetById`). Parsed
// by hand rather than generated: the backend is new and almost every field
// may be null or missing, and one bad quote must not lose the whole week.

String _str(Object? v) => v is String ? v : (v == null ? '' : v.toString());

String? _optStr(Object? v) {
  final s = v is String ? v.trim() : null;
  return s == null || s.isEmpty ? null : s;
}

int? _int(Object? v) => switch (v) {
  int i => i,
  double d => d.round(),
  String s => int.tryParse(s.trim()),
  _ => null,
};

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// Who an entry is about. Everything but [name] may be missing.
class SeriesSubject {
  final String name;
  final String? authorSlug;
  final int? bornYear;
  final int? diedYear;
  final String? field;
  final String? imageUrl;

  const SeriesSubject({
    required this.name,
    this.authorSlug,
    this.bornYear,
    this.diedYear,
    this.field,
    this.imageUrl,
  });

  factory SeriesSubject.fromJson(Map<String, dynamic> json) => SeriesSubject(
    name: _str(json['name']).trim(),
    authorSlug: _optStr(json['authorSlug']),
    bornYear: _int(json['bornYear']),
    diedYear: _int(json['diedYear']),
    field: _optStr(json['field']),
    imageUrl: _optStr(json['imageUrl']),
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'authorSlug': authorSlug,
    'bornYear': bornYear,
    'diedYear': diedYear,
    'field': field,
    'imageUrl': imageUrl,
  };

  static String _year(int y) => y < 0 ? '${-y} BC' : '$y';

  /// "1853 – 1890", "Born 1853", "Died 1890", or null. Same dash as the
  /// author page's lifespan.
  String? get years {
    final b = bornYear, d = diedYear;
    if (b != null && d != null) return '${_year(b)} – ${_year(d)}';
    if (b != null) return 'Born ${_year(b)}';
    if (d != null) return 'Died ${_year(d)}';
    return null;
  }

  /// "Painting · 1853 – 1890" (either part may be missing).
  String get caption => [?field, ?years].join(' · ');
}

/// One of the week's quotes: the day it belongs to (0 = Monday) and the
/// quote, in the same shape as every other quote endpoint.
class SeriesDayQuote {
  final int dayIndex;
  final QuoteDto quote;

  const SeriesDayQuote({required this.dayIndex, required this.quote});

  /// Null when the quote can't be used (no id or no text).
  static SeriesDayQuote? tryParse(Object? json) {
    if (json is! Map) return null;
    final day = _int(json['dayIndex']);
    final q = json['quote'];
    if (day == null || day < 0 || day > 6 || q is! Map) return null;
    final quote = quoteFromJson(Map<String, dynamic>.from(q));
    return quote == null ? null : SeriesDayQuote(dayIndex: day, quote: quote);
  }

  /// A [QuoteDto] from the API's quote shape, with defaults for anything
  /// missing. Null without an id or text.
  static QuoteDto? quoteFromJson(Map<String, dynamic> json) {
    final id = _str(json['id']).trim();
    final content = _str(json['content']).trim();
    if (id.isEmpty || content.isEmpty) return null;
    final epoch = DateTime.utc(1970);
    final tags = json['tags'];
    return QuoteDto(
      id: id,
      author: _str(json['author']).trim(),
      content: content,
      tags: tags is List
          ? [
              for (final t in tags)
                if (t is String && t.isNotEmpty) t,
            ]
          : const [],
      authorSlug: _str(json['authorSlug']).trim(),
      length: _int(json['length']) ?? content.length,
      dateAdded: _date(json['dateAdded'])?.toUtc() ?? epoch,
      dateModified: _date(json['dateModified'])?.toUtc() ?? epoch,
    );
  }

  Map<String, dynamic> toJson() => {
    'dayIndex': dayIndex,
    'quote': quote.toJson(),
  };
}

/// One week of a series: the person, the story and the week's quotes. In
/// `GetAll` the quotes are left out ([quotes] empty, [quoteCount] set).
class SeriesEntry {
  final String id;
  final String seriesKey;
  final String seriesTitle;

  /// The Monday the week starts on (a date, no time).
  final DateTime? weekStart;
  final bool isLive;
  final SeriesSubject subject;
  final String headline;
  final String thenLine;
  final String nowLine;
  final String story;
  final String? sourceUrl;
  final int quoteCount;

  /// 0 = Monday … 6 = Sunday by the server's UTC day; null on past entries.
  final int? todayDayIndex;

  /// Sorted by day, at most one per day. Days can be missing.
  final List<SeriesDayQuote> quotes;

  const SeriesEntry({
    required this.id,
    required this.seriesKey,
    required this.seriesTitle,
    required this.weekStart,
    required this.isLive,
    required this.subject,
    required this.headline,
    required this.thenLine,
    required this.nowLine,
    required this.story,
    required this.sourceUrl,
    required this.quoteCount,
    required this.todayDayIndex,
    required this.quotes,
  });

  /// Throws [FormatException] without an id or a subject name; anything
  /// else missing gets a default.
  factory SeriesEntry.fromJson(Map<String, dynamic> json) {
    final id = _str(json['id']).trim();
    final subjectJson = json['subject'];
    final subject = subjectJson is Map
        ? SeriesSubject.fromJson(Map<String, dynamic>.from(subjectJson))
        : null;
    if (id.isEmpty || subject == null || subject.name.isEmpty) {
      throw const FormatException('Series entry without an id or subject');
    }
    final byDay = <int, SeriesDayQuote>{};
    final raw = json['quotes'];
    if (raw is List) {
      for (final q in raw) {
        final parsed = SeriesDayQuote.tryParse(q);
        if (parsed != null) byDay.putIfAbsent(parsed.dayIndex, () => parsed);
      }
    }
    final quotes = byDay.values.toList()
      ..sort((a, b) => a.dayIndex.compareTo(b.dayIndex));
    final today = _int(json['todayDayIndex']);
    final week = _date(json['weekStart']);
    return SeriesEntry(
      id: id,
      seriesKey: _str(json['seriesKey']).trim(),
      seriesTitle: _str(json['seriesTitle']).trim(),
      weekStart: week == null
          ? null
          : DateTime.utc(week.year, week.month, week.day),
      isLive: json['isLive'] == true,
      subject: subject,
      headline: _str(json['headline']).trim(),
      thenLine: _str(json['thenLine']).trim(),
      nowLine: _str(json['nowLine']).trim(),
      story: _str(json['story']).trim(),
      sourceUrl: _optStr(json['sourceUrl']),
      quoteCount: _int(json['quoteCount']) ?? quotes.length,
      todayDayIndex: today == null || today < 0 || today > 6 ? null : today,
      quotes: quotes,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'seriesKey': seriesKey,
    'seriesTitle': seriesTitle,
    'weekStart': weekStart?.toIso8601String().substring(0, 10),
    'isLive': isLive,
    'subject': subject.toJson(),
    'headline': headline,
    'thenLine': thenLine,
    'nowLine': nowLine,
    'story': story,
    'sourceUrl': sourceUrl,
    'quoteCount': quoteCount,
    'todayDayIndex': todayDayIndex,
    'quotes': [for (final q in quotes) q.toJson()],
  };

  SeriesEntry copyWith({int? todayDayIndex}) => SeriesEntry(
    id: id,
    seriesKey: seriesKey,
    seriesTitle: seriesTitle,
    weekStart: weekStart,
    isLive: isLive,
    subject: subject,
    headline: headline,
    thenLine: thenLine,
    nowLine: nowLine,
    story: story,
    sourceUrl: sourceUrl,
    quoteCount: quoteCount,
    todayDayIndex: todayDayIndex ?? this.todayDayIndex,
    quotes: quotes,
  );

  /// The story's paragraphs (blank-line separated).
  List<String> get paragraphs => [
    for (final p in story.split(RegExp(r'\n\s*\n')))
      if (p.trim().isNotEmpty) p.trim(),
  ];

  /// Day [day]'s quote. A missing day falls back to the nearest earlier
  /// day's quote, else the nearest later one; null with no quotes at all.
  SeriesDayQuote? quoteForDay(int day) {
    if (quotes.isEmpty) return null;
    SeriesDayQuote? earlier;
    for (final q in quotes) {
      if (q.dayIndex == day) return q;
      if (q.dayIndex < day) earlier = q;
    }
    return earlier ?? quotes.first;
  }

  /// Today's quote ([todayDayIndex], else Monday's).
  SeriesDayQuote? get todayQuote => quoteForDay(todayDayIndex ?? 0);

  /// Monday, the day the story goes out.
  bool get isFirstDay => todayDayIndex == 0;

  /// The date of day [dayIndex] of this week, if the week is known.
  DateTime? dateOfDay(int dayIndex) => weekStart?.add(Duration(days: dayIndex));

  /// The day index [nowUtc] falls on in the week starting [weekStart], or
  /// null outside that week. For a saved copy, whose index went stale.
  static int? dayIndexFor(DateTime weekStart, DateTime nowUtc) {
    final today = DateTime.utc(nowUtc.year, nowUtc.month, nowUtc.day);
    final start = DateTime.utc(weekStart.year, weekStart.month, weekStart.day);
    final days = today.difference(start).inDays;
    return days >= 0 && days <= 6 ? days : null;
  }
}

/// One page of `Series/GetAll`, newest first.
class SeriesPage {
  final List<SeriesEntry> entries;
  final PaginationDto? pagination;

  const SeriesPage({required this.entries, this.pagination});

  /// Entries that can't be parsed are skipped.
  factory SeriesPage.fromJson(Map<String, dynamic> json) {
    final raw = json['entries'];
    final entries = <SeriesEntry>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is! Map) continue;
        try {
          entries.add(SeriesEntry.fromJson(Map<String, dynamic>.from(e)));
        } on FormatException {
          continue;
        }
      }
    }
    final p = json['pagination'];
    PaginationDto? pagination;
    if (p is Map) {
      pagination = PaginationDto(
        pageNumber: _int(p['pageNumber']) ?? 1,
        pageSize: _int(p['pageSize']) ?? entries.length,
        totalItemCount: _int(p['totalItemCount']) ?? entries.length,
      );
    }
    return SeriesPage(entries: entries, pagination: pagination);
  }

  /// Whether a page after this one exists.
  bool get hasMore {
    final p = pagination;
    if (p == null) return false;
    return p.pageNumber * p.pageSize < p.totalItemCount && entries.isNotEmpty;
  }
}
