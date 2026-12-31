# Pillow

**[Download Pillow for Mac](https://github.com/gritMohanty/Pillow/releases/latest/download/Pillow.dmg)** · [Release notes and checksum](https://github.com/gritMohanty/Pillow/releases/latest) · [Try a sample draft](docs/WORKSHOP.md) · [Writing guide](GUIDE.md)

Pillow is a free, open-source writing app for **Apple Silicon Macs running macOS 26 or later**. Start with a line you overheard, a journal entry or a half-finished novel. Keep the loose pieces in a notebook, move scenes around and bring back a sentence you cut three drafts ago.

Writing, autosave, scene history, read-aloud and plain-text export work offline without an account or a model. Dictation and editorial feedback use optional local models.

![The Ferry Home in Pillow’s Paper theme, with four scenes across two chapters and a status dot beside each scene](docs/outline.png)

## Install on Mac

1. Open **Pillow.dmg** and drag **Pillow** to **Applications**. For custom dictation settings and speech tests, drag **Pillow Dictation Lab** there too.
2. Eject the disk image and open **Pillow** from Applications. You can start writing immediately.

**First launch** — This release is ad hoc signed and has no Apple notarization. macOS may block it. Only if you trust the download and have verified its source, follow [Apple’s instructions for opening an app from an unidentified developer](https://support.apple.com/en-us/102445). Never override a malware or damaged-app alert.

Start typing, press ⌘1 to organize scenes, or press ⌘2 for the notebook. Save a snapshot with ⌘S and compare it with the current draft using ⇧⌘D. See the [writing guide](GUIDE.md) for import, export, keyboard shortcuts and recovery.

## What would you like to write?

| Start with | Try this in Pillow |
| --- | --- |
| [A story with two possible openings](docs/WORKSHOP.md#try-two-openings) | Give each scene a status, name a checkpoint and restore one passage from the earlier version. |
| [An essay with facts to check](docs/WORKSHOP.md#finish-the-essay-first) | Leave a `TK` where the date belongs. Collect every missing detail in Loose Ends when the draft is done. |
| [Three poems that share a line](docs/WORKSHOP.md#listen-for-a-refrain) | Write in Night mode, hide the controls and use Echo Finder to compare the refrains. |
| [A memory triggered by a sound](docs/WORKSHOP.md#turn-a-journal-entry-into-a-scene) | Hear a paragraph read aloud, then audition different words for the sound that takes you back. |
| [A scene with a secret](docs/WORKSHOP.md#stop-before-the-reveal) | Ask the local model what a reader might suspect before you reveal the answer. |
| [Dialogue you want to speak](docs/WORKSHOP.md#dictate-a-conversation) | Give the recognizer your characters’ names and dictate a line with quotation marks. |

[**Open the illustrated workshop →**](docs/WORKSHOP.md) Four sample drafts and six exercises you can try on your own Mac.

## From a stray line to a finished scene

| A notebook beside the draft | A history for each scene |
| --- | --- |
| [![Manuscript notes, scene notes and saved fragments](docs/notebook.png)](docs/notebook.png) | [![Scene history showing individual changes and named checkpoints](docs/scene-history.png)](docs/scene-history.png) |
| **⌘2** saves your place while you collect questions and fragments. Insert a saved line at the cursor when you find a home for it. Notes stay out of exports and Ozan’s reading context. | **⌘S** takes a snapshot. **⇧⌘D** shows what changed. Preview a single restoration, name a version worth keeping or lock a finished scene. |

| Room to write | A way back into the draft |
| --- | --- |
| [![A poem in Night theme with the controls hidden](docs/poem.png)](docs/poem.png) | [![Echo Finder links a refrain to three poems and a repeated phrase to two](docs/refrain.png)](docs/refrain.png) |
| Choose **View → Appearance** for White, Paper or Night. **⇧⌘F** hides the controls and pauses new live checks. Press Escape to return. | **Writing → Echo finder → Find phrases** links repeated runs of three or more words to their scenes. Read each occurrence in context before cutting a repetition. |

## Get a second reading on your Mac

With [Ozan installed](#review-a-passage-with-ozan), press **⌘J** and choose a selection, scene, chapter or manuscript. Try asking which detail makes the reader wait. In this scene, the boy takes his time draining a shoe before he answers Leela.

![Ask Ozan alongside Low tide, discussing how the action between a question and its answer affects the scene](docs/conversation.png)

- **Reader’s perspective** stops at the cursor or selection end. See what the model understood, suspected, felt and found unclear at that point.
- **Find the Right Word** shows alternatives in the sentence and explains what each might change. Select a phrase and press **⇧⌘J**.
- **Memory** keeps directions for all writing or one manuscript. **Literary fingerprint** lets you turn selected passages into editable voice preferences. No model training is involved.
- **Quiet Mode** lets you choose when suggestions arrive. Save them for the end of a writing session with **⇧⌘L**, then use **⇧⌘U** to review edited paragraphs before quitting.

You choose which edits to apply. [See the examples and prompts](docs/WORKSHOP.md#stop-before-the-reveal) or [explore all the writing tools](GUIDE.md).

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

![The guided reading in Dictation Lab with replay controls and an engine selector](docs/dictation-lab.png)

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

## Build from source (optional)

Use macOS 26 or later on Apple Silicon with Git and Swift 6.2 or later, including the macOS 26 SDK or newer. Install the Xcode command line tools with `xcode-select --install` if needed.

```sh
git clone https://github.com/gritMohanty/Pillow.git
cd Pillow
./build.sh
open build.noindex/Pillow.app
```

The first build fetches pinned dependencies and signs the app locally. It does not install model weights. Builds can run offline once the dependencies are cached. The app uses AppKit and WebKit, with no Node toolchain required.

## Development

Run `./test.sh` for the editor and `./DictationLab/check.sh` for the lab. Both use synthetic data and run without a microphone or model downloads. The editor check uses a temporary library. See [Contributing](CONTRIBUTING.md) for the source layout and additional checks.

## License

Pillow and Pillow Dictation Lab are released under the [MIT License](LICENSE). External software and models retain [their own terms](THIRD_PARTY.md).
