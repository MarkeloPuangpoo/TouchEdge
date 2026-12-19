#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
destination=${1:-.}
mkdir -p "$destination"
app="$destination/TouchEdge.app"
mkdir -p "$app/Contents/MacOS"
mkdir -p "$app/Contents/Resources/Fonts"
cp Info.plist "$app/Contents/Info.plist"
cp Resources/TouchEdge.icns "$app/Contents/Resources/"
cp Resources/Fonts/* "$app/Contents/Resources/Fonts/"
xcrun swiftc -O -target arm64-apple-macos26.0 \
    Gesture.swift Trackpad.swift TouchEdge.swift TouchEdgeMark.swift TouchEdgePanel.swift TouchEdgeApp.swift \
    -o "$app/Contents/MacOS/TouchEdge"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
