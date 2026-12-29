#!/bin/bash
# Standalone build for users who already installed kaist-openconnect.
set -euo pipefail
cd "$(dirname "$0")/.."
app="$HOME/Applications/KVPN Bar.app"
original="$HOME/.local/share/kaist-openconnect/kvpn"
cli="$app/Contents/MacOS/kvpnctl"
prefix="$(brew --prefix)"
legacy="$prefix/bin/kvpn"
link="$prefix/bin/kvpn-bar"
if [[ "${1:-}" == --restore ]]; then
    if [[ -L "$legacy" && "$(readlink "$legacy")" == "$cli" && -x "$original" ]]; then
        ln -s "$original" "$legacy.kvpnbar.$$"
        /bin/mv -fh "$legacy.kvpnbar.$$" "$legacy"
        echo "기존 kvpn 명령을 복원했습니다."
    fi
    exit
fi
if [[ -e "$link" || -L "$link" ]]; then
    [[ -L "$link" && "$(readlink "$link")" == "$cli" ]] || {
        echo "다른 kvpn-bar가 설치되어 있습니다. 기존 설치 방법으로 업데이트하세요." >&2
        exit 1
    }
fi
test -x "$original" || { echo "기존 kaist-openconnect가 필요합니다." >&2; exit 1; }
if [[ -e "$app" ]]; then
    [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist")" == local.kvpnbar.desktop ]] || exit 1
    if pgrep -x KVPNBar >/dev/null; then echo "메뉴바에서 KVPN Bar 앱을 종료한 후 설치하세요." >&2; exit 1; fi
fi
command -v tmux >/dev/null
command -v openconnect >/dev/null
codesign --verify --deep --strict "dist/KVPN Bar.app"
mkdir -p "$HOME/Applications"
stage="$(mktemp -d "$HOME/Applications/.kvpnbar.XXXXXX")"
ditto "dist/KVPN Bar.app" "$stage/KVPN Bar.app"
codesign --verify --deep --strict "$stage/KVPN Bar.app"
if [[ -e "$app" ]]; then mv "$app" "$stage/previous.app"; fi
if ! mv "$stage/KVPN Bar.app" "$app"; then
    if [[ -e "$stage/previous.app" ]]; then mv "$stage/previous.app" "$app"; fi
    exit 1
fi
if [[ -d "$stage/previous.app" ]]; then
    echo "이전 버전 백업: $stage/previous.app"
else
    rmdir "$stage"
fi
if [[ ! -L "$link" ]]; then ln -s "$cli" "$link"; fi
echo "설치 완료: $app"
open "$app" --args "$@"
