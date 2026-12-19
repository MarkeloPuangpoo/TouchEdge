#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

scratch=$(mktemp -d)
binary="$scratch/GestureTests"
trap 'if [[ -f "$binary" ]]; then unlink "$binary"; fi; rmdir "$scratch"' EXIT

xcrun swiftc Gesture.swift Tests/GestureTests.swift -o "$binary"
"$binary"
