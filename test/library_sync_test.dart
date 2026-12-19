import 'package:flutter_test/flutter_test.dart';
import 'package:quotely_flutter_app/services/library_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Nothing can be downloaded in a test, so a sync that really tries must
  // fail. It used to skip every download when no one was listening and then
  // record the library as synced.
  test('a silent sync downloads, and never claims success without it', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await LibrarySync.downloadAll(), isFalse);
    expect(await LibrarySync.lastSynced(), isNull);
  });

  test('a pack without a recorded count is not shown as saved', () async {
    SharedPreferences.setMockInitialValues({
      LibrarySync.lastSyncedKey: DateTime(2026).toIso8601String(),
    });
    final counts = await LibrarySync.packCounts();
    expect(counts.values, everyElement(isNull));
  });

  test('a list cut off by the server never deletes local rows', () {
    expect(LibrarySync.isComplete(20), isFalse);
    expect(LibrarySync.isComplete(1490), isTrue);
    expect(LibrarySync.isComplete(5000), isFalse);
  });
}
