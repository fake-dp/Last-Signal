#!/usr/bin/env bash
# Godot 바이너리(필요 시 export 템플릿) 설치 스크립트. 리눅스 x86_64 / macOS 지원.
# 사용법: tools/setup_godot.sh [--with-templates]
# 버전은 tools/GODOT_VERSION 한 곳에서만 관리한다.
# 설치 위치: $GODOT_INSTALL_DIR (기본 ~/.local/share/godot-bin), 실행 링크: $GODOT_BIN_DIR/godot (기본 /usr/local/bin 또는 ~/.local/bin)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="$(tr -d '[:space:]' < "$SCRIPT_DIR/GODOT_VERSION")"
BASE_URL="https://github.com/godotengine/godot-builds/releases/download/${VERSION}"
INSTALL_DIR="${GODOT_INSTALL_DIR:-$HOME/.local/share/godot-bin}/${VERSION}"
WITH_TEMPLATES=0
[[ "${1:-}" == "--with-templates" ]] && WITH_TEMPLATES=1

if [[ -n "${GODOT_BIN_DIR:-}" ]]; then
	BIN_DIR="$GODOT_BIN_DIR"
elif [[ -w /usr/local/bin ]]; then
	BIN_DIR="/usr/local/bin"
else
	BIN_DIR="$HOME/.local/bin"
fi

case "$(uname -s)" in
	Linux)
		ARCHIVE="Godot_v${VERSION}_linux.x86_64.zip"
		BINARY_REL="Godot_v${VERSION}_linux.x86_64"
		;;
	Darwin)
		ARCHIVE="Godot_v${VERSION}_macos.universal.zip"
		BINARY_REL="Godot.app/Contents/MacOS/Godot"
		;;
	*)
		echo "지원하지 않는 OS: $(uname -s)" >&2
		exit 1
		;;
esac

sha512() {
	if command -v sha512sum >/dev/null 2>&1; then sha512sum "$1" | cut -d' ' -f1; else shasum -a 512 "$1" | cut -d' ' -f1; fi
}

# 내려받은 파일을 공식 SHA512-SUMS.txt와 대조한다.
download_verified() {
	local name="$1" dest="$2" expected actual
	echo "다운로드: ${name}"
	curl -fsSL --retry 4 --retry-delay 2 -o "$dest" "${BASE_URL}/${name}"
	expected="$(grep " ${name}\$" "$TMP_DIR/SHA512-SUMS.txt" | cut -d' ' -f1)"
	actual="$(sha512 "$dest")"
	if [[ -z "$expected" || "$expected" != "$actual" ]]; then
		echo "체크섬 불일치: ${name}" >&2
		exit 1
	fi
}

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
curl -fsSL --retry 4 --retry-delay 2 -o "$TMP_DIR/SHA512-SUMS.txt" "${BASE_URL}/SHA512-SUMS.txt"

if [[ ! -x "$INSTALL_DIR/$BINARY_REL" ]]; then
	download_verified "$ARCHIVE" "$TMP_DIR/godot.zip"
	mkdir -p "$INSTALL_DIR"
	unzip -q -o "$TMP_DIR/godot.zip" -d "$INSTALL_DIR"
	chmod +x "$INSTALL_DIR/$BINARY_REL"
fi
mkdir -p "$BIN_DIR"
ln -sf "$INSTALL_DIR/$BINARY_REL" "$BIN_DIR/godot"

if [[ "$WITH_TEMPLATES" -eq 1 ]]; then
	# 템플릿 폴더 이름은 "4.7.2.stable" 형식.
	TEMPLATE_VERSION="${VERSION/-/.}"
	case "$(uname -s)" in
		Linux) TEMPLATE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${TEMPLATE_VERSION}" ;;
		Darwin) TEMPLATE_DIR="$HOME/Library/Application Support/Godot/export_templates/${TEMPLATE_VERSION}" ;;
	esac
	if [[ ! -f "$TEMPLATE_DIR/version.txt" ]]; then
		TPZ="Godot_v${VERSION}_export_templates.tpz"
		download_verified "$TPZ" "$TMP_DIR/templates.tpz"
		unzip -q -o "$TMP_DIR/templates.tpz" -d "$TMP_DIR/tpl"
		mkdir -p "$TEMPLATE_DIR"
		mv "$TMP_DIR/tpl/templates/"* "$TEMPLATE_DIR/"
	fi
	echo "export 템플릿: $TEMPLATE_DIR"
fi

echo "설치 완료: $("$BIN_DIR/godot" --version) ($BIN_DIR/godot)"
case ":$PATH:" in
	*":$BIN_DIR:"*) ;;
	*) echo "PATH에 $BIN_DIR 를 추가하세요." ;;
esac
