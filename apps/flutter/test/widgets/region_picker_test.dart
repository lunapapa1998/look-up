import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lookup/api/regions_api.dart';
import 'package:lookup/models/region.dart';
import 'package:lookup/services/location_service.dart';
import 'package:lookup/state/discovery_providers.dart';
import 'package:lookup/widgets/region_picker.dart';

const _start = ObservationLocation(
  lat: 37.6,
  lng: 126.4,
  placeName: '강화도',
  isFallback: false,
);

class _NoPermission extends FakeLocationService {
  _NoPermission() : super(_start);

  @override
  Future<ObservationLocation> deviceLocation() =>
      throw const LocationUnavailableException('위치 권한이 필요해요');
}

Future<ProviderContainer> _open(WidgetTester tester) async {
  final container = ProviderContainer(
    overrides: [
      locationServiceProvider.overrideWithValue(_NoPermission()),
      regionsApiProvider.overrideWithValue(
        FakeRegionsApi(
          response: const RegionsResponse(
            nearestId: 'suncheon',
            regions: [
              RegionSummary(
                id: 'suncheon',
                label: '전남 순천시',
                distanceKm: 300,
                center: RegionCenter(lat: 34.88, lng: 127.5),
                hasStarSpot: false,
              ),
            ],
          ),
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showRegionPicker(context),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('열기'));
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('picking a region moves the whole app there', (tester) async {
    final container = await _open(tester);
    container.read(selectedRegionProvider.notifier).state = 'ganghwa';

    await tester.tap(find.byKey(const Key('region_option_suncheon')));
    await tester.pumpAndSettle();

    final location = container.read(locationProvider).requireValue;
    expect((location.lat, location.placeName), (34.88, '순천시'));
    expect(container.read(selectedRegionProvider), isNull);
    expect(find.text('어디를 볼까요?'), findsNothing);
  });

  testWidgets('a denied permission explains itself and changes nothing', (
    tester,
  ) async {
    final container = await _open(tester);
    await tester.tap(find.text('내 위치에서 가까운 지역'));
    await tester.pumpAndSettle();

    expect(find.text('위치 권한이 필요해요'), findsOneWidget);
    expect(container.read(locationProvider).requireValue.placeName, '강화도');
  });
}
