#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ $(uname -m) != arm64 ]]; then
    echo 'Pillow requires a native Apple Silicon terminal.' >&2
    exit 1
fi
./Scripts/prepare.sh
swift build -c release --scratch-path build.noindex/swift --product Pillow -j 5
app=build.noindex/Pillow.app
base="$app/Contents"
res="$base/Resources"
mkdir -p "$base/MacOS" "$res"
cp "$(swift build -c release --scratch-path build.noindex/swift --show-bin-path)/Pillow" "$base/MacOS/Pillow"
cp Info.plist "$base/"
cp LICENSE "$res/Pillow-license.txt"
cp .deps/FluidAudio/LICENSE "$res/FluidAudio-license.txt"
ditto .deps/FluidAudio/ThirdPartyLicenses "$res/FluidAudio-notices"
ditto .deps/llama-b10069 "$res/runtime"
cp GUIDE.md "$res/Guide.txt"
cat Web/{app,inline,chat,flow,literary,dictation}.js > "$res/app.js"
cp Tests/check.js Web/index.html Web/style.css "$res/"
if [[ ! -e "$res/Pillow.icns" || Scripts/icon.swift -nt "$res/Pillow.icns" ]]; then
    (cd build.noindex && swift ../Scripts/icon.swift && iconutil -c icns Pillow.iconset)
    cp build.noindex/Pillow.icns "$res/"
fi
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "Built $app"
