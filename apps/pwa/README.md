# 위를 봐요 — PWA (스토리 + 별관측)

기존 Flutter 앱(`apps/flutter`)과 백엔드(`apps/backend`)는 그대로 두고, **동화 스토리와 별관측**만
살려 다시 만드는 PWA 레인입니다. 휴대폰 브라우저에서 설치 없이 쓰고, 데스크톱 웹에서도 같은 앱이 열립니다.

- 서사 원고: `story/` (spec 061)
- 앱: Vite + React + TypeScript + vite-plugin-pwa (spec 062)
- 데이터: 기존 `public-data` 브랜치 스냅샷을 읽기 전용으로 사용 (별빛 예보·밤 적합도·지역·별 관측지)

팀 정의: `factory/teams/pwa.yaml`. 검증: `just pwa-check` (package.json이 생기면 `just check`에 포함).
