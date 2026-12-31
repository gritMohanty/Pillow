#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
../Scripts/prepare.sh --fluid-only
mkdir -p .lab
cd .lab
sources() {
  local name="$1" repo="$2" tag="$3" commit="$4"
  shift 4
  if ! test -e "$name/.git"; then
    git clone -q --depth 1 --filter=blob:none --no-checkout --branch "$tag" "https://github.com/$repo.git" "$name"
  fi
  test "$(git -C "$name" rev-parse HEAD)" = "$commit"
  git -C "$name" sparse-checkout set --no-cone "$@"
  git -C "$name" checkout -q --detach "$commit"
}
sources whisper ggml-org/whisper.cpp v1.9.6 96ec4d9823e9d0211944172da35f9f29134af990 '/LICENSE' '/CMakeLists.txt' '/cmake/' '/src/' '/include/' '/ggml/' '/bindings/' '!*.bin'
cmake="$PWD/tools/cmake/data/bin/cmake"
if ! test -x "$cmake"; then
  curl -q --proto '=https' --proto-redir '=https' -fLsS --retry 2 'https://files.pythonhosted.org/packages/99/3b/6ed408a99709808df4014bead522e075f0e8d1100e6d886eb5bc30fee04e/cmake-3.31.10-py3-none-macosx_10_10_universal2.whl' -o cmake.whl
  echo "ad697643a00d9ba85179590a383c4f7401169b55ebf4b8b2938daf28c6bdeb6d  cmake.whl" | shasum -a 256 -c -
  unzip -qo cmake.whl 'cmake/data/*' -d tools
fi
"$cmake" -S whisper -B native -DCMAKE_BUILD_TYPE=Release \
  "-DCMAKE_C_FLAGS=-ffile-prefix-map=$PWD=." "-DCMAKE_CXX_FLAGS=-ffile-prefix-map=$PWD=." \
  -DBUILD_SHARED_LIBS=OFF -DWHISPER_BUILD_TESTS=OFF -DWHISPER_BUILD_EXAMPLES=OFF -DWHISPER_BUILD_SERVER=OFF -DGGML_METAL_EMBED_LIBRARY=ON -DGGML_CCACHE=OFF -DCMAKE_OSX_DEPLOYMENT_TARGET=26.0
"$cmake" --build native --parallel 5 --target whisper
