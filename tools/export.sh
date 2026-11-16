#!/usr/bin/env bash
# 배포용 빌드를 만든다: 내보내기 → (리눅스 빌드로) 점검 → 플랫폼별 zip.
# 사용법: tools/export.sh [windows] [macos] [linux]     (인자가 없으면 셋 다)
# 결과:   builds/LastSignal-v<버전>-<플랫폼>.zip   ← itch.io 에 올리는 파일
# 필요:   Godot + export 템플릿 (없으면 tools/setup_godot.sh --with-templates 를 부른다)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
GODOT="${GODOT:-godot}"
VERSION="$(grep -E '^config/version=' project.godot | cut -d'"' -f2)"
GODOT_VERSION="$(tr -d '[:space:]' < tools/GODOT_VERSION)"
TEMPLATE_VERSION="${GODOT_VERSION/-/.}"
PLATFORMS=("$@")
[[ ${#PLATFORMS[@]} -eq 0 ]] && PLATFORMS=(windows macos linux)

case "$(uname -s)" in
	Darwin) TEMPLATE_DIR="$HOME/Library/Application Support/Godot/export_templates/${TEMPLATE_VERSION}" ;;
	*) TEMPLATE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${TEMPLATE_VERSION}" ;;
esac
if ! command -v "$GODOT" >/dev/null 2>&1 || [[ ! -f "$TEMPLATE_DIR/version.txt" ]]; then
	tools/setup_godot.sh --with-templates
fi

echo "== 임포트 =="
IMPORT_LOG="$(mktemp)"
"$GODOT" --headless --path . --import >"$IMPORT_LOG" 2>&1 || true
if grep -E "SCRIPT ERROR|Parse Error|Compile Error|Failed to load|Failed loading" "$IMPORT_LOG"; then
	echo "임포트 중 오류 발견" >&2
	exit 1
fi

# 타이틀 화면에 표시되는 커밋 해시. 내보낸 뒤 지운다.
git rev-parse --short HEAD > build_info.txt 2>/dev/null || echo "local" > build_info.txt
trap 'rm -f build_info.txt "$IMPORT_LOG"' EXIT

rm -rf builds/stage
mkdir -p builds/stage
"$GODOT" --headless -s tools/dump_licenses.gd 2>/dev/null | grep -v "^Godot Engine v" > builds/stage/LICENSES.txt
cp assets/fonts/Pretendard-LICENSE.txt builds/stage/Pretendard-LICENSE.txt
cp ASSETS_LICENSE.md builds/stage/ASSETS_LICENSE.txt
cp store/README_PLAYER.txt builds/stage/README.txt

export_one() {
	local platform="$1" preset="$2" target="$3"
	echo "== 내보내기: ${preset} =="
	rm -rf "export/${platform}"
	mkdir -p "export/${platform}"
	local log
	log="$(mktemp)"
	"$GODOT" --headless --path . --export-release "$preset" "export/${platform}/${target}" >"$log" 2>&1 || true
	if [[ ! -s "export/${platform}/${target}" ]] || grep -E "SCRIPT ERROR|Cannot export|export template" "$log"; then
		tail -20 "$log" >&2
		echo "내보내기 실패: ${preset}" >&2
		exit 1
	fi
	rm -f "$log"
}

package() {
	local platform="$1"
	local zip="builds/LastSignal-v${VERSION}-${platform}.zip"
	rm -f "$zip"
	(cd "export/${platform}" && zip -q -r "../../${zip}" .)
	(cd builds/stage && zip -q "../../${zip}" README.txt LICENSES.txt Pretendard-LICENSE.txt ASSETS_LICENSE.txt)
	echo "  → ${zip} ($(du -h "$zip" | cut -f1))"
}

for platform in "${PLATFORMS[@]}"; do
	case "$platform" in
		windows) export_one windows "Windows Desktop" "LastSignal.exe" ;;
		macos)
			export_one macos "macOS" "LastSignal.zip"
			# Godot 가 만든 zip(.app 꾸러미)을 풀어 안내 문서와 함께 다시 묶는다.
			(cd export/macos && unzip -q -o LastSignal.zip && rm LastSignal.zip)
			;;
		linux)
			export_one linux "Linux" "LastSignal.x86_64"
			chmod +x export/linux/LastSignal.x86_64
			;;
		*) echo "모르는 플랫폼: $platform (windows | macos | linux)" >&2; exit 1 ;;
	esac
done

# 점검: 리눅스에서 리눅스 빌드를 화면 없이 띄워 모든 스테이지·메뉴를 한 번씩 연다.
if [[ "$(uname -s)" == "Linux" && -x export/linux/LastSignal.x86_64 ]]; then
	echo "== 빌드 점검 (모든 씬 열기) =="
	SMOKE_LOG="$(mktemp)"
	SMOKE_HOME="$(mktemp -d)"
	if ! (cd export/linux && HOME="$SMOKE_HOME" XDG_DATA_HOME="$SMOKE_HOME/data" XDG_CONFIG_HOME="$SMOKE_HOME/config" \
			timeout 300 ./LastSignal.x86_64 --headless -- --smoke-test) >"$SMOKE_LOG" 2>&1 \
			|| ! grep -q "SMOKE TEST OK" "$SMOKE_LOG" || grep -E "SCRIPT ERROR|Failed loading" "$SMOKE_LOG"; then
		tail -30 "$SMOKE_LOG" >&2
		echo "빌드 점검 실패" >&2
		exit 1
	fi
	grep "SMOKE TEST OK" "$SMOKE_LOG"
	rm -rf "$SMOKE_LOG" "$SMOKE_HOME"
fi

echo "== 묶기 =="
for platform in "${PLATFORMS[@]}"; do
	package "$platform"
done
rm -rf builds/stage
echo "완료. itch.io 업로드: store/UPLOAD.md 참고"
