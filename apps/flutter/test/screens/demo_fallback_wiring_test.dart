import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lookup/api/demo/fallback_apis.dart';
import 'package:lookup/api/regions_api.dart';
import 'package:lookup/api/trails_api.dart';
import 'package:lookup/screens/trails_catalog_screen.dart';
import 'package:lookup/services/location_service.dart';
import 'package:lookup/state/discovery_providers.dart';
import 'package:lookup/state/sample_data_provider.dart';
import 'package:lookup/widgets/sample_data_notice.dart';

void main() {
  testWidgets(
    'trails catalog: failing APIs fall back to sample courses with the banner and 예시 marks',
    (tester) async {
      final container = ProviderContainer(
        overrides: [
          trailsApiProvider.overrideWith(
            (ref) => FallbackTrailsApi(
              primary: FakeTrailsApi(shouldThrow: true),
              reporter: sampleReporterFor(ref),
            ),
          ),
          regionsApiProvider.overrideWith(
            (ref) => FallbackRegionsApi(
              primary: FakeRegionsApi(shouldThrow: true),
              reporter: sampleReporterFor(ref),
            ),
          ),
          locationServiceProvider.overrideWithValue(
            FakeLocationService(
              const ObservationLocation(
                lat: 37.71,
                lng: 126.42,
                placeName: null,
                isFallback: true,
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: TrailsCatalogScreen()),
        ),
      );
      // Location -> failing fetch -> sample + report -> rebuild.
      for (var i = 0; i < 3; i++) {
        await tester.pump();
      }

      expect(
        container.read(sampleSourcesProvider),
        containsAll([SampleSource.trails, SampleSource.regions]),
      );
      expect(find.byKey(const Key('sample_data_notice')), findsOneWidget);
      expect(find.text('예시 둘레길 1코스'), findsWidgets);
      expect(find.byType(SampleMark), findsWidgets);
      expect(find.text('두루누비 코스'), findsNothing);
    },
  );
}
