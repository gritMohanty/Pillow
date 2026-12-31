#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ ! -f .lab/native/src/libwhisper.a ]]; then
    ./prepare.sh
else
    ../Scripts/prepare.sh --fluid-only
fi
swift build --product Lab -c release -j 5
app="${LAB_APP:-dist/Pillow Dictation Lab.app}"
base="$app/Contents"
mkdir -p "$base/MacOS" "$base/Resources" .lab/Lab.iconset
cp "$(swift build -c release --show-bin-path)/Lab" "$base/MacOS/Lab"
cp Info.plist "$base/"
cp ../LICENSE "$base/Resources/Pillow-license.txt"
ditto ../.deps/FluidAudio/ThirdPartyLicenses "$base/Resources/FluidAudio-notices"
cp ../.deps/FluidAudio/LICENSE "$base/Resources/FluidAudio-license.txt"
cp .lab/whisper/LICENSE "$base/Resources/whisper-license.txt"
if ! test -f "$base/Resources/Lab.icns" || test Icon.swift -nt "$base/Resources/Lab.icns"; then
    swift Icon.swift
    iconutil -c icns -o "$base/Resources/Lab.icns" .lab/Lab.iconset
fi
codesign --force --sign - --entitlements Lab.entitlements "$app"
codesign --verify --strict --deep "$app"
printf 'Built %s/%s\n' "$PWD" "$app"
