#!/usr/bin/env bash
# 가상 디스플레이(xvfb)에서 씬을 렌더링해 artifacts/ 에 스크린샷을 남긴다.
# 사용법: tools/screenshot.sh <씬 경로> <출력 png> [screenshot.gd 옵션...]
#   예) tools/screenshot.sh res://scenes/stages/shooting_range/shooting_range.tscn artifacts/range.png --hold=aim
# 기본은 OpenGL 호환 렌더러(빠름). 안개·SSAO 등 Forward+ 전용 효과를 보려면 RENDERER=vulkan 으로 실행한다
# (소프트웨어 Vulkan 인 lavapipe 필요: apt-get install -y mesa-vulkan-drivers. 느리지만 실제 렌더러와 같은 결과).
# 최종 확인은 로컬에서.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
GODOT="${GODOT:-godot}"
RENDERER="${RENDERER:-opengl3}"
RUN=()
if [[ "$(uname -s)" == "Linux" && -z "${DISPLAY:-}" ]]; then
	RUN=(xvfb-run -a -s "-screen 0 1920x1080x24")
fi
if [[ "$RENDERER" == "vulkan" && -f /usr/share/vulkan/icd.d/lvp_icd.json ]]; then
	export VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json
fi
"${RUN[@]}" "$GODOT" --path . --rendering-driver "$RENDERER" --resolution 1920x1080 --fixed-fps 60 -s tools/screenshot.gd -- "$@"
