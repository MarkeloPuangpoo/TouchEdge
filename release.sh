#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

if [[ $# -lt 2 || $# -gt 3 ]]; then
    echo 'Usage: ./release.sh "Developer ID Application: Name (TEAMID)" keychain-profile [output-dir]' >&2
    exit 2
fi

identity=$1
profile=$2
destination=${3:-build/releases}
if [[ "$identity" != "Developer ID Application: "* || -z "$profile" ]]; then
    echo 'Supply a Developer ID Application identity and a notarytool Keychain profile name.' >&2
    exit 2
fi

identities=$(security find-identity -v -p codesigning)
if ! grep -Fq "\"$identity\"" <<< "$identities"; then
    echo 'The requested Developer ID Application identity and its private key are required in Keychain.' >&2
    exit 1
fi
xcrun --find notarytool >/dev/null
xcrun --find stapler >/dev/null

version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
archive="$destination/TouchEdge-$version-macOS-arm64.zip"
if [[ -e "$archive" ]]; then
    echo "Release ZIP already exists: $archive" >&2
    exit 1
fi

mkdir -p "$destination"
staging=$(mktemp -d "$destination/.touchedge-release.XXXXXX")
trap 'rm -r "$staging"' EXIT

./test.sh
./build.sh "$staging"
app="$staging/TouchEdge.app"

codesign --force --options runtime --timestamp --sign "$identity" "$app"
codesign --verify --strict --verbose=2 "$app"

submission="$staging/submission.zip"
result="$staging/notary-result.json"
ditto -c -k --sequesterRsrc --keepParent "$app" "$submission"
xcrun notarytool submit "$submission" --keychain-profile "$profile" \
    --wait --timeout 30m --output-format json | tee "$result"
submission_id=$(plutil -extract id raw "$result")
status=$(plutil -extract status raw "$result")
if [[ "$status" != Accepted ]]; then
    echo "Notarization status: $status ($submission_id)" >&2
    if [[ "$status" == Invalid || "$status" == Rejected ]]; then
        xcrun notarytool log "$submission_id" --keychain-profile "$profile" >&2
    fi
    exit 1
fi

xcrun stapler staple "$app"
ditto -c -k --sequesterRsrc --keepParent "$app" "$staging/release.zip"
ditto -x -k "$staging/release.zip" "$staging/unpacked"
unpacked_app="$staging/unpacked/TouchEdge.app"
codesign --verify --strict --verbose=2 "$unpacked_app"
xcrun stapler validate "$unpacked_app"
syspolicy_check distribution "$unpacked_app"

# The staging and output paths share a volume. Publish the ZIP locally without overwriting another build.
ln "$staging/release.zip" "$archive"
printf 'Release ZIP: %s\nNotarization submission: %s\n' "$archive" "$submission_id"
