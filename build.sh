#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
destination=${1:-.}
mkdir -p "$destination"
app="$destination/TouchEdge.app"
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/Info.plist"
xcrun swiftc -O -target arm64-apple-macos26.0 Gesture.swift Trackpad.swift TouchEdge.swift -o "$app/Contents/MacOS/TouchEdge"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
