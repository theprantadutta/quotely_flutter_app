import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:quotely_flutter_app/dtos/author_dto.dart';
import 'package:quotely_flutter_app/dtos/author_response_dto.dart';
import 'package:quotely_flutter_app/dtos/pagination_dto.dart';
import 'package:quotely_flutter_app/services/drift_author_service.dart';
import 'package:quotely_flutter_app/util/pagination_seed.dart';

import '../constants/urls.dart';
import 'http_service.dart';
import 'local_first.dart';

/// Authors, local first (see [LocalFirst]).
class AuthorService {
  static const _syncPageSize = 500;

  /// Fewer authors than this is suspect and never used to delete local rows.
  static const _pruneMinimum = 100;

  /// One page of the full list, in an order that holds across pages.
  @visibleForTesting
  static Future<AuthorResponseDto> Function(int page)
  fetchSyncPage = (page) async {
    final response = await HttpService.get(
      '$kApiUrl/$kGetAllAuthors?pageNumber=$page&pageSize=$_syncPageSize&seed=1',
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to fetch authors');
    }
    return AuthorResponseDto.fromJson(json.decode(response.data));
  };

  /// Downloads every author and drops local ones the backend removed.
  /// Paged, because `getAllRows` stops at 500. Returns how many there are.
  static Future<int> syncAll() async {
    final byId = <String, AuthorDto>{};
    var total = 0;
    for (var page = 1; page <= 100; page++) {
      final dto = await fetchSyncPage(page);
      total = dto.pagination.totalItemCount;
      for (final a in dto.authors) {
        byId[a.id] = a;
      }
      if (dto.authors.isEmpty || byId.length >= total) break;
    }
    await DriftAuthorService.saveAuthorsToDatabase(byId.values.toList());
    // Only a complete list may delete.
    if (byId.length == total && total >= _pruneMinimum) {
      await DriftAuthorService.pruneMissing(byId.keys.toSet());
    }
    return byId.length;
  }

  /// A page of authors (optionally matching [search]).
  Future<AuthorResponseDto> getAllAuthors({
    required String search,
    required int pageNumber,
    required int pageSize,
    int? seed,
  }) {
    final effectiveSeed = seed ?? PaginationSeed.current;
    return LocalFirst.load<AuthorResponseDto>(
      key: 'authors:$search:$pageNumber:$pageSize',
      local: () async => AuthorResponseDto(
        authors: AuthorDto.fromAuthorList(
          await DriftAuthorService.getLocalAuthorsWithPagination(
            pageNumber: pageNumber,
            pageSize: pageSize,
            searchTerm: search,
            seed: effectiveSeed,
          ),
        ),
        pagination: PaginationDto(
          pageNumber: 0,
          pageSize: 0,
          totalItemCount: 0,
        ),
      ),
      remote: () async {
        final uri = Uri.parse('$kApiUrl/$kGetAllAuthors').replace(
          queryParameters: {
            'search': search,
            'pageNumber': pageNumber.toString(),
            'pageSize': pageSize.toString(),
            'seed': effectiveSeed.toString(),
          },
        );
        final response = await HttpService.get(uri.toString());
        if (response.statusCode != 200) {
          throw Exception('Authors request failed: ${response.statusCode}');
        }
        final dto = AuthorResponseDto.fromJson(json.decode(response.data));
        if (dto.authors.isNotEmpty) {
          await DriftAuthorService.saveAuthorsToDatabase(dto.authors);
        }
        return dto;
      },
      isEmpty: (r) => r.authors.isEmpty,
    );
  }

  /// One author's details, or null if unknown both locally and remotely.
  Future<AuthorDto?> getAuthorDetails({required String authorSlug}) {
    return LocalFirst.load<AuthorDto?>(
      key: 'author:$authorSlug',
      local: () async {
        final row = await DriftAuthorService.getLocalAuthorBySlug(authorSlug);
        return row == null ? null : AuthorDto.fromDrift(row);
      },
      remote: () async {
        final response = await HttpService.get(
          '$kApiUrl/$kGetAuthorDetails?authorSlug=$authorSlug',
        );
        if (response.statusCode != 200) {
          throw Exception('Author request failed: ${response.statusCode}');
        }
        final data = json.decode(response.data);
        if (data == null) return null;
        final dto = AuthorDto.fromJson(data);
        await DriftAuthorService.saveAuthorsToDatabase([dto]);
        return dto;
      },
      isEmpty: (a) => a == null,
    );
  }
}
