#!/usr/bin/env bash
# 헤드리스 검사: 임포트(스크립트 오류 검사) → GUT 테스트(단위 + 사격장 통합/스모크).
# 사용법: tools/run_tests.sh [GUT 옵션...]   예) tools/run_tests.sh -gtest=res://tests/unit/test_weapon.gd
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
GODOT="${GODOT:-godot}"

echo "== 임포트 =="
IMPORT_LOG="$(mktemp)"
trap 'rm -f "$IMPORT_LOG"' EXIT
"$GODOT" --headless --path . --import >"$IMPORT_LOG" 2>&1 || { cat "$IMPORT_LOG"; exit 1; }
# 임포트는 스크립트 오류가 있어도 0으로 끝나므로 로그를 직접 검사한다.
if grep -E "SCRIPT ERROR|Parse Error|Compile Error|Failed to load|Failed loading" "$IMPORT_LOG"; then
	echo "임포트 중 오류 발견" >&2
	exit 1
fi

echo "== 테스트 =="
"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd "$@"
