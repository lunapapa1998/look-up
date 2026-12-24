/// Live backend base URL. Empty by default: the app then reads the public-data
/// snapshot below. Set it only to run against a FastAPI server, e.g.
///   flutter run --dart-define=API_BASE_URL=http://192.168.x.x:8000
const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');

/// Public-data snapshot published by `.github/workflows/public-data.yml`.
const String publicDataBaseUrl = String.fromEnvironment(
  'PUBLIC_DATA_BASE_URL',
  defaultValue:
      'https://raw.githubusercontent.com/lunapapa1998/look-up/public-data/v1',
);

/// Demo fallback mode (spec 052). When true, API providers wrap their HTTP
/// clients in `Fallback*Api`, which serve sample data if the backend fails.
/// Off by default — enable with `--dart-define=DEMO_FALLBACK=true`.
const bool demoFallbackEnabled = bool.fromEnvironment('DEMO_FALLBACK');

// 위치 권한이 없을 때 쓰는 기본 관측 좌표(강화 갯벌)
const double defaultObservationLat = 37.5921;
const double defaultObservationLng = 126.3984;
const String fallbackPlaceName = '강화·서해안';
