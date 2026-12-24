import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lookup/api/regions_api.dart';
import 'package:lookup/api/snapshot_client.dart';

const _regions = {
  'nearestId': 'ganghwa',
  'regions': [
    {
      'id': 'ganghwa',
      'label': '인천 강화군',
      'distanceKm': 0.0,
      'center': {'lat': 37.7469, 'lng': 126.4878},
      'hasStarSpot': true,
    },
    {
      'id': 'suncheon',
      'label': '전남 순천시',
      'distanceKm': 320.0,
      'center': {'lat': 34.9506, 'lng': 127.4872},
      'hasStarSpot': false,
    },
  ],
};

void main() {
  late List<String> requested;
  late SnapshotClient client;

  setUp(() {
    requested = [];
    client = SnapshotClient(
      'https://data.test/v1',
      inner: MockClient((request) async {
        requested.add(request.url.toString());
        if (request.url.path.endsWith('/regions.json')) {
          return http.Response.bytes(utf8.encode(json.encode(_regions)), 200);
        }
        return http.Response('{}', 200);
      }),
    );
  });

  Future<String> fileFor(String apiPath) async {
    await client.get(Uri.parse('https://snapshot$apiPath'));
    return requested.last.replaceFirst('https://data.test/v1/', '');
  }

  test('maps API requests to the nearest or requested region file', () async {
    const busan = 'lat=35.1&lng=129.0';
    expect(
      await fileFor('/api/suitability?$busan&mode=night'),
      'regions/suncheon/suitability-night.json',
    );
    expect(
      await fileFor('/api/trails?$busan&region=ganghwa'),
      'regions/ganghwa/trails.json',
    );
    expect(
      await fileFor('/api/tide/today?$busan'),
      'regions/suncheon/tide.json',
    );
    expect(
      await fileFor('/api/trails/detail?crsIdx=T_CRS_1'),
      'trails/T_CRS_1.json',
    );
    expect(
      await fileFor('/api/species?sci=Platalea%20minor&ko=x'),
      'species/platalea-minor.json',
    );
    expect(requested.where((u) => u.endsWith('/regions.json')), hasLength(1));
  });

  test('regions are re-sorted by distance from the caller', () async {
    final response = await HttpRegionsApi(
      'https://snapshot',
      client: client,
    ).fetchRegions(lat: 35.1, lng: 129.0);

    expect(response.nearestId, 'suncheon');
    expect(response.regions.map((r) => r.id), ['suncheon', 'ganghwa']);
    expect(response.regions.first.distanceKm, inInclusiveRange(135, 145));
  });

  test('a missing region list is retried on the next request', () async {
    var failures = 1;
    final flaky = SnapshotClient(
      'https://data.test/v1',
      inner: MockClient((request) async {
        if (failures-- > 0) return http.Response('', 503);
        return http.Response.bytes(utf8.encode(json.encode(_regions)), 200);
      }),
    );
    final uri = Uri.parse('https://snapshot/api/regions?lat=37&lng=127');

    await expectLater(flaky.get(uri), throwsA(isA<http.ClientException>()));
    expect((await flaky.get(uri)).statusCode, 200);
  });
}
