import 'dart:async';

import 'package:flutter/material.dart' show Icons;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../api/demo/fallback_apis.dart';
import '../api/gpx_api.dart';
import '../api/observation_map_api.dart';
import '../api/regions_api.dart';
import '../api/snapshot_client.dart';
import '../api/species_api.dart';
import '../api/starlight_api.dart';
import '../api/suitability_api.dart';
import '../api/tide_api.dart';
import '../api/trails_api.dart';
import '../api/trips_api.dart';
import '../config.dart';
import '../models/discovery.dart';
import '../models/observation_map.dart';
import '../models/region.dart';
import '../models/species.dart';
import '../models/starlight_forecast.dart';
import '../models/tide.dart';
import '../models/trails.dart';
import '../models/trip.dart';
import '../services/location_service.dart';
import 'sample_data_provider.dart';

/// Wiring for the suitability engine backend API.
///
/// [discoveryProvider] fetches live data via [SuitabilityApi]; [hotspotsProvider]
/// still returns hardcoded mock data pending its own backend contract.

/// Wall-clock provider so tests can override the clock deterministically.
/// Read exactly once per provider build, not polled.
final nowProvider = Provider<DateTime>((ref) => DateTime.now());

enum ObsModeSource { auto, manual }

class ObsModeState {
  const ObsModeState({required this.mode, required this.source});

  final ObsMode mode;
  final ObsModeSource source;
}

ObsMode modeForHour(int hour) {
  return (hour < 6 || hour >= 19) ? ObsMode.night : ObsMode.day;
}

class ObsModeController extends Notifier<ObsModeState> {
  @override
  ObsModeState build() {
    return ObsModeState(
      mode: modeForHour(ref.read(nowProvider).hour),
      source: ObsModeSource.auto,
    );
  }

  void setManual(ObsMode mode) {
    state = ObsModeState(mode: mode, source: ObsModeSource.manual);
  }

  void resetToAuto() {
    state = ObsModeState(
      mode: modeForHour(ref.read(nowProvider).hour),
      source: ObsModeSource.auto,
    );
  }
}

/// Currently selected observation mode (day/night), driving which mock
/// content the discovery screen surfaces.
final obsModeProvider = NotifierProvider<ObsModeController, ObsModeState>(
  ObsModeController.new,
);

/// HTTP client behind every `Http*Api`: the public-data snapshot, unless the
/// build names a live backend.
final apiClientProvider = Provider<http.Client>((ref) {
  final client = apiBaseUrl.isEmpty
      ? SnapshotClient(publicDataBaseUrl)
      : http.Client();
  ref.onDispose(client.close);
  return client;
});

/// With the snapshot client only the `/api/...` path of a request matters.
const String _apiBaseUrl = apiBaseUrl == '' ? 'https://snapshot' : apiBaseUrl;

final suitabilityApiProvider = Provider<SuitabilityApi>((ref) {
  final api = HttpSuitabilityApi(_apiBaseUrl, client: ref.watch(apiClientProvider));
  if (!demoFallbackEnabled) return api;
  return FallbackSuitabilityApi(primary: api, reporter: sampleReporterFor(ref));
});

final locationServiceProvider = Provider<LocationService>((ref) {
  return GeolocatorLocationService();
});

class LocationNotifier extends AsyncNotifier<ObservationLocation> {
  @override
  Future<ObservationLocation> build() async {
    final service = ref.watch(locationServiceProvider);
    return service.currentLocation();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(locationServiceProvider).currentLocation(),
    );
  }

  /// Shows [region] everywhere: score, map, courses.
  void moveToRegion(RegionSummary region) {
    ref.read(selectedRegionProvider.notifier).state = null;
    state = AsyncData(
      ObservationLocation(
        lat: region.center.lat,
        lng: region.center.lng,
        placeName: region.label.split(' ').last,
        isFallback: false,
      ),
    );
  }

  /// Uses the phone's position, asking for permission if needed. Throws
  /// [LocationUnavailableException] when it cannot be read.
  Future<void> moveToDevice() async {
    final location = await ref.read(locationServiceProvider).deviceLocation();
    ref.read(selectedRegionProvider.notifier).state = null;
    state = AsyncData(location);
  }
}

final locationProvider =
    AsyncNotifierProvider<LocationNotifier, ObservationLocation>(
      LocationNotifier.new,
    );

class DiscoveryNotifier
    extends FamilyAsyncNotifier<DiscoveryOverview, ObsMode> {
  @override
  Future<DiscoveryOverview> build(ObsMode mode) async {
    ref.keepAlive();
    final api = ref.watch(suitabilityApiProvider);
    final location = await ref.watch(locationProvider.future);
    final overview = await api.fetchSuitability(
      lat: location.lat,
      lng: location.lng,
      mode: mode,
    );
    if (overview.weatherRefreshing) {
      unawaited(_pollWeather(api, location, mode));
    }
    return overview;
  }

  Future<void> _pollWeather(
    SuitabilityApi api,
    ObservationLocation location,
    ObsMode mode,
  ) async {
    for (var attempt = 0; attempt < 30; attempt++) {
      await Future<void>.delayed(const Duration(seconds: 1));
      try {
        final updated = await api.fetchSuitability(
          lat: location.lat,
          lng: location.lng,
          mode: mode,
        );
        state = AsyncData(updated);
        if (!updated.weatherRefreshing) return;
      } catch (_) {
        // Keep the already-rendered partial data and try again briefly.
      }
    }
  }
}

final discoveryProvider =
    AsyncNotifierProvider.family<DiscoveryNotifier, DiscoveryOverview, ObsMode>(
      DiscoveryNotifier.new,
    );

final trailsApiProvider = Provider<TrailsApi>((ref) {
  final api = HttpTrailsApi(_apiBaseUrl, client: ref.watch(apiClientProvider));
  if (!demoFallbackEnabled) return api;
  return FallbackTrailsApi(primary: api, reporter: sampleReporterFor(ref));
});

final tripsApiProvider = Provider<TripsApi>(
  (ref) => HttpTripsApi(_apiBaseUrl, client: ref.watch(apiClientProvider)),
);

final tripsProvider = FutureProvider<List<Trip>>(
  (ref) => ref.watch(tripsApiProvider).fetchTrips(),
);

final regionsApiProvider = Provider<RegionsApi>((ref) {
  final api = HttpRegionsApi(_apiBaseUrl, client: ref.watch(apiClientProvider));
  if (!demoFallbackEnabled) return api;
  return FallbackRegionsApi(primary: api, reporter: sampleReporterFor(ref));
});

final regionsProvider = FutureProvider<RegionsResponse>((ref) async {
  final api = ref.watch(regionsApiProvider);
  final location = await ref.watch(locationProvider.future);
  return api.fetchRegions(lat: location.lat, lng: location.lng);
});

/// null means follow the nearest region.
final selectedRegionProvider = StateProvider<String?>((ref) => null);

final speciesApiProvider = Provider<SpeciesApi>((ref) {
  final api = HttpSpeciesApi(_apiBaseUrl, client: ref.watch(apiClientProvider));
  if (!demoFallbackEnabled) return api;
  return FallbackSpeciesApi(primary: api, reporter: sampleReporterFor(ref));
});

typedef SpeciesQuery = ({String? sci, String? ko});

final speciesInfoProvider = FutureProvider.family<SpeciesInfo, SpeciesQuery>((
  ref,
  query,
) {
  final api = ref.watch(speciesApiProvider);
  return api.fetchSpecies(sci: query.sci, ko: query.ko);
});

final tideApiProvider = Provider<TideApi>((ref) {
  final api = HttpTideApi(_apiBaseUrl, client: ref.watch(apiClientProvider));
  if (!demoFallbackEnabled) return api;
  return FallbackTideApi(primary: api, reporter: sampleReporterFor(ref));
});

typedef TideQuery = ({double lat, double lng});

final tideTodayProvider = FutureProvider.family<TodayTides, TideQuery>((
  ref,
  query,
) {
  final api = ref.watch(tideApiProvider);
  return api.fetchTodayTides(lat: query.lat, lng: query.lng);
});

class TrailsNotifier extends AsyncNotifier<TrailsResponse> {
  @override
  Future<TrailsResponse> build() async {
    final api = ref.watch(trailsApiProvider);
    final location = await ref.watch(locationProvider.future);
    final regionId = ref.watch(selectedRegionProvider);
    return api.fetchTrails(
      lat: location.lat,
      lng: location.lng,
      region: regionId,
    );
  }
}

final trailsProvider = AsyncNotifierProvider<TrailsNotifier, TrailsResponse>(
  TrailsNotifier.new,
);

final trailDetailProvider = FutureProvider.family<TrailDetailResponse, String>((
  ref,
  crsIdx,
) {
  final api = ref.watch(trailsApiProvider);
  return api.fetchTrailDetail(crsIdx: crsIdx);
});

final gpxApiProvider = Provider<GpxApi>((ref) {
  return HttpGpxApi();
});

typedef TrailTrack = ({TrailCourse course, List<LatLng> points});

final observationTrailTracksProvider = FutureProvider<List<TrailTrack>>((
  ref,
) async {
  final trails = await ref.watch(trailsProvider.future);
  final courses = trails.courses;
  final gpxApi = ref.watch(gpxApiProvider);
  final tracks = await Future.wait(
    courses.map((course) => gpxApi.fetchGpxTrack(course.gpxUrl)),
  );
  return [
    for (var i = 0; i < courses.length; i++)
      (course: courses[i], points: tracks[i]),
  ];
});

final hotspotsProvider = Provider<List<Hotspot>>((ref) {
  return const [
    Hotspot(
      mode: ObsMode.day,
      badges: ['환경부 인증 생태관광지', 'EAAF 철새 핵심 경로'],
      suitabilityScore: 94,
      scoreIcon: Icons.trending_up,
      overlayIcon: Icons.visibility,
      overlayHeadline: '저어새 & 검은머리물떼새 140+',
      overlayTimestamp: '14분 전 기록',
      title: '강화도 동막갯벌 & 여차리 도래지',
      subtitle: '서울 58km',
      description:
          '만조 2시간 전 갯골을 따라 물이 차오르며 수백 마리의 도요물떼새가 둑방 50m 지점까지 접근하고 있습니다. 가을 이동기 최고의 관측 창구입니다.',
      metas: [
        HotspotMeta(icon: Icons.schedule, label: '14:00~17:00'),
        HotspotMeta(icon: Icons.lens_blur, label: '배율 8x-10x 권장'),
      ],
      ctaLabel: '관찰 루트 >',
    ),
    Hotspot(
      mode: ObsMode.night,
      badges: ['빛공해 1등급 보호구역', '페르세우스 극대기'],
      suitabilityScore: 92,
      scoreIcon: Icons.auto_awesome,
      overlayIcon: Icons.flare,
      overlayHeadline: '은하수 아치 · 시간당 유성 15+',
      overlayTimestamp: '달 위상 8% (삭)',
      title: '영월 별마로 & 봉래산 다크스카이',
      subtitle: '해발 799m',
      description:
          '습도 38%, 운량 5% 미만의 맑은 상공입니다. 22시 30분 이후 궁수자리부터 백조자리까지 육안으로 은하수 분기대를 뚜렷하게 관측할 수 있습니다.',
      metas: [
        HotspotMeta(icon: Icons.schedule, label: '22:30~02:00'),
        HotspotMeta(icon: Icons.bedtime, label: '암적응 15분 필수'),
      ],
      ctaLabel: '관측 스팟 >',
    ),
  ];
});

final observationMapApiProvider = Provider<ObservationMapApi>((ref) {
  final api = HttpObservationMapApi(_apiBaseUrl, client: ref.watch(apiClientProvider));
  if (!demoFallbackEnabled) return api;
  return FallbackObservationMapApi(
    primary: api,
    reporter: sampleReporterFor(ref),
  );
});

class ObservationMapNotifier extends AsyncNotifier<ObservationMapResponse> {
  @override
  Future<ObservationMapResponse> build() async {
    final api = ref.watch(observationMapApiProvider);
    final location = await ref.watch(locationProvider.future);
    return api.fetchObservationMap(lat: location.lat, lng: location.lng);
  }

  Future<void> refreshAtCenter({
    required double lat,
    required double lng,
  }) async {
    state = const AsyncLoading();
    final api = ref.read(observationMapApiProvider);
    state = await AsyncValue.guard(
      () => api.fetchObservationMap(lat: lat, lng: lng),
    );
  }
}

final observationMapProvider =
    AsyncNotifierProvider<ObservationMapNotifier, ObservationMapResponse>(
      ObservationMapNotifier.new,
    );

typedef SpotSuitabilityQuery = ({double lat, double lng, ObsMode mode});

final spotSuitabilityProvider =
    FutureProvider.family<DiscoveryOverview, SpotSuitabilityQuery>((
      ref,
      query,
    ) {
      final api = ref.watch(suitabilityApiProvider);
      return api.fetchSuitability(
        lat: query.lat,
        lng: query.lng,
        mode: query.mode,
      );
    });

final starlightApiProvider = Provider<StarlightApi>((ref) {
  final api = HttpStarlightApi(_apiBaseUrl, client: ref.watch(apiClientProvider));
  if (!demoFallbackEnabled) return api;
  return FallbackStarlightApi(primary: api, reporter: sampleReporterFor(ref));
});

final tonightSkyForecastProvider = FutureProvider<StarlightForecast>((
  ref,
) async {
  final api = ref.watch(starlightApiProvider);
  final location = await ref.watch(locationProvider.future);
  return api.fetchForecast(lat: location.lat, lng: location.lng);
});

typedef SpotStarlightQuery = ({double lat, double lng});

final spotStarlightForecastProvider =
    FutureProvider.family<StarlightForecast, SpotStarlightQuery>((
      ref,
      query,
    ) {
      final api = ref.watch(starlightApiProvider);
      return api.fetchForecast(lat: query.lat, lng: query.lng);
    });
