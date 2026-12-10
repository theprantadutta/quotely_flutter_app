import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/urls.dart';
import '../dtos/series_entry_dto.dart';
import 'http_service.dart';

typedef SeriesFetch = Future<Response> Function(String url);

/// The weekly series endpoints (`Series/GetCurrent`, `GetAll`, `GetById`),
/// generic over the series key.
///
/// The current entry is network first with a saved copy for offline: a
/// pulled entry (users flagged it) must disappear on the next load, so a
/// saved copy is only used when the backend can't be reached, and only
/// within its own week (its day index is recomputed from the date).
class SeriesService {
  /// [fetch] replaces the HTTP call and [baseUrl] the API root (tests).
  SeriesService({SeriesFetch? fetch, String? baseUrl, DateTime Function()? now})
    : _fetch = fetch ?? HttpService.get,
      _baseUrl = baseUrl,
      _now = now ?? DateTime.now;

  final SeriesFetch _fetch;
  final String? _baseUrl;
  final DateTime Function() _now;

  String get _base => _baseUrl ?? kApiUrl ?? '';

  static const _cachePrefix = 'series-current:';

  /// This week's live entry, or null when nothing is live (404).
  Future<SeriesEntry?> getCurrent(String seriesKey) async {
    final url =
        '$_base/$kGetCurrentSeriesEntry?seriesKey=${Uri.encodeQueryComponent(seriesKey)}';
    final String? body;
    try {
      body = await _get(url);
    } catch (e) {
      final saved = await _savedCurrent(seriesKey);
      if (saved != null) return saved;
      rethrow;
    }
    if (body == null) {
      await _forget(seriesKey);
      return null;
    }
    final entry = SeriesEntry.fromJson(_decode(body));
    await _save(seriesKey, body);
    return entry;
  }

  /// A page of past (and the live) entries, newest first, without quotes.
  Future<SeriesPage> getAll(
    String seriesKey, {
    int pageNumber = 1,
    int pageSize = 10,
  }) async {
    final body = await _get(
      '$_base/$kGetAllSeriesEntries'
      '?seriesKey=${Uri.encodeQueryComponent(seriesKey)}'
      '&pageNumber=$pageNumber&pageSize=$pageSize',
    );
    if (body == null) return const SeriesPage(entries: []);
    return SeriesPage.fromJson(_decode(body));
  }

  /// One entry with its quotes, or null when it doesn't exist (404).
  Future<SeriesEntry?> getById(String id) async {
    final body = await _get(
      '$_base/$kGetSeriesEntryById?id=${Uri.encodeQueryComponent(id)}',
    );
    if (body == null) return null;
    return SeriesEntry.fromJson(_decode(body));
  }

  /// The body of a 200, null for a 404; anything else throws.
  Future<String?> _get(String url) async {
    final Response response;
    try {
      response = await _fetch(url);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
    final status = response.statusCode;
    if (status == 404) return null;
    if (status == 200) {
      final data = response.data;
      if (data is String) return data;
      if (data is Map || data is List) return json.encode(data);
    }
    throw Exception('Series request failed ($status): $url');
  }

  static Map<String, dynamic> _decode(String body) {
    final decoded = json.decode(body);
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
    throw const FormatException('Expected a JSON object');
  }

  // --- Saved copy of the current entry ---------------------------------------

  Future<void> _save(String seriesKey, String body) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_cachePrefix$seriesKey', body);
    } catch (e) {
      debugPrint('Series: could not save $seriesKey: $e');
    }
  }

  Future<void> _forget(String seriesKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_cachePrefix$seriesKey');
    } catch (_) {}
  }

  /// The saved entry, if it is still this week's; its day index updated.
  Future<SeriesEntry?> _savedCurrent(String seriesKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final body = prefs.getString('$_cachePrefix$seriesKey');
      if (body == null) return null;
      final entry = SeriesEntry.fromJson(_decode(body));
      final week = entry.weekStart;
      if (week == null) return null;
      final day = SeriesEntry.dayIndexFor(week, _now().toUtc());
      if (day == null) return null;
      return entry.copyWith(todayDayIndex: day);
    } catch (e) {
      debugPrint('Series: saved copy of $seriesKey unusable: $e');
      return null;
    }
  }
}
