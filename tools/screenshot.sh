#!/usr/bin/env bash
# 가상 디스플레이(xvfb)에서 씬을 렌더링해 artifacts/ 에 스크린샷을 남긴다.
# 사용법: tools/screenshot.sh <씬 경로> <출력 png> [screenshot.gd 옵션...]
#   예) tools/screenshot.sh res://scenes/stages/shooting_range/shooting_range.tscn artifacts/range.png --hold=aim
# 소프트웨어 렌더러(OpenGL 호환)라 실제 Forward+ 화면과 조명·후처리가 조금 다르다. 최종 확인은 로컬에서.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
GODOT="${GODOT:-godot}"
RUN=()
if [[ "$(uname -s)" == "Linux" && -z "${DISPLAY:-}" ]]; then
	RUN=(xvfb-run -a -s "-screen 0 1920x1080x24")
fi
"${RUN[@]}" "$GODOT" --path . --rendering-driver opengl3 --resolution 1920x1080 --fixed-fps 60 -s tools/screenshot.gd -- "$@"
