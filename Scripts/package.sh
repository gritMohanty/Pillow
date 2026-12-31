#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
command -v dmgbuild >/dev/null || { echo "Install dmgbuild 2.0.0 to make the disk image." >&2; exit 1; }
./test.sh
./DictationLab/check.sh

# Copy only the resources used by each app. Never package the build directories.
mkdir -p dist
stage=$(mktemp -d "$PWD/dist/stage.XXXXXX")
editor="$stage/Pillow.app"
lab="$stage/Pillow Dictation Lab.app"
package_app() {
    local src="$1/Contents" dest="$2/Contents" binary="$3"
    shift 3
    mkdir -p "$dest/MacOS" "$dest/Resources"
    cp -X "$src/Info.plist" "$dest/"
    cp -X "$src/MacOS/$binary" "$dest/MacOS/"
    strip -S "$dest/MacOS/$binary"
    ditto --noextattr --norsrc "$src/Resources/FluidAudio-notices" "$dest/Resources/FluidAudio-notices"
    for file in Pillow-license.txt FluidAudio-license.txt "$@"; do
        cp -X "$src/Resources/$file" "$dest/Resources/"
    done
}
package_app build.noindex/Pillow.app "$editor" Pillow Pillow.icns Guide.txt app.js check.js index.html style.css
package_app "DictationLab/dist/Pillow Dictation Lab.app" "$lab" Lab Lab.icns whisper-license.txt

# Include the server and its linked libraries, excluding unrelated upstream tools.
runtime="$editor/Contents/Resources/runtime"
mkdir -p "$runtime"
for file in LICENSE llama-server libllama-server-impl.dylib libllama-common.0.dylib libmtmd.0.dylib \
    libllama.0.dylib libggml{,-cpu,-blas,-metal,-rpc,-base}.0.dylib; do
    cp -XL ".deps/llama-b10069/$file" "$runtime/$file"
done
cp -X Scripts/Notices/LICENSE-* "$runtime/"
codesign --force --sign - "$editor"
codesign --force --sign - --entitlements DictationLab/Lab.entitlements "$lab"
for app in "$editor" "$lab"; do
    codesign --verify --deep --strict "$app"
done
"$runtime/llama-server" --version
"$editor/Contents/MacOS/Pillow" --smoke --notebook | grep '^PASS '
"$lab/Contents/MacOS/Lab" --check-lab

swift Scripts/Installer.swift "$stage"
dmgbuild -s Scripts/dmg.py -D "stage=$stage" Pillow "$stage/Pillow.dmg"
hdiutil verify "$stage/Pillow.dmg"
mv "$stage/Pillow.dmg" dist/Pillow.dmg
(cd dist && shasum -a 256 Pillow.dmg > SHA256SUMS.txt)
