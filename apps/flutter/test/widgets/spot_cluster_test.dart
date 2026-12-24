import 'package:flutter_test/flutter_test.dart';
import 'package:lookup/models/observation_map.dart';
import 'package:lookup/models/trails.dart' show Coordinate;
import 'package:lookup/widgets/observation_marker.dart';

ObservationSpot _spot(String id, double x) => ObservationSpot(
  id: id,
  kind: 'bird',
  name: id,
  coord: Coordinate(lat: 37, lng: 126 + x / 1000),
  nightSky: null,
  birds: null,
  heritage: null,
);

// 1/1000 degree of longitude = 1px.
Offset _project(ObservationSpot spot) => Offset((spot.coord.lng - 126) * 1000, 0);

void main() {
  final spots = [_spot('a', 0), _spot('b', 10), _spot('c', 20), _spot('d', 200)];

  List<List<String>> ids({String? selected}) => [
    for (final group in clusterSpots(
      spots: spots,
      screenOffsetOf: _project,
      selectedSpotId: selected,
    ))
      [for (final spot in group) spot.id],
  ];

  test('groups overlapping spots, leaves distant and selected ones alone', () {
    expect(ids(), [
      ['a', 'b', 'c'],
      ['d'],
    ]);
    expect(ids(selected: 'b'), [
      ['a', 'c'],
      ['b'],
      ['d'],
    ]);
  });

  test('clusters are used below the max zoom only', () {
    int markers(double zoom) => buildObservationMarkers(
      spots: spots,
      activeKinds: {'bird'},
      onSpotTap: (_) {},
      onClusterTap: (_) {},
      screenOffsetOf: _project,
      zoom: zoom,
    ).length;
    expect(markers(10), 2);
    expect(markers(kClusterMaxZoom), 4);
  });
}
