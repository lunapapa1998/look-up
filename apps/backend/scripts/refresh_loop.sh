#!/usr/bin/env bash
# 공공데이터를 1시간마다 새로 받아 public-data 브랜치에 올린다.
# GitHub이 예약 실행을 몇 시간씩 건너뛰므로, 한 번 시작되면 여러 회차를 스스로 돈다.
#
# usage: refresh_loop.sh <git remote url>
set -uo pipefail

remote=$1
rounds=${ROUNDS:-6}
interval=${INTERVAL_SECONDS:-3600}
backend=$(cd "$(dirname "$0")/.." && pwd)

# Runs as a plain command, never inside `if` or `&&`: that would disable set -e
# and could publish the result of a failed build.
refresh() (
  set -e
  work=$(mktemp -d)
  trap 'rm -rf "$work"' EXIT
  cd "$work"
  git init -q
  # Without the previous files an API outage would publish empty regions, so a
  # failed fetch skips the round.
  git fetch -q --depth 1 "$remote" public-data
  git archive FETCH_HEAD | tar x
  (cd "$backend" && uv run python scripts/build_snapshot.py "$work/v1")
  rm -rf .git
  git init -q -b public-data
  git add -A
  git -c user.name="github-actions[bot]" \
    -c user.email="41898282+github-actions[bot]@users.noreply.github.com" \
    commit -qm "data: $(date +'%Y-%m-%d %H:%M KST')"
  git push -qf "$remote" public-data
)

start=$(date +%s)
status=0
for ((round = 1; round <= rounds; round++)); do
  wait_for=$((start + (round - 1) * interval - $(date +%s)))
  if ((wait_for > 0)); then sleep "$wait_for"; fi
  echo "== $(date +'%m-%d %H:%M') ${round}/${rounds}회차"
  refresh
  status=$?
  if ((status == 75)); then # build_snapshot.py: this machine is blocked
    echo "blocked=true" >>"${GITHUB_OUTPUT:-/dev/null}"
    exit 0
  fi
  if ((status != 0)); then echo "::warning::${round}회차 실패, 직전 데이터를 유지합니다"; fi
  export SNAPSHOT_FORCE=false # only the first round may fetch everything
done
exit "$status"
