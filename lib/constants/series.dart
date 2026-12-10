import 'notification_types.dart';

/// A weekly series: one entry a week (a person, a story, seven quotes),
/// served by the backend's generic `Series/*` endpoints and keyed by [key].
///
/// Everything series-specific the app shows or sends lives here. A new
/// weekly feature is a new [SeriesDef] (plus its [NotificationType]) added to
/// [kSeries] and [kSeriesNotificationTypes]: the Today card, the entry
/// screen, the past list, the notification toggle, push routing and the
/// report flow all read from this registry.
class SeriesDef {
  /// The backend's `seriesKey`, also the FCM topic and the route segment.
  final String key;

  /// "Unsung Legends".
  final String title;

  /// One line under the title on the past list ("Doubted then, celebrated
  /// now").
  final String tagline;

  /// Today's overline on the entry's first day, over the story card.
  final String storyEyebrow;

  /// Today's overline on the other days, over that day's quote.
  final String quoteEyebrow;

  /// The story card's button ("Read their story").
  final String readStoryLabel;

  /// The entry screen's overline while the entry is live ("This week's
  /// legend"); past entries show their week instead.
  final String liveOverline;

  /// The past list: screen title, its chip in Past messages, and the link
  /// to it from the entry screen.
  final String pastTitle;
  final String pastChipLabel;

  /// Shown when nothing is live ("A new legend arrives on Monday.").
  final String emptyMessage;

  /// The chip on an author's page while they are this week's subject.
  final String featuredLabel;

  /// The push's `routeName` (the backend sends it; it opens the entry).
  final String pushRoute;

  /// The `notif_open` analytics kind.
  final String notificationKind;

  /// Its toggle in Settings → Notifications.
  final NotificationType notification;

  /// Text share. Placeholders: {name}, {years}, {headline}, {then}, {now},
  /// {title}. Empty parts collapse (see [shareTextFor]).
  final String shareTemplate;

  /// The report sheet's reasons, besides "Something else".
  final List<String> reportReasons;

  const SeriesDef({
    required this.key,
    required this.title,
    required this.tagline,
    required this.storyEyebrow,
    required this.quoteEyebrow,
    required this.readStoryLabel,
    required this.liveOverline,
    required this.pastTitle,
    required this.pastChipLabel,
    required this.emptyMessage,
    required this.featuredLabel,
    required this.pushRoute,
    required this.notificationKind,
    required this.notification,
    required this.shareTemplate,
    required this.reportReasons,
  });

  /// FCM topic: the series key.
  String get topic => notification.topic ?? key;

  /// The share text for an entry, from [shareTemplate]. Lines whose
  /// placeholders are all empty are dropped.
  String shareTextFor({
    required String name,
    String? years,
    String? headline,
    String? thenLine,
    String? nowLine,
  }) {
    final values = {
      '{name}': name,
      '{years}': years ?? '',
      '{headline}': headline ?? '',
      '{then}': thenLine ?? '',
      '{now}': nowLine ?? '',
      '{title}': title,
    };
    final lines = <String>[];
    for (final line in shareTemplate.split('\n')) {
      final placeholders = values.keys.where(line.contains).toList();
      final allEmpty =
          placeholders.isNotEmpty &&
          placeholders.every((p) => values[p]!.trim().isEmpty);
      if (allEmpty) continue;
      var out = line;
      values.forEach((k, v) => out = out.replaceAll(k, v.trim()));
      // "Name ()" when years are missing.
      out = out.replaceAll(RegExp(r'\s*\(\s*\)'), '');
      lines.add(out);
    }
    return '${lines.join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim()}\n';
  }
}

// --- Unsung Legends ------------------------------------------------------------

const kUnsungLegendsKey = 'unsung-legends';
const kNotificationUnsungLegends = 'notification-unsung-legends';

const _unsungLegendsNotification = NotificationType(
  title: 'Unsung Legends',
  schedule: 'Mondays',
  primerDescription: 'A weekly story: doubted then, celebrated now',
  prefKey: kNotificationUnsungLegends,
  topic: kUnsungLegendsKey,
  group: NotificationGroup.series,
  isNew: true,
);

const kUnsungLegends = SeriesDef(
  key: kUnsungLegendsKey,
  title: 'Unsung Legends',
  tagline: 'Doubted then, celebrated now',
  storyEyebrow: 'Unsung Legends',
  quoteEyebrow: 'This week’s legend',
  readStoryLabel: 'Read their story',
  liveOverline: 'This week’s legend',
  pastTitle: 'Past legends',
  pastChipLabel: 'Legends',
  emptyMessage: 'A new legend arrives on Monday.',
  featuredLabel: 'Featured in Unsung Legends',
  pushRoute: '/unsung-legends',
  notificationKind: 'weekly_unsung_legends',
  notification: _unsungLegendsNotification,
  shareTemplate:
      '{name} ({years})\n'
      '{headline}\n'
      '\n'
      'Then: {then}\n'
      'Now: {now}\n'
      '\n'
      '{title}, on Quotely',
  reportReasons: [
    'Something in the story is wrong',
    'Wrong person, dates or photo',
    'A quote isn’t theirs',
    'Disrespectful or inappropriate',
  ],
);

// --- Registry ------------------------------------------------------------------

/// Every series, in the order Today and Past messages show them.
const List<SeriesDef> kSeries = [kUnsungLegends];

/// Their notification toggles; spread into [kNotificationTypes].
const List<NotificationType> kSeriesNotificationTypes = [
  _unsungLegendsNotification,
];

/// Series notifications are on by default, for new installs too.
const List<String> kSeriesDefaultOnPrefKeys = [kNotificationUnsungLegends];

SeriesDef? seriesByKey(String? key) {
  for (final s in kSeries) {
    if (s.key == key) return s;
  }
  return null;
}

SeriesDef? seriesByPushRoute(String? route) {
  for (final s in kSeries) {
    if (s.pushRoute == route) return s;
  }
  return null;
}

SeriesDef? seriesByTopic(String? topic) {
  for (final s in kSeries) {
    if (s.topic == topic) return s;
  }
  return null;
}
