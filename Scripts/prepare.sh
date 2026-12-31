#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .deps
fluid=.deps/FluidAudio
commit=7e73ea3099706a21cf06e478c4440d1e9cdd0830
if [[ ! -d "$fluid" ]]; then
    temp=$(mktemp -d .deps/setup.XXXXXX)
    trap 'rm -rf "$temp"' EXIT
    git clone --quiet --depth 1 --branch v0.18.8 --filter=blob:none --no-checkout \
        https://github.com/FluidInference/FluidAudio.git "$temp/FluidAudio"
    git -C "$temp/FluidAudio" sparse-checkout set --no-cone \
        '/LICENSE' '/ThirdPartyLicenses/' '/Sources/FluidAudio/' \
        '/Sources/FastClusterWrapper/' '/Sources/MachTaskSelfWrapper/' \
        '!*.wav' '!*.bin' '!*.mlmodel*' '!*.mp3'
    git -C "$temp/FluidAudio" checkout --quiet --detach "$commit"
    mv "$temp/FluidAudio" "$fluid"
fi
if [[ "$(git -C "$fluid" rev-parse HEAD)" != "$commit" ]]; then
    echo 'Unexpected FluidAudio revision. Move .deps/FluidAudio aside and build again.' >&2
    exit 1
fi
if ! cmp -s Scripts/FluidPackage.swift "$fluid/Package.swift"; then
    cp Scripts/FluidPackage.swift "$fluid/Package.swift"
fi

if [[ ${1:-} == --fluid-only ]]; then exit 0; fi

# The server runs locally. This archive contains the runtime, without weights.
runtime=llama-b10069
if [[ ! -x ".deps/$runtime/llama-server" ]]; then
    (
        stage=$(mktemp -d .deps/runtime.XXXXXX)
        trap 'rm -rf "$stage"' EXIT
        curl -q -fsSL --proto '=https' --proto-redir '=https' --retry 2 \
            "https://github.com/ggml-org/llama.cpp/releases/download/b10069/$runtime-bin-macos-arm64.tar.gz" \
            -o "$stage/runtime.tar.gz"
        echo "022469e0b22f4b84dcd0a323867d7f5a31dae21894931ee6a24a35abd2a60359  $stage/runtime.tar.gz" | shasum -a 256 -c -
        tar -xzf "$stage/runtime.tar.gz" -C "$stage"
        test -x "$stage/$runtime/llama-server"
        test ! -e ".deps/$runtime"
        mv "$stage/$runtime" .deps/
    )
fi
