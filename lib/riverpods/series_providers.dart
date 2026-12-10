import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/series.dart';
import '../dtos/series_entry_dto.dart';
import '../services/series_service.dart';

part '../generated/riverpods/series_providers.g.dart';

/// The series endpoints. Overridden in tests.
@Riverpod(keepAlive: true)
SeriesService seriesService(Ref ref) => SeriesService();

/// This week's live entry of [seriesKey], or null when nothing is live.
/// Kept alive like the other "of the day" providers: Today and the entry
/// screen share one load.
@Riverpod(keepAlive: true)
Future<SeriesEntry?> currentSeriesEntry(Ref ref, String seriesKey) =>
    ref.watch(seriesServiceProvider).getCurrent(seriesKey);

/// One entry by id (past legends), or null when it doesn't exist.
@riverpod
Future<SeriesEntry?> seriesEntryById(Ref ref, String id) async {
  // The live entry is usually loaded already.
  for (final series in kSeries) {
    final live = ref.read(currentSeriesEntryProvider(series.key)).value;
    if (live != null && live.id == id) return live;
  }
  return ref.watch(seriesServiceProvider).getById(id);
}

/// One page of [seriesKey]'s entries, newest first. Screens accumulate
/// pages themselves, as Past messages does.
@riverpod
Future<SeriesPage> seriesPage(
  Ref ref,
  String seriesKey,
  int pageNumber,
  int pageSize,
) => ref
    .watch(seriesServiceProvider)
    .getAll(seriesKey, pageNumber: pageNumber, pageSize: pageSize);

/// Ids of entries whose story was opened on this device. Today keeps the
/// story card up after Monday until the story is read, then shows the
/// day's quote instead.
@Riverpod(keepAlive: true)
class SeriesStoriesRead extends _$SeriesStoriesRead {
  static const prefsKey = 'series-stories-read';

  /// Only the latest few matter (one per week per series).
  static const _keep = 30;

  @override
  Set<String> build() {
    _load();
    return const {};
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(prefsKey) ?? const [];
      if (saved.isNotEmpty) state = {...state, ...saved};
    } catch (_) {}
  }

  Future<void> markRead(String entryId) async {
    if (state.contains(entryId)) return;
    state = {...state, entryId};
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = [...prefs.getStringList(prefsKey) ?? const <String>[]]
        ..remove(entryId)
        ..add(entryId);
      await prefs.setStringList(
        prefsKey,
        list.length > _keep ? list.sublist(list.length - _keep) : list,
      );
    } catch (_) {}
  }
}
