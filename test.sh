#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

scratch=$(mktemp -d)
gesture_tests="$scratch/GestureTests"
panel_tests="$scratch/PanelTests"
trap 'for binary in "$gesture_tests" "$panel_tests"; do
    if [[ -f "$binary" ]]; then unlink "$binary"; fi
done
rmdir "$scratch"' EXIT

xcrun swiftc Gesture.swift Tests/GestureTests.swift -o "$gesture_tests"
"$gesture_tests"

xcrun swiftc Gesture.swift Trackpad.swift TouchEdge.swift TouchEdgeMark.swift TouchEdgePanel.swift Tests/PanelTests.swift -o "$panel_tests"
"$panel_tests" "$@"
