# 굴러가유 앱 골격: apps/flutter 복사·가지치기, 3탭 셸, 인트로 5장, 조류 전용 지도, 기록 폼 보강

> Lightweight plan-f3 spec. 061의 Phase 0(A안·팀 신설·표기) 승인 뒤에만 실행한다. 〈위를 봐요〉(`apps/flutter`)는 한 줄도 바꾸지 않는다.

## Metadata (append-only; do not delete prior lines)

- created: 2026-12-25
- modified: 2026-12-25 brain
- refs: specs/061-gulleogayu-concept-and-plan.md, specs/058-today-observation-journey-flutter.md, docs/design/README.md, apps/flutter/lib/screens/intro_screen.dart, apps/flutter/lib/screens/observation_map_screen.dart, apps/flutter/lib/screens/observation_form_screen.dart
- risk: high
- team: factory/teams/gulleogayu.yaml (신설 후), 단독 실행(병렬 금지)
- budget: claude lead 1 + member 6~8, codex verify 2(이중 검증), agy scout 1

## Purpose

〈굴러가유〉가 돌아가는 최소 앱을 만든다: 인트로 스토리 → 3탭(굴러가는 길·내가봣슈·새 친구들 자리) → 조류 전용 지도·종 상세 → 시민과학 필드를 갖춘 기록 폼·목록. 063~065가 올라탈 토대다.

## Problem

새 브랜드를 담을 앱이 없다. 〈위를 봐요〉를 그대로 쓰면 별·둘레길·여행·점수·낮밤 모드가 섞여 "콩이 새를 찾아 굴러간다"는 한 가지 이야기가 묻힌다.

## Solution

`apps/flutter`를 `apps/gulleogayu`로 복사한 뒤 새 탐조와 무관한 화면·API·모델·테스트를 제거하고, 셸·인트로·테마·기록 모델을 〈굴러가유〉 기준으로 바꾼다. 데이터는 기존 public-data 브랜치를 그대로 읽는다.

## 불변 조건

- 쓰기 범위는 `apps/gulleogayu/**`와 이 spec 파일뿐이다. `apps/flutter`, `apps/backend`, 워크플로, `public-data`는 읽기만 한다.
- 인트로 5장 카피와 고정 어휘는 **061 §1.2·§1.3 원문 그대로** 쓴다(줄바꿈·문장부호 포함). 어미 `~유/~슈`는 브랜드명·버튼·감탄에만.
- 새 패키지 추가 금지. 기존 의존성(`flutter_riverpod`, `flutter_map`, `latlong2`, `geolocator`, `shared_preferences`, `http`)만 쓴다.
- 종 출현 단정 금지. 스팟 시트 문구는 "최근 5년 이맘때 시민과학 데이터(GBIF) 기준 N종 기록".
- 외부 제출(eBird·국립생태원)은 UI에 "준비 중"으로만 표기한다. 전송 버튼을 만들지 않는다.
- 기록은 기기 저장만(로그인 없음). "공유" 버튼은 이 spec에 넣지 않는다(063).
- 원화가 없으므로 콩·새·깃발·인트로 그림은 **단색 도형 플레이스홀더**(`CustomPaint` 또는 `Container` 모양)로 만들고, 에셋 경로와 크기를 `lib/theme/art_assets.dart`에 상수로 모아 065에서 파일만 바꿔 끼울 수 있게 한다.
- 색은 061 §5 팔레트를 `lib/theme/bean_palette.dart` 토큰으로 정의하되, 글자는 먹선 `#2B2B2B` / 종이 `#F6F1E7` 조합만 쓴다(대비 약 13:1). 다른 색은 면·점·선에만.
- `MediaQuery.disableAnimations`가 true면 모든 장식 애니메이션을 건너뛴다.
- 기본 지역·좌표는 기존과 같이 강화(37.5921, 126.3984). 위치 권한이 없을 때 "강화 기준으로 보여드리고 있어요"를 숨기지 않는다.

## Relevant Files

### Existing Files (읽기만, 복사 원본)

- `apps/flutter/lib/screens/intro_screen.dart` - 레이아웃 틀(세로 안전영역, 480 최대 폭, 하단 버튼) 재사용.
- `apps/flutter/lib/screens/observation_map_screen.dart`, `lib/widgets/observation_spot_sheet.dart`, `lib/widgets/observation_marker.dart`, `lib/widgets/spot_detail/bird_spot_detail.dart`, `lib/widgets/spot_detail/species_detail.dart`, `lib/utils/bird_scatter.dart`, `lib/utils/observation_spot_filter.dart` - 조류 레이어만 남긴다.
- `apps/flutter/lib/api/snapshot_client.dart`, `observation_map_api.dart`, `species_api.dart`, `regions_api.dart`, `ecolog_api.dart`, `lib/config.dart` - 유지(별·조석·둘레길·여행 경로는 삭제).
- `apps/flutter/lib/screens/observation_form_screen.dart`, `diary_list_screen.dart`, `lib/models/observation.dart`, `lib/state/providers.dart` - 기록 폼·목록·기기 저장. 필드 보강 대상.
- `apps/flutter/lib/widgets/region_picker.dart`, `lib/services/location_service.dart` - 유지.

### New Files (apps/gulleogayu 안)

- `lib/main.dart` - 앱 이름 '굴러가유', 테마, 인트로 게이트 → 셸.
- `lib/screens/story_intro_screen.dart` - 5장 페이지뷰(스와이프·점 표시·건너뛰기), 마지막 장에 「굴러가유」 버튼. 첫 실행만 자동, 설정의 '이야기 다시 보기'로 재진입.
- `lib/screens/app_shell.dart` - 3탭(굴러가는 길 / 내가봣슈 / 새 친구들) + 플로팅 「내가 봣슈!」.
- `lib/screens/rolling_map_screen.dart` - 조류 전용 지도. 콩 아바타 마커(내 위치), 조류 스팟 핀, 시트(스팟 → 종 상세), 지역 선택, '내 위치'.
- `lib/screens/sightings_list_screen.dart`, `lib/screens/sighting_form_screen.dart` - 내가봣슈 목록·폼.
- `lib/screens/bird_friends_placeholder_screen.dart` - "새 친구들은 곧 찾아와요" 빈 상태(064에서 교체).
- `lib/screens/about_screen.dart` - 이야기 다시 보기, 데이터 출처(GBIF·위키백과·OSM), 개인정보(기기 저장), 라이선스.
- `lib/models/sighting.dart` - 기록 모델(아래 §필드). 기존 `Observation` 대체. `speciesType`은 제거(새뿐).
- `lib/api/sightings_store.dart` - `shared_preferences` 저장소(기존 `LocalEcologApi` 승계, 키 `gulleogayu.sightings.v1`).
- `lib/theme/bean_palette.dart`, `lib/theme/app_theme.dart`, `lib/theme/art_assets.dart` - 토큰·테마·플레이스홀더 아트 상수.
- `lib/widgets/bean_avatar.dart` - 콩 아바타(도형 플레이스홀더, 포즈 enum 4종).
- `lib/widgets/common/source_note.dart` - "시민과학 데이터(GBIF) · 최근 5년 이맘때" 출처 표기 공용 위젯.
- `test/**` - 아래 Phase별 테스트.
- `README.md` - 실행·빌드 방법, 〈위를 봐요〉와의 관계.

### 기록(Sighting) 필드

| 필드 | 타입 | 필수 | 비고 |
|---|---|---|---|
| id | String(uuid 형식 문자열) | ✓ | `DateTime.now().microsecondsSinceEpoch` 기반 생성 가능 |
| speciesKo / speciesSci | String / String? | ✓ / – | 스팟 topSpecies에서 미리 채우기 가능 |
| uncertain | bool | ✓(기본 false) | "종이 확실하지 않아요" |
| count | int? | – | 1 이상 |
| observedAt | DateTime | ✓ | 기본 지금 |
| lat / lng / placeName | double / double / String? | ✓ / ✓ / – | 폼 열 때 지도 중심 또는 선택 스팟 |
| note | String? | – | |
| photoPath | String? | – | 이 spec에서는 경로 문자열만(촬영·선택은 후속, 패키지 금지) |
| createdAt | DateTime | ✓ | |

## Phases

### Phase 1: 복사와 가지치기

- [ ] `apps/flutter` → `apps/gulleogayu` 복사(`build/`, `.dart_tool/`, `.team/` 제외). `pubspec.yaml` name `gulleogayu`, description "콩이 새 친구를 찾아 굴러가는 탐조 기록".
- [ ] 삭제: 별·조석·둘레길·여행·적합도·낮밤 모드 관련 화면/위젯/API/모델/유틸/테스트(`starlight*`, `tide*`, `trails*`, `trips*`, `suitability*`, `moon.dart`, `night_sky_*`, `tonight_sky_*`, `course_*`, `heritage_*`, `star_spot_detail.dart`, `trail_spot_detail.dart`, `mode_*`, `scene_transition.dart`, `journey_*`, `badges_screen.dart`, 데모 샘플 중 조류 외).
- [ ] `snapshot_client.dart` 경로표를 `/api/regions`, `/api/observation-map`, `/api/species`만 남김. 별·노포·둘레길 스팟(`kind != 'bird'`)은 API 응답에서 걸러낸다.
- [ ] Android 패키지명·iOS 번들·웹 `index.html` 제목을 굴러가유로(값은 lead가 제안, Notes에 기록).
- [ ] `flutter analyze` 0 경고, 남은 테스트 전부 통과.

**Phase validation**: `just gulleogayu-check` 통과(사용자 Mac).

### Phase 2: 테마·셸·인트로

- [ ] `bean_palette.dart`·`app_theme.dart`(종이 바탕, 먹선 글자, 둥근 모서리 16, 그림자 없음, Pretendard 유지).
- [ ] `story_intro_screen.dart` 5장(061 §1.2 원문), 건너뛰기, 「굴러가유」, `introSeen` 저장.
- [ ] `app_shell.dart` 3탭 + 플로팅 「내가 봣슈!」(탭 index Riverpod 상태 유지).
- [ ] `about_screen.dart`(이야기 다시 보기·출처·개인정보).
- [ ] 테스트: 인트로 5장 카피 원문 일치(문자열 비교), 첫 실행/재실행 게이트, 탭 전환, 애니메이션 끄기 시 페이지 전환 즉시.

**Phase validation**: `just gulleogayu-check` 통과.

### Phase 3: 조류 전용 지도

- [ ] `rolling_map_screen.dart`: 조류 핀·산포·시트·종 상세(위키)·지역 선택·'내 위치' 유지, 레이어 칩·SQM 필터·노포·둘레길 제거.
- [ ] 콩 아바타 마커(`bean_avatar.dart`, 내 위치 또는 기본 좌표). 위치 없음 배너 문구 "강화 기준으로 보여드리고 있어요 · 위치 켜기".
- [ ] 스팟 시트 상단에 `source_note.dart`, 문구 "최근 5년 이맘때 시민과학 데이터(GBIF) 기준 N종 기록".
- [ ] 종 상세·스팟 시트의 「내가 봣슈!」 → 종·좌표 미리 채운 폼.
- [ ] 테스트: 조류 외 스팟 필터링, 아바타 마커 존재, 시트 문구, 미리 채우기 전달.

**Phase validation**: `just gulleogayu-check` 통과.

### Phase 4: 내가봣슈 기록

- [ ] `sighting.dart`, `sightings_store.dart`(목록·추가·수정·삭제, JSON 직렬화, 손상 데이터는 건너뛰고 로그).
- [ ] `sighting_form_screen.dart`: §필드 전부, "종이 확실하지 않아요" 체크, 개체수 스테퍼, 일시 선택, 위치 표시(지도 중심/스팟), 저장 시 SnackBar "내가 봣슈! 기록했어요".
- [ ] `sightings_list_screen.dart`: 최신순 카드(종·개체수·날짜·장소), 빈 상태 "아직 만난 새가 없어요. 굴러가유.", 외부 제출 안내 "eBird·국립생태원 제출은 준비 중이에요".
- [ ] 테스트: 저장소 round-trip, 필수 필드 검증, 미리 채우기, 빈 상태 문구.

**Phase validation**: `just gulleogayu-check` 통과 + 사용자 Mac/웹 육안 확인(인트로 → 지도 → 기록 → 목록).

## Validation Commands

```sh
just gulleogayu-check
```

## Notes (agent scratchpad)

- `just gulleogayu-check`·팀 YAML은 061 Phase 0 승인 뒤 두뇌가 직접 추가한다. 그 전에는 이 spec을 실행하지 않는다.
- 이 클라우드 세션에는 Flutter SDK가 없다. 세션 내 3계층으로 진행할 경우 lead는 handoff note에 검증 명령을 적고, 최종 analyze/test는 사용자 Mac에서 돈다.
- 063(깃발 비행·굴러온 길·공유 카드), 064(새 친구들 도감), 065(원화 교체)는 이 골격 위에 얹는다.

## Amendments (post-build change history, append-only)

- 2026-12-25: 신설(설계 단계, 미실행).
