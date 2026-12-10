// Shared JSON for the series tests, in the backend's shape.

Map<String, dynamic> quoteJson(String id, {String? content}) => {
  'id': id,
  'author': 'Vincent van Gogh',
  'provider': 'wikiquote',
  'content': content ?? 'I dream my painting and I paint my dream. ($id)',
  'normalizedContent': 'i dream my painting and i paint my dream',
  'tags': ['Art'],
  'authorSlug': 'vincent-van-gogh',
  'length': 41,
  'dateAdded': '2026-11-01T00:00:00Z',
  'dateModified': '2026-11-01T00:00:00Z',
};

Map<String, dynamic> entryJson({
  String id = 'ul-0001',
  List<int> days = const [0, 1, 2, 3, 4, 5, 6],
  int? today = 3,
  bool withQuotes = true,
  bool isLive = true,
  List<Object?> extraQuotes = const [],
  String? imageUrl,
  String name = 'Vincent van Gogh',
  String headline =
      'He sold one painting in his lifetime. Now his work fills museums.',
}) => {
  'id': id,
  'seriesKey': 'unsung-legends',
  'seriesTitle': 'Unsung Legends',
  'weekStart': '2026-12-07',
  'isLive': isLive,
  'subject': {
    'name': name,
    'authorSlug': 'vincent-van-gogh',
    'bornYear': 1853,
    'diedYear': 1890,
    'field': 'Painting',
    'imageUrl': imageUrl,
  },
  'headline': headline,
  'thenLine': 'Sold one painting in his lifetime',
  'nowLine': 'Among the most valued artists in history',
  'story':
      'Vincent van Gogh painted for barely a decade and sold almost '
      'nothing. Critics ignored him and his family worried.\n\n'
      'Today his sunflowers and starry skies are among the best-loved '
      'paintings in the world, and a museum in Amsterdam carries his name.',
  'sourceUrl': 'https://en.wikipedia.org/wiki/Vincent_van_Gogh',
  'quoteCount': 7,
  'todayDayIndex': today,
  if (withQuotes)
    'quotes': [
      for (final d in days) {'dayIndex': d, 'quote': quoteJson('q$d')},
      ...extraQuotes,
    ],
};
