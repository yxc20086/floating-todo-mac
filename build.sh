#!/bin/bash
set -eu
cd "$(dirname "$0")"
DEST="${1:-$PWD/build}"
mkdir -p "$DEST"
TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT
NAME="浮笺"
if [ "${2:-}" = "test" ]; then NAME="浮笺测试"; fi
APP="$DEST/$NAME.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$TEMP_DIR/Fujian.iconset"
cp Info.plist "$APP/Contents/"
if [ "${2:-}" = "test" ]; then
    plutil -replace CFBundleName -string "$NAME" "$APP/Contents/Info.plist"
    plutil -replace CFBundleDisplayName -string "$NAME" "$APP/Contents/Info.plist"
    plutil -replace CFBundleIdentifier -string local.yxc.Fujian.Test "$APP/Contents/Info.plist"
fi
swiftc Sources/Art.swift Assets/main.swift -o "$TEMP_DIR/draw"
"$TEMP_DIR/draw" "$TEMP_DIR/Fujian.iconset"
iconutil -c icns "$TEMP_DIR/Fujian.iconset" -o "$APP/Contents/Resources/Fujian.icns"
swiftc -target "$(uname -m)-apple-macosx13.0" -O Sources/*.swift -o "$APP/Contents/MacOS/Fujian"
codesign --force --sign - --identifier "$(plutil -extract CFBundleIdentifier raw "$APP/Contents/Info.plist")" "$APP"
codesign --verify --strict "$APP"
echo "$APP"
