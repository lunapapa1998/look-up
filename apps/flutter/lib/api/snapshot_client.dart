import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Serves the app's `/api/...` requests from the static public-data snapshot
/// that GitHub Actions publishes (`apps/backend/scripts/build_snapshot.py`).
///
/// The `Http*Api` classes stay unaware of it, so building with `API_BASE_URL`
/// switches the same app to a live backend. Data exists per supported region:
/// a coordinate is answered with its nearest region.
class SnapshotClient extends http.BaseClient {
  SnapshotClient(this.baseUrl, {http.Client? inner})
    : _inner = inner ?? http.Client();

  final String baseUrl;
  final http.Client _inner;
  Future<List<Map<String, dynamic>>>? _regions;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final query = request.url.queryParameters;
    final path = request.url.path;
    if (path == '/api/regions') return _json(await _sortedRegions(query));

    final file = switch (path) {
      '/api/trips' => 'trips.json',
      '/api/suitability' =>
        '${await _region(query)}/suitability-${query['mode']}.json',
      '/api/starlight-forecast' => '${await _region(query)}/starlight.json',
      '/api/tide/today' => '${await _region(query)}/tide.json',
      '/api/trails' => '${await _region(query)}/trails.json',
      '/api/observation-map' =>
        '${await _region(query)}/observation-map.json',
      '/api/trails/detail' => 'trails/${query['crsIdx']}.json',
      '/api/species' => 'species/${_slug(query['sci'] ?? '')}.json',
      _ => null,
    };
    if (file == null) return _json({'detail': 'not found'}, status: 404);
    return _inner.send(http.Request('GET', Uri.parse('$baseUrl/$file')));
  }

  /// `regions/{id}`: the requested region, else the nearest to `lat`/`lng`.
  Future<String> _region(Map<String, String> query) async {
    final requested = query['region'];
    if (requested != null) return 'regions/$requested';
    return 'regions/${(await _sortedRegions(query))['nearestId']}';
  }

  Future<Map<String, dynamic>> _sortedRegions(Map<String, String> query) async {
    final from = LatLng(
      double.parse(query['lat']!),
      double.parse(query['lng']!),
    );
    final regions = [
      for (final region in await _loadRegions())
        {
          ...region,
          'distanceKm': _distanceKm(
            from,
            region['center'] as Map<String, dynamic>,
          ),
        },
    ]..sort(
        (a, b) =>
            (a['distanceKm'] as double).compareTo(b['distanceKm'] as double),
      );
    return {'nearestId': regions.first['id'], 'regions': regions};
  }

  Future<List<Map<String, dynamic>>> _loadRegions() async {
    try {
      return await (_regions ??= _fetchRegions());
    } catch (_) {
      _regions = null; // retry on the next request
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> _fetchRegions() async {
    final response = await _inner.get(Uri.parse('$baseUrl/regions.json'));
    if (response.statusCode != 200) {
      throw http.ClientException('regions ${response.statusCode}');
    }
    final body =
        json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return (body['regions'] as List<dynamic>).cast<Map<String, dynamic>>();
  }

  static double _distanceKm(LatLng from, Map<String, dynamic> center) {
    final meters = const Distance().as(
      LengthUnit.Meter,
      from,
      LatLng(
        (center['lat'] as num).toDouble(),
        (center['lng'] as num).toDouble(),
      ),
    );
    return (meters / 100).round() / 10;
  }

  /// Must match `slug()` in build_snapshot.py.
  static String _slug(String sciName) => sciName
      .toLowerCase()
      .replaceAll(RegExp('[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');

  static http.StreamedResponse _json(Object body, {int status = 200}) {
    return http.StreamedResponse(
      Stream.value(utf8.encode(json.encode(body))),
      status,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );
  }

  @override
  void close() => _inner.close();
}
