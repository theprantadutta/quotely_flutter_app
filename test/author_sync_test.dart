import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quotely_flutter_app/database/database.dart';
import 'package:quotely_flutter_app/dtos/author_dto.dart';
import 'package:quotely_flutter_app/dtos/author_response_dto.dart';
import 'package:quotely_flutter_app/dtos/pagination_dto.dart';
import 'package:quotely_flutter_app/service_locator/init_service_locators.dart';
import 'package:quotely_flutter_app/services/author_service.dart';
import 'package:quotely_flutter_app/services/drift_author_service.dart';

AuthorDto _author(String id) => AuthorDto.fromJson({
  'id': id,
  'name': 'Author $id',
  'bio': '',
  'description': '',
  'link': '',
  'quoteCount': 3,
  'slug': 'author-$id',
  'imageUrl': null,
  'dateAdded': '2026-01-01T00:00:00Z',
  'dateModified': '2026-01-01T00:00:00Z',
});

void main() {
  late AppDatabase db;
  final fetch = AuthorService.fetchSyncPage;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    getIt.registerSingleton<AppDatabase>(db);
    await DriftAuthorService.saveAuthorsToDatabase([_author('removed')]);
  });

  tearDown(() async {
    AuthorService.fetchSyncPage = fetch;
    await getIt.reset();
    await db.close();
  });

  void serve(List<AuthorDto> all, {int? total, int size = 100}) =>
      AuthorService.fetchSyncPage = (page) async => AuthorResponseDto(
        authors: all.skip((page - 1) * size).take(size).toList(),
        pagination: PaginationDto(
          pageNumber: page,
          pageSize: size,
          totalItemCount: total ?? all.length,
        ),
      );

  Future<Set<String>> local() async => {
    for (final a in await db.select(db.authors).get()) a.id,
  };

  test('every page is saved, and an author removed there goes here', () async {
    serve([for (var i = 0; i < 250; i++) _author('$i')]);
    expect(await AuthorService.syncAll(), 250);
    final ids = await local();
    expect(ids, hasLength(250));
    expect(ids, isNot(contains('removed')));
  });

  test('an incomplete list deletes nothing', () async {
    serve([for (var i = 0; i < 150; i++) _author('$i')], total: 250);
    expect(await AuthorService.syncAll(), 150);
    expect(await local(), contains('removed'));
  });

  test('an empty or tiny list deletes nothing', () async {
    serve([]);
    await AuthorService.syncAll();
    serve([_author('1')]);
    await AuthorService.syncAll();
    expect(await local(), {'removed', '1'});
  });
}
