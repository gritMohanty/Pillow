# Pillow

**[Download Pillow for Mac](https://github.com/gritMohanty/Pillow/releases/latest/download/Pillow.dmg)** · [Release notes and checksum](https://github.com/gritMohanty/Pillow/releases/latest) · [Writing guide](GUIDE.md)

Pillow is a free, open-source writing app for **Apple Silicon Macs running macOS 26 or later**. Keep a journal, draft an essay, write poetry or organize a novel into chapters and scenes. Save ideas in a separate notebook and restore a sentence from an earlier draft without losing the rest of your edits.

Writing, autosave, scene history and plain-text export work offline without an account or a model. Dictation and editorial feedback use optional local models.

## Install on Mac

1. Open **Pillow.dmg** and drag **Pillow** to **Applications**. For custom dictation settings and speech tests, drag **Pillow Dictation Lab** there too.
2. Eject the disk image and open **Pillow** from Applications. You can start writing immediately.

**First launch** — This release is ad hoc signed and has no Apple notarization. macOS may block it. Only if you trust the download and have verified its source, follow [Apple’s instructions for opening an app from an unidentified developer](https://support.apple.com/en-us/102445). Never override a malware or damaged-app alert.

Start typing, press ⌘1 to organize scenes, or press ⌘2 for the notebook. Save a snapshot with ⌘S and compare it with the current draft using ⇧⌘D. See the [writing guide](GUIDE.md) for import, export, keyboard shortcuts and recovery.

![Scene history comparing two versions of a sample scene, with individual changes available to restore](docs/scene-history.png)

## Build from source (optional)

Use macOS 26 or later on Apple Silicon with Git and Swift 6.2 or later, including the macOS 26 SDK or newer. Install the Xcode command line tools with `xcode-select --install` if needed.

```sh
git clone https://github.com/gritMohanty/Pillow.git
cd Pillow
./build.sh
open build.noindex/Pillow.app
```

The first build fetches pinned dependencies and signs the app locally. It does not install model weights. Builds can run offline once the dependencies are cached. The app uses AppKit and WebKit, with no Node toolchain required.

## Optional local models

Read the [dependency and model notes](THIRD_PARTY.md) before downloading. No rebuild is needed. The Ozan setup works from any folder. For dictation, [download the source ZIP](https://github.com/gritMohanty/Pillow/archive/refs/heads/main.zip), unzip it and run the commands from the extracted Pillow folder, or use a Git checkout.

### Dictate into a scene

Pillow uses Parakeet Ultra. This setup needs Python 3.9 or later and downloads roughly 632 MB. The last command skips an existing model directory.

```sh
models="$HOME/Library/Application Support/Pillow/Models"
mkdir -p "$models"
python3 -B DictationLab/Setup/assets.py --fetch ultra &&
  test ! -e "$models/ParakeetUltra" &&
  cp -R DictationLab/.lab/models/ultra "$models/ParakeetUltra"
```

Press ⇧⌘I and allow microphone access. Wait for **Listening** before speaking. Press Escape to finish. The editor uses default settings until you save a configuration in Dictation Lab.

### Review a passage with Ozan

Download [ozan-dpo200-Q4_K_M.gguf](https://huggingface.co/arbazsiddiqui/Ozan-v1-12B-GGUF/resolve/1fd4c2f76e4154656513ae5cd06d8f21a0b618ee/ozan-dpo200-Q4_K_M.gguf) to your Downloads folder (about 7.5 GB). Verify and move it with these commands. An existing file will be left in place.

```sh
models="$HOME/Library/Application Support/Pillow/Models"
file="$HOME/Downloads/ozan-dpo200-Q4_K_M.gguf"
mkdir -p "$models"
echo "6e90fede4b51cf0805e2df4a140032baaa7262a3fd1bfd205a5492302c1e739e  $file" |
  shasum -a 256 -c - && mv -n "$file" "$models/"
```

Select a paragraph and press ⌘Return for a review, or ⌘J for chat. Ozan runs through llama.cpp over a local Unix socket. Live suggestions can load the model after a pause in typing. Manage them under **Ozan → Live Suggestions**. You decide which changes to apply.

## Pillow Dictation Lab

The optional companion app is included in the disk image. It lets you set vocabulary and pause timing for Pillow. You can also replay a single recording through Parakeet Ultra, Whisper Turbo and Apple SpeechAnalyzer, then compare corrections before revealing which engine wrote each transcript.

If building from source, run the following commands.

```sh
./DictationLab/build.sh
open "DictationLab/dist/Pillow Dictation Lab.app"
```

Launch the lab once so macOS can find it from **Writing → Dictation Settings** in Pillow. The lab has its own sandbox and model locations. See the [lab guide](DictationLab/README.md) for setup and a guided reading.

## Where your work lives

- Pillow saves manuscripts, notes, conversations and preferences as plain JSON in `~/Library/Application Support/Pillow/Library.json`. A source build uses the same library as any existing Pillow installation. Keep independent backups.
- Dictation audio stays in memory. Accepted phrases become part of the saved draft. The lab saves your vocabulary and settings separately. Its metrics exports exclude audio, transcripts and reference text.
- Setup scripts contact upstream hosts for dependencies or requested models. Spotify integration opens the separate Spotify app when you choose it.

## Development

Run `./test.sh` for the editor and `./DictationLab/check.sh` for the lab. Both use synthetic data and run without a microphone or model downloads. The editor check uses a temporary library. See [Contributing](CONTRIBUTING.md) for the source layout and additional checks.

## License

Pillow and Pillow Dictation Lab are released under the [MIT License](LICENSE). External software and models retain [their own terms](THIRD_PARTY.md).
