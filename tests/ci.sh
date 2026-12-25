#!/usr/bin/env bash
# CI와 로컬에서 같은 검사를 돌린다. 사용: bash tests/ci.sh <godot 실행 파일>
set -uo pipefail
godot="${1:-godot}"
cd "$(dirname "$0")/.."
status=0

run() {
  local name="$1"; shift
  local log; log="$(mktemp)"
  echo "== $name"
  timeout 300 "$godot" --headless --path . "$@" >"$log" 2>&1
  local code=$?
  cat "$log"
  if [ $code -ne 0 ]; then echo "실패: $name (종료 코드 $code)"; status=1; fi
  if [ "$name" != "불러오기" ] && grep -qE '^(SCRIPT |USER )?ERROR' "$log"; then
    echo "실패: $name 실행 중 ERROR가 나옴"; status=1
  fi
  if [ "$name" = "불러오기" ] && grep -qE 'SCRIPT ERROR|Parse Error' "$log"; then
    echo "실패: 스크립트를 읽을 수 없음"; status=1
  fi
}

run "불러오기" --import
run "테스트" res://tests/run_tests.tscn
run "메인 씬" --quit-after 180
exit $status
