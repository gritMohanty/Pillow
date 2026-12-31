# Dependencies and model sources

This repository contains the app sources, scripts, tests and documentation. The build scripts fetch dependencies into ignored directories. The model downloads are separate and optional.

## Build dependencies

| Component | Use | Source and terms |
|---|---|---|
| FluidAudio 0.18.8 | Parakeet recognition in both apps | [Pinned source](https://github.com/FluidInference/FluidAudio/tree/7e73ea3099706a21cf06e478c4440d1e9cdd0830) · [Apache 2.0](https://github.com/FluidInference/FluidAudio/blob/v0.18.8/LICENSE) · [additional notices](https://github.com/FluidInference/FluidAudio/tree/v0.18.8/ThirdPartyLicenses) |
| llama.cpp b10069 | Local Ozan server in Pillow | [macOS arm64 release](https://github.com/ggml-org/llama.cpp/releases/tag/b10069) · [MIT](https://github.com/ggml-org/llama.cpp/blob/b10069/LICENSE) |
| whisper.cpp 1.9.6 | Whisper engine in Dictation Lab | [Pinned source](https://github.com/ggml-org/whisper.cpp/tree/96ec4d9823e9d0211944172da35f9f29134af990) · [MIT](https://github.com/ggml-org/whisper.cpp/blob/v1.9.6/LICENSE) |
| CMake 3.31.10 | Local build of whisper.cpp | [Build tool distribution](https://pypi.org/project/cmake/3.31.10/) · [CMake license](https://cmake.org/licensing/) |

Both apps use a subset of FluidAudio with a replacement Swift package manifest in [Scripts/FluidPackage.swift](Scripts/FluidPackage.swift) that omits optional binary targets. The app bundles include FluidAudio's license and third-party notices. The editor includes the llama.cpp runtime license and the lab includes the whisper.cpp license.

## Optional models and services

- [Ozan v1 12B GGUF](https://huggingface.co/arbazsiddiqui/Ozan-v1-12B-GGUF/tree/1fd4c2f76e4154656513ae5cd06d8f21a0b618ee) by arbazsiddiqui. Pillow expects the Q4_K_M file. See the model card for terms and provenance.
- [Parakeet Ultra for Core ML](https://huggingface.co/FluidInference/parakeet-ultra-coreml/tree/95eaa59a39d4394f047a4dc5cce480388a60d1b6) by FluidInference, converted from [Moondream Parakeet Ultra](https://huggingface.co/moondream/parakeet-ultra), based on [NVIDIA Parakeet TDT 0.6B v3](https://huggingface.co/nvidia/parakeet-tdt-0.6b-v3). The setup helper downloads unmodified files. See [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
- [Whisper large v3 turbo](https://huggingface.co/ggerganov/whisper.cpp/tree/5359861c739e955e79d9a303bcbc70fb988958b1) is a conversion of [OpenAI Whisper](https://github.com/openai/whisper). See the [Whisper license](https://github.com/openai/whisper/blob/main/LICENSE).
- Apple supplies its speech assets through macOS. Spotify playback requires a separate installation. Neither is distributed here.

## Packaged downloads

The Mac disk image contains the llama.cpp server and its required dynamic libraries. Its runtime folder includes the upstream license and the notices for [nlohmann/json](Scripts/Notices/LICENSE-jsonhpp) and [cpp-httplib](Scripts/Notices/LICENSE-httplib). The [dmgbuild](https://github.com/dmgbuild/dmgbuild) utility is only used to assemble the disk image.
