# 위를 봐요 (Look Up)

> 고개를 들면 여행이 시작됩니다. 낮에는 새를, 밤에는 별을 찾아 떠나는 관찰 여행 앱.

〈위를 봐요〉는 날씨·천문·물때·빛공해 데이터와 시민과학 탐조 기록을 모아 "지금 어디서 무엇을 보기 좋은지"를 알려 주는 Flutter 앱입니다. 낮 모드에서는 새 관찰 여정을, 밤 모드에서는 별 관찰 여정을 안내합니다.

| 구분 | 주소 |
|---|---|
| 웹 데모 (GitHub Pages) | https://lunapapa1998.github.io/look-up/ |
| Android 데모 APK | 과제 제출 Google Drive 폴더에 `위를봐요_android_demo.apk`로 제출 (공개 배포하지 않음) |

## 데이터가 앱까지 오는 길

앱은 서버 대신 `public-data` 브랜치의 JSON 파일을 읽습니다. GitHub Actions(`.github/workflows/public-data.yml`)가 공공데이터 API를 호출해 12개 지역(강화·평창·인제·영월·철원·서산 천수만·순천·신안·영양·무주·창녕·제주)의 결과를 저장합니다.

- 인증키는 GitHub Secrets의 `DATA_GO_KR_SERVICE_KEY`에만 둡니다. 앱과 저장소에는 키가 들어가지 않습니다.
- 한 번 갱신하면 다음 실행을 직접 부르고, 다음 실행은 1시간 가까이 기다렸다가 갱신합니다. 저장소 Settings → Environments에 `hourly`(Wait timer 55분)가 있어야 하며, 2027년 2월 말까지 이어집니다. 공공데이터 서버에 접속이 막힌 GitHub 컴퓨터가 배정되면 기다리지 않고 다른 컴퓨터에서 최대 5번 다시 시도합니다. 연결이 끊기면 예약 실행이 다시 시작하는데, GitHub 사정으로 늦을 수 있습니다.
- 서비스별 연결 상태와 마지막 수집 시각은 `public-data` 브랜치의 `v1/meta.json`에서 확인합니다.
- 공개 웹 데모도 앱과 같은 `public-data` 데이터를 읽습니다.

## 주요 기능

- **홈 · 오늘의 관찰 여정**: 오늘 조건(관찰 적합도 점수·골든타임) → 추천 장소 → 주변 코스·음식점 → 기록하기
- **낮/밤/자동 모드 전환**: 낮은 새 관찰, 밤은 별 관찰 중심으로 화면·추천이 바뀜
- **관찰 지도**: 새 관찰 기록이 있는 장소, 별 관측지(SQM·Bortle 추정치), 주변 음식점, 두루누비 코스. 겹치는 스팟은 묶어서 표시
- **발견**: 두루누비 코리아둘레길 코스, 코스별 낮·밤 적합도, 코스 끝 주변 음식점
- **1박 2일**: 새 관찰지 → 음식점 → 별 관측지 → 숙소 → 걷기길·볼거리로 이어지는 지역별 추천 일정과 계획 미리보기(날짜·인원·달 밝기). 예약·결제는 없음
- **내 기록**: 새/별 관찰 기록과 배지. 기기에만 저장되며 회원가입이 없음

### 미구현·제한 사항

- **지원 지역**: 위 12개 지역. 다른 곳에서는 가장 가까운 지역의 정보를 보여줍니다.
- **새 관찰 기록은 실시간이 아님**: GBIF에 공개된 최근 5년간의 이맘때 기록입니다.
- **SQM·Bortle 등급은 추정치**입니다. 실시간 측정값이 아니라 위성 자료 기반 빛공해 지도(World Atlas 2015)에서 읽은 값입니다.
- **웹 경로선 미표시**: 웹에서는 두루누비 GPX 경로선을 불러오지 못해 출발·도착 지점만 표시될 수 있습니다.

## 데이터 및 외부 API 출처

| 데이터 | 제공 | 용도 |
|---|---|---|
| 초단기 날씨 | 기상청 단기예보 (공공데이터포털) | 관찰 조건(하늘·습도·바람·강수) |
| 일출몰·월령 | 한국천문연구원 (공공데이터포털) | 골든타임, 달 위상, 별 관측 시간 |
| 조석(만조·간조) | 국립해양조사원 (공공데이터포털) | 갯벌 탐조 물때 |
| 두루누비 걷기길 코스 | 한국관광공사 (공공데이터포털) | 발견 탭 코스·경로 |
| 주변 음식점 | 한국관광공사 TourAPI (공공데이터포털) | 코스·관측지 주변 식당 |
| 새 관찰 기록 | GBIF (CC0, CC BY 4.0. eBird Observation Dataset 등) | 탐조 지점·종·마릿수 |
| 새 한국어 이름 | 위키데이터 | 종 이름 |
| 장소 한글 지명 | OpenStreetMap Nominatim | 새 관찰 장소 이름 |
| 종 설명·사진 | 위키백과 | 종 정보 화면 |
| 빛공해 | World Atlas of Artificial Night Sky Brightness 2015 (VIIRS 기반, 앱 내장 격자) | SQM·Bortle 추정 |
| 지도 타일 | © OpenStreetMap contributors, Esri | 지도 |

관찰 적합도 점수·추천은 위 데이터를 바탕으로 백엔드가 계산한 값이며, 공공기관이 직접 제공하는 점수가 아닙니다.

## 저장소 구조

```
apps/flutter   Flutter 앱 (Android · iOS · Web 공용)
apps/backend   FastAPI 백엔드 (공공데이터·외부 API 연동, 점수 계산)
docs/          기획·디자인 문서, UI 목업
specs/         기능 명세
```

## 로컬 실행

### 준비물

- Flutter SDK (Dart 3.12 이상, 개발·검증은 Flutter 3.47.8)
- Python 3.12 이상 + [uv](https://docs.astral.sh/uv/) (백엔드)
- (선택) [just](https://github.com/casey/just) — 저장소 루트 `justfile`의 실행 레시피

### 1. 백엔드 (선택, 기본 앱은 public-data를 읽음)

```bash
cp apps/backend/.env.example .env     # 저장소 루트에 .env 생성 후 각 API 키 입력
cd apps/backend
uv sync
uv run pytest -q                      # 테스트
cd ../..
just backend-dev                      # .env를 읽어 0.0.0.0:8000에서 실행
```

`.env`에는 공공데이터포털 서비스 키가 필요합니다(`apps/backend/.env.example` 참고). 키는 저장소에 올리지 마세요.

### 2. 웹앱

```bash
cd apps/flutter
flutter pub get

# 수집된 공공데이터로 실행
flutter run -d chrome

# 로컬 백엔드에 연결해 실행
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8000

# 백엔드 없이 예시 데이터로 실행
flutter run -d chrome --dart-define=DEMO_FALLBACK=true

# 정적 웹 빌드 (GitHub Pages용 예: --base-href /look-up/)
flutter build web --release --base-href /look-up/ --dart-define=DEMO_FALLBACK=true
```

브라우저에서 백엔드를 호출하려면 백엔드의 CORS 허용 출처에 웹앱 주소가 포함되어야 합니다.

### 3. Android 앱 실행·빌드

```bash
cd apps/flutter
flutter run -d <기기ID> --dart-define=DEMO_FALLBACK=true
flutter build apk --debug --dart-define=DEMO_FALLBACK=true
```

- Android SDK(platform 36, build-tools 36)와 JDK 17이 필요합니다.
- 릴리스 서명 키(`android/key.properties`)도 저장소에 포함하지 않습니다. 없으면 디버그 빌드를 사용하세요.

### Android 데모 APK 설치

1. `위를봐요_android_demo.apk`를 휴대폰으로 받습니다(Android 7.0 이상).
2. 파일을 눌러 설치하고, "출처를 알 수 없는 앱" 안내가 나오면 설정에서 해당 앱의 설치를 허용합니다.
3. Play 프로텍트 경고가 나오면 [세부정보] → [무시하고 설치]를 선택합니다.
4. 앱 이름은 `위를봐요`로 표시됩니다. 실행 후 「시작하기」를 누르세요.

데모 APK는 디버그 키로 서명된 테스트용이며 예시 데이터로 동작합니다.
