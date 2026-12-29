#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release "$@"
bin="$(swift build -c release --show-bin-path "$@")"
mkdir -p dist
stage="$(mktemp -d "$PWD/.build/kvpn.XXXXXX")"
app="$stage/KVPN Bar.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" .build/AppIcon.iconset
swift scripts/icon.swift .build/AppIcon.iconset
iconutil -c icns .build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
cp Resources/Info.plist "$app/Contents/"
for name in KVPNBar kvpnctl; do
    install -m 755 "$bin/$name" "$app/Contents/MacOS/$name"
    codesign --force --sign - "$app/Contents/MacOS/$name"
done
for action in Connect Attach Manual; do
    install -m 755 Resources/Connect.command "$app/Contents/Resources/$action.command"
done
if [[ -n "${KVPN_BACKEND_DIR:-}" ]]; then
    dest="$app/Contents/Resources/kaist-openconnect"
    mkdir -p "$dest"
    install -m 755 "$KVPN_BACKEND_DIR/run" "$dest/run"
    install -m 644 "$KVPN_BACKEND_DIR"/{kvpn,kvpn_macos.py,LICENSE} "$dest/"
fi
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
if [[ -e "dist/KVPN Bar.app" ]]; then mv "dist/KVPN Bar.app" "$stage/previous.app"; fi
mv "$app" dist/
if [[ -e "$stage/previous.app" ]]; then rm -rf "$stage/previous.app"; fi
rmdir "$stage"
