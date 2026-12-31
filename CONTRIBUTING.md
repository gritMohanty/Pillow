# Contributing to Pillow

Use a small, reproducible example with invented text. Keep real drafts, audio, library files, vocabulary, model weights and signing credentials out of commits, logs, screenshots and issue reports.

## Source layout

- `Sources/Pillow/` contains the AppKit shell, persistence, local model process and dictation. `Web/` contains the editor interface. The build concatenates its scripts in the order in `build.sh`.
- `DictationLab/Sources/` contains the SwiftUI lab, scoring routines and native speech bridge. Keep both copies of `PillowVoice.swift` identical when changing the settings format.
- `Scripts/prepare.sh` prepares the shared FluidAudio source and the editor runtime. `DictationLab/prepare.sh` builds whisper.cpp. Use the build scripts before opening the packages in an IDE.

## Before a pull request

Run the applicable checks in a logged-in macOS desktop session from the repository root.

```sh
./test.sh
./DictationLab/check.sh
```

The first command tests notebook editing, history, undo and persistence. The second checks scoring, pause handling, audio conversion, signing, missing models, metrics export and four UI renders. It also needs Python 3.9 or later.

With Ozan installed, use `./test.sh --editor` for chat and review, `./test.sh --literary` for literary tools or `./test.sh --model` for the longer regression suite. For speech integration tests, see [model verification](DictationLab/README.md#model-verification).

Describe the user-visible change, your macOS and Swift versions, and the checks you ran. Flag any change to stored library data, network access, microphone use or model requirements.

## Packaging a Mac download

Use a clean checkout for a release. With Python 3.11 or later, create a virtual environment and install the disk image builder.

```sh
python3 -m venv .deps/dmg-tools
.deps/dmg-tools/bin/python -m pip install dmgbuild==2.0.0
PATH="$PWD/.deps/dmg-tools/bin:$PATH" ./Scripts/package.sh
```

The script builds and tests both apps, stages selected files, removes debug information, signs locally, tests the staged apps and creates a read-only disk image. Only `dist/Pillow.dmg` and `dist/SHA256SUMS.txt` are release assets. Inspect the mounted disk image and scan the release contents and Git history for secrets before publishing. This process provides no Apple Developer ID signature or notarization.
