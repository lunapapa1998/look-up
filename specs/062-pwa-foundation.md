# 위를 봐요 PWA 기반: Vite + React + TypeScript, 설치 없는 모바일·웹, public-data 읽기 전용

> Lightweight plan-f3 spec. 다시 만드는 〈위를 봐요〉의 앱 뼈대를 `apps/pwa`에 세운다. 061의 원고를 읽어 7장 화면을 만들되, 화면별 연출 다듬기는 063, 배포는 064 범위다. 기존 Flutter 앱·백엔드·GitHub Actions는 건드리지 않는다.

## Metadata (append-only; do not delete prior lines)

- created: 2026-12-25
- modified: 2026-12-25 brain
- refs: specs/061-story-bible-pwa.md, factory/teams/pwa.yaml, .claude/agents/pwa-engineer.md, apps/flutter/lib/api/snapshot_client.dart(스냅샷 경로 규칙 참고), apps/backend/app/starlight/models.py, docs/design/README.md(접근성 원칙)
- risk: high
- team: pwa (domain apps/pwa)
- order: 061 Phase 3 완료 후 시작. 062 → 063 → 064.

## Purpose

휴대폰 브라우저에서 설치 없이 열리고 홈 화면에 추가할 수 있으며 데스크톱 웹에서도 같은 앱이 동작하는 PWA 기반을 만든다. 동화 7장이 곧 앱의 7개 화면이다.

## Problem

새 서비스에는 코드가 한 줄도 없다. 기존 Flutter 앱은 새·조석·둘레길이 얽혀 있어 별관측만 떼어내기보다 새로 세우는 편이 빠르고, PWA 요구(설치 없음, 오프라인, 웹 공용)는 Flutter 웹보다 Vite 기반이 가볍다.

## Solution

`apps/pwa`에 Vite + React 19 + TypeScript + vite-plugin-pwa 프로젝트를 만든다. 데이터는 기존 `public-data` 브랜치 스냅샷을 읽기 전용으로 가져오고, 스토리는 `apps/pwa/story/chapters.json`을 가져와 화면에 넣는다. 테마·셸·7개 화면·오프라인 캐시·테스트까지 한 번에 세운다.

## 불변 조건

- **기존 코드 불변**: `apps/flutter`, `apps/backend`, `.github/workflows/*`, `public-data` 브랜치는 수정하지 않는다. 데이터는 HTTPS GET으로만 읽는다.
- **설치 없음**: 네이티브 래퍼·스토어 패키징 없음. 웹 매니페스트(이름 "위를 봐요", 세로 고정, 테마색은 art-direction의 남색/크림)와 서비스 워커로 홈 화면 추가와 오프라인을 지원한다.
- **스토리는 콘텐츠다**: 챕터 본문은 `story/chapters.json`에서만 가져온다. 컴포넌트에 본문을 하드코딩하거나 바꿔 쓰지 않는다. 슬롯은 데이터로 치환하고, 데이터가 없으면 `fallbacks`의 문장을 쓴다.
- **단정 금지·출처 표기**: 061 바이블의 원칙을 따른다. 데이터 상태(`live`/`approx`/`degraded`, 스냅샷 생성 시각 `meta.json.generatedAt`)를 화면 어딘가에 작게라도 보여 준다. 빛공해 등급은 "추정"으로 표기한다.
- **위치**: 브라우저 Geolocation은 선택. 거부하거나 없으면 지역 선택 화면(12개)으로 간다. 좌표는 기기 밖으로 보내지 않는다(스냅샷 선택에만 사용).
- **접근성**: 본문 명도 대비 4.5:1, 터치 타깃 44px, 글자 크기 확대 대응. 암적응 화면(5장)은 적색 필터 토글이며 기본은 꺼짐.
- **의존성 최소화**: react, react-dom, react-router, vite-plugin-pwa, vitest, @testing-library/react, eslint, typescript 외 추가 시 핸드오프 노트에 이유를 적는다. 지도 라이브러리는 이 spec에서 쓰지 않는다(4장은 목록·카드로 시작, 지도는 063에서 검토).
- `pnpm run check` = `tsc --noEmit && eslint . && vitest run && vite build`. 이 스크립트가 `just pwa-check`의 계약이다.

## 데이터 계약 (public-data 스냅샷, 읽기 전용)

기본 URL `https://raw.githubusercontent.com/lunapapa1998/look-up/public-data/v1` (`VITE_PUBLIC_DATA_BASE_URL`로 교체 가능).

| 파일 | 쓰는 필드 | 쓰는 화면 |
|---|---|---|
| `meta.json` | `generatedAt`, `sources{}`, `starSpots{ 이름: [ {title, addr1, mapx(경도), mapy(위도)} ] }` | 상태 표기, 4장 |
| `regions.json` | `regions[] { id, label, center{lat,lng}, hasStarSpot }` | 지역 선택, 4장 |
| `regions/<id>/starlight.json` | `summary`, `timing{ sunset, civil_twilight_end, nautical_twilight_end, astronomical_twilight_end }`, `target{ id, name, constellation, target_type, direction, observation_mode, description }`, `conditions{ lunar_age_days, moon_illumination_pct, moon_phase_name, sqm_value, sky_class, milky_way_visible }`, `all_visible_targets[]`, `degraded` | 2·3·5·6장 |
| `regions/<id>/suitability-night.json` | `score`, `label`, `bortleClass`, `nightSkyStatus`, `degraded`, `goldenHours[] { mode, label, timeRange, description }`(mode=night만), `telemetry[] { kind, label, value }`(sky·humidity·wind), `moon{ illumination, phaseName, moonrise, moonset, status }`, `layers[] { key, status }` | 2·5장 |

가장 가까운 지역 계산은 `regions[].center`와 기기 좌표의 haversine 거리로 앱 안에서 한다(기존 Flutter `SnapshotClient`와 같은 규칙).

## Relevant Files

### New Files

- `apps/pwa/package.json`, `pnpm-lock.yaml`, `vite.config.ts`(vite-plugin-pwa, `base`는 `VITE_BASE` 환경변수, 기본 `/`), `tsconfig.json`, `eslint.config.js`, `index.html`
- `apps/pwa/public/` 매니페스트 아이콘(임시 단색 돌멩이 아이콘 SVG/PNG, 192·512)
- `apps/pwa/src/main.tsx`, `src/App.tsx`(라우터, 셸)
- `apps/pwa/src/theme/tokens.css` - art-direction.md의 팔레트·글꼴·간격 토큰, 밤 배경 변형
- `apps/pwa/src/data/publicData.ts` - fetch 클라이언트, 타입, 최근 성공 응답 localStorage 캐시
- `apps/pwa/src/data/types.ts` - 위 계약을 그대로 옮긴 타입
- `apps/pwa/src/data/nearestRegion.ts` - haversine, 가장 가까운 지역
- `apps/pwa/src/data/fixtures/*.json` - 스냅샷 샘플(제주·강화) 테스트용
- `apps/pwa/src/story/useStory.ts` - `../../story/chapters.json` 로드, 슬롯 치환(`{{슬롯}}` → 값 또는 fallback)
- `apps/pwa/src/screens/Ch1Onboarding.tsx` … `Ch7Return.tsx` - 7장 화면. 각 화면은 "원고 본문 + 데이터 카드" 구조
- `apps/pwa/src/screens/RegionPicker.tsx` - 위치 거부 시 지역 선택
- `apps/pwa/src/state/letters.ts` - 6장 "별에게 한 줄" localStorage 저장, 7장 모음
- `apps/pwa/src/**/__tests__/*.test.ts(x)` - 슬롯 치환, nearestRegion, 데이터 파싱, 화면 렌더(각 장 1개 이상)
- `apps/pwa/.team/member.md` - 핸드오프 노트

### Existing Files

- `apps/pwa/README.md` - 실행·빌드·환경변수 설명으로 보강
- `justfile` - 변경 없음(`pwa-check` 이미 등록)

## Phases

### Phase 1: 스캐폴드와 PWA 설정

- [ ] Vite + React + TS 프로젝트 생성, pnpm, eslint, vitest, `check` 스크립트
- [ ] vite-plugin-pwa: 매니페스트(이름·색·아이콘·세로 고정), 서비스 워커(앱 셸 precache, 스냅샷 JSON은 stale-while-revalidate)
- [ ] `tokens.css` 테마와 빈 셸(상단 제목, 하단 7장 이동)
- [ ] 테스트 1개 이상 통과, `pnpm run check` green

**Phase validation**: `just check` 통과(`pwa-check` 포함).

### Phase 2: 데이터 계층

- [ ] `types.ts`, `publicData.ts`(기본 URL·환경변수·타임아웃·localStorage 캐시·`degraded` 전파)
- [ ] `nearestRegion.ts` + Geolocation 훅(거부 시 null)
- [ ] 픽스처 2개 지역 + 파싱·거리·캐시 단위 테스트

**Phase validation**: 테스트 green, 실제 URL로 fetch가 되는지 리드가 `curl`로 1회 확인.

### Phase 3: 스토리 연결과 7개 화면

- [ ] `useStory.ts` 슬롯 치환 + 테스트(슬롯 없음·데이터 없음·정상)
- [ ] 1·2장 화면(온보딩, 오늘 밤 조건)
- [ ] 3·4장 화면(별 이야기 카드, 관측지 목록)
- [ ] 5·6장 화면(타이머·적색 필터, 편지 저장)
- [ ] 7장 화면 + 지역 선택 화면
- [ ] 데이터 상태·생성 시각 표기, 오프라인 배너(copy-deck 문구)

**Phase validation**: 각 화면 렌더 테스트 통과, `pnpm run check` green, 리드가 `vite preview`로 모바일 뷰포트 스크린샷 1회 점검.

### Phase 4: 설치·오프라인 점검과 문서

- [ ] Lighthouse PWA 체크리스트(매니페스트·SW·오프라인 응답) 수동 확인 기록
- [ ] `README.md`: 실행, 빌드, `VITE_BASE`, 데이터 출처·라이선스 표기
- [ ] 핸드오프 노트 최종

**Phase validation**: `just check`.

## Validation Commands

```sh
just check
```

## Notes (agent scratchpad)

- 브레인 메모: 배포(GitHub Pages 하위 경로 `/look-up/stars/` 또는 별도 Pages)는 `.github`를 건드리므로 064에서 별도 승인 후 진행한다.
- 지도는 의도적으로 뺐다. 4장은 "지역 카드 + 별 관측지 + 어둠 등급"으로 시작하고, 지도가 필요하면 063에서 Leaflet(OSM 타일)으로 검토한다.

## Amendments (post-build change history, append-only)

- 2026-12-25: 초안 작성(brain). 사용자 확인 대기: 스택(Vite+React), 지도 제외, 배포 경로.
