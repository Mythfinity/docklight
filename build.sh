#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
app="$tmp/Docklight.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$tmp/Docklight.iconset"
cp Info.plist "$app/Contents/"
export MACOSX_DEPLOYMENT_TARGET=14.0
swiftc -O Dock.swift Controller.swift Preview.swift Panel.swift App.swift -o "$app/Contents/MacOS/Docklight"
swift Icon.swift "$tmp/master.png"
for dim in 16 32 128 256 512; do
    base="$tmp/Docklight.iconset/icon_${dim}x${dim}"
    sips -Z "$dim" "$tmp/master.png" --out "$base.png" >/dev/null
    sips -Z "$((dim*2))" "$tmp/master.png" --out "$base@2x.png" >/dev/null
done
iconutil -c icns "$tmp/Docklight.iconset" -o "$app/Contents/Resources/Docklight.icns"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
mkdir -p build
ditto "$app" build/Docklight.app
codesign --verify --strict build/Docklight.app
echo "Built $PWD/build/Docklight.app"
