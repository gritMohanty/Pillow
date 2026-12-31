# Pillow Dictation Lab

Pillow Dictation Lab is a sandboxed companion app for Apple Silicon Macs running macOS 26 or later. [Download the disk image](https://github.com/gritMohanty/Pillow/releases/latest/download/Pillow.dmg), drag **Pillow Dictation Lab** into Applications and open it once. Try the [dialogue exercise](../docs/WORKSHOP.md#dictate-a-conversation) to set up a character’s name and speak a line into Pillow.

To build from source, run `./DictationLab/build.sh` from the repository root and open **DictationLab/dist/Pillow Dictation Lab.app**. Run the remaining commands in this guide from `DictationLab/`. The lab has no manuscript discovery, Gemma client or outgoing network entitlement.

![A guided reading with timed pauses](../docs/dictation-lab.png)

## Pillow dictation

Open **Pillow dictation** in the sidebar or choose **Writing → Dictation Settings…** in Pillow. **Save for Pillow** stores the vocabulary and controls locally in the lab container, under Library/Application Support/PillowVoice.json. Pillow reads the file at the start of each dictation and uses its own local Parakeet Ultra installation. You can quit the lab after saving.

Enter one term per line. Shared terms go first. A line such as [The Blue Gate] starts a list for the matching manuscript title. Matching ignores capitalization and outer spaces. Books with the same title use the same list. Use [] to resume the shared list. Include three or more letters for English hints. Bias favors spellings during recognition and can introduce false positives. It does not force replacements.

Pause time controls when a phrase enters the draft. More negative thresholds pick up softer sounds. Longer preview intervals cost less processing. Settings also control spoken formatting. Say “command new paragraph” or “command open quote” in one phrase. Say “literal command new paragraph” to keep the words.

These settings persist through Clear session. To remove your list, empty the vocabulary field and save. The Experiment glossary and sliders only affect comparisons. No comparison audio, transcripts or test names are imported into Pillow.

## Your first voice test

For a three-way comparison, [set up the local models](#setting-up-local-models) first. You can also select just one available engine in **Engines**.

**The Sea in the Balcony** is the default 1,000-word reading. Set aside 9–11 minutes for the take and about three times the take length for real-time replay. You can step away while the three engines run.

1. Confirm **3 of 3 selected**. Leave **Bias recognition** and **Voice commands** off. The glossary still counts name mentions. Leave **Gemma** at Unverified unless you know its state.
2. Click **Record take**, grant microphone access if prompted and wait for the red recording indicator. Read the story aloud at your natural pace. Skip the title, instructions, pronunciation guide and pause labels. Read the dialogue and repeated words as written.
3. Scroll at your own pace. At each shaded cue, click **Start timer** and stay quiet for 5, 10, 15, 30 and 60 seconds respectively. When **Continue reading** appears, pick up with the next line. Keep recording throughout.
4. At the end, click **Stop recording**. Check playback before comparing. Use **Edit reference** to match deviations from the script if needed. A modified reference disables the built-in opening checks. Click **Done** when finished.
5. Click **Run comparison**. After replay, keep the engine names hidden. Time the corrections on each pass and open **After pauses** to see which five-word openings need a closer listen. Matches ignore punctuation and case, and a mismatch can simply be a spelling difference. Check audio before labeling a phrase as lost.
6. Open **Scorecard** and **Reveal engines**. Compare correction minutes, missed phrases, names and word errors. Export metrics if you want to save the results. You can repeat the same take with **Bias recognition** on before clearing or quitting. Apple receives no hints.

## Other experiments

1. Open **Engines** to confirm all three selections. The lab automatically finds the provisioned Ultra folder and Turbo file inside its own sandbox on every launch. Unload and file picker overrides apply for the current session. Apple appears only for locales with a ready asset inventory. Verify en_IN if testing Indian English. The lab does not download missing assets.
2. In **Experiment**, choose Fiction, Dialogue, Pause recovery, Commands, Hindi & English or Free dictation. Start with Fiction, no name hints, commands off. Use original nonprivate text. An empty reference disables reference metrics.
3. **Record take** explicitly requests microphone access. Use **Stop recording** when done, or import a local file. Recording is separate from recognition. A new take replaces the previous audio. The lab caps takes at 75 minutes of mono 16 kHz Float32 audio, about 288 MB at the cap, plus temporary copies. For long sessions, monitor memory pressure. Audio playback uses the Mac's current output device.
4. Check the reference against the recording. Keep every fragment and repetition. For Commands the reference should be the desired formatted text. The prompt gives the spoken wording.
5. **Run comparison** replays the same samples through each selected engine in randomized order. Real time takes about one audio duration per engine, plus loading and backlog. Fast replay measures throughput without live latency. A failure is reported separately and never replaced with another recognizer.
6. In **Blind review**, use **Start timed edit**, correct only recognition mistakes and finish. The timer includes playback and thinking time until you finish. Check the original recognition, count missed phrases after pauses and log false commands. Preserve deliberate grammar. Rate 1 (poor) to 5 (excellent) if desired.
7. In **Scorecard**, compare correction minutes per 1,000 words first. Reveal engines after editing. Repeat the same take with hints on. Previous results remain in the run menu. **Export metrics** writes JSON with engine identities, numeric results, locale, OS, timing and settings. It excludes audio, paths, reference text, glossary entries and transcripts.
8. **Clear session** removes takes, results and custom text from the lab's active state. Quitting also ends the session. Imported files and exported reports remain wherever you put them. No session restoration is provided. Audio and text are held in ordinary process memory, subject to macOS memory management. The lab makes no secure-erasure guarantee.

## Setting up local models

The separate helpers in Setup are excluded from the app. A plain invocation of either helper never provisions anything. No model installation is part of the build or test suite. Only run provisioning when you intend to authorize those downloads. Choose a local directory outside synced storage for sensitive files.

- **Parakeet Ultra** uses [FluidInference's compiled Core ML export](https://huggingface.co/FluidInference/parakeet-ultra-coreml) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), derived from [Moondream](https://huggingface.co/moondream/parakeet-ultra) and [NVIDIA](https://huggingface.co/nvidia/parakeet-tdt-0.6b-v3). Select the directory containing Encoder, Decoder, JointDecisionv3 and Preprocessor .mlmodelc bundles and parakeet_vocab.json. File presence alone cannot prove model identity.
- **Whisper** uses the full [ggml-large-v3-turbo.bin](https://huggingface.co/ggerganov/whisper.cpp) file. The [Whisper weights](https://github.com/openai/whisper) use the MIT license. Use the same precision for comparable runs.
- **Apple** uses the system SpeechTranscriber. The lab checks both installedLocales and [AssetInventory](https://developer.apple.com/documentation/speech/assetinventory/status/installed). Only installed assets are used. The separate Apple helper requests the Indian English asset from macOS. The lab needs its own locale reservation, even when the standalone helper reports success. The reservation command below is specific to the lab.

From the DictationLab directory, these commands show the local manifest status without installing assets.

    python3 -B Setup/assets.py
    swift Setup/Apple.swift

The following optional commands explicitly request the models. They have no access to lab recordings. The first two download about 2.26 GB combined to .lab/models, using pinned revisions, lengths and content digests. Apple manages its own storage. In the file picker press Shift-Command-G to enter the full hidden directory path.

    python3 -B Setup/assets.py --fetch ultra
    python3 -B Setup/assets.py --fetch turbo
    swift Setup/Apple.swift --install-en-IN

After launching the built app once, reserve the installed locale from the signed app and place the verified models under the lab’s own Application Support. The copy command uses APFS cloning and skips an existing Models folder.

    "dist/Pillow Dictation Lab.app/Contents/MacOS/Lab" --check-lab --reserve-en-IN --apple-silence
    support="$HOME/Library/Containers/local.pillowresearch.DictationLab/Data/Library/Application Support"
    test -d "$support" && test ! -e "$support/Models" && /bin/cp -cR .lab/models "$support/Models"

Relaunch the lab. Alternatively, manually select .lab/models/ultra and .lab/models/turbo/ggml-large-v3-turbo.bin for one session. No model weights are bundled or redistributed. Use trusted files only.

## How to interpret the measurements

- The two local decoders reprocess a growing window every 500 ms during real-time replay. Windows end after 600 ms of estimated quiet or 13 seconds. Cuts retain every input frame. Short final inputs get zero padding to 500 ms. There is no overlapping acoustic context across cuts. Inspect forced cuts for missing or repeated words. This tests the lab's segmentation as well as model accuracy. Apple receives a continuous stream with native partial and final events. In fast replay Apple receives larger blocks. Fast speed excludes setup and scoring.
- Onset and pause estimates use 20 ms frames and a fixed RMS threshold of 0.004. Long pauses count when speech resumes after at least 900 ms. Ambient noise and whispers can skew them. First-text latency from voice subtracts estimated onset from the first displayed result. Final lag uses Apple's result end time or the last active frame in an external decoder window. Changed previews count revisions that are not simple extensions. Backlog is excess wall time after scheduled replay end.
- WER uses minimum word-level insertions, deletions and substitutions over reference words, case folded with punctuation removed except internal apostrophes. Formatted edits include case, marks and newlines. Punctuation edits compare mark sequences, so placement errors may require the formatted score. Exact sentences use a simple punctuation-based split and occurrence counts. Name recall counts case-sensitive token sequences, with extra occurrences reported separately. Verify placement and spelling manually.
- Timed corrections count final token differences from the displayed transcript, not keystrokes. Rates use corrected word count. Effective words per minute includes dictation duration and correction time. Manual ratings use weights of 40/25/10/10/10/5 percent for correction effort, voice, names, responsiveness, formatting and efficiency. The score requires all six ratings. Reject silent omissions and privacy failures independently.
- Commands require the spoken prefix “command”. Supported phrases are paragraph, new paragraph, new line, open quote, close quote, em dash, ellipsis, comma, full stop, question mark and semicolon. “Literal command comma” preserves the words “command comma”. Formatting is applied after recognition. No destructive voice command runs. Compare the original transcript to check false triggers.
- Lab CPU uses process CPU time divided by elapsed time. One busy core is 100%. The sampler checks footprint, CPU and thermal state approximately four times a second. Short peaks may be missed. RAM is the app's physical footprint, including the clip, UI and retained data. Apple may do work outside this process. System swap reflects the whole Mac. Resource sampling starts before model loading and ends before scoring. Model size uses selected files, not memory.
- Gemma status is a manual run label. Repeat with Gemma unloaded, idle and generating only in separately authorized conditions. Keep the input and prompt fixed. Never open private writing for this test. External throughput, GPU, ANE, power and typing lag are optional manual readings. Blank means unknown. Missing speech after pauses, voice preservation, hallucinations and interruptions require listening. No synthetic scores are presented as recognition results.

## Rebuild and verify

The first build requires Git, Swift 6.2+ with macOS 26+ SDK, Python 3.9+ for the optional assets helper, and internet access for build sources only. Run **./build.sh**. Its bootstrap pins [FluidAudio 0.18.8](https://github.com/FluidInference/FluidAudio/releases/tag/v0.18.8) and [whisper.cpp 1.9.6](https://github.com/ggml-org/whisper.cpp/releases/tag/v1.9.6), uses a checksum-verified CMake tool under .lab, and skips optional FluidAudio binaries, TTS, diarization and models. Existing prepared builds work offline.

Run **./check.sh** for the release build, native signing checks, scoring, pause preservation, audio conversion, missing-model handling, export sanity check and four UI renders using synthetic data. It uses no microphone, real recordings or weight downloads. The Apple recognition smoke test is separate and needs ready assets. To use it, launch the executable inside the app with --check-lab --apple-silence. Synthetic self-tests do not establish dictation accuracy.


## Model verification

The following checks exercise the packaged app's comparison and scorecard logic with the system Aman voice. They require the installed assets and ffmpeg. They generate a temporary synthetic AIFF under .lab, convert it to in-memory PCM and remove the synthetic file. They never activate the microphone. Each command checks two versions of an 11-word passage, one with natural timing and one with an extra pause.

    python3 -B Setup/verify.py
    python3 -B Setup/verify.py --paced

Add `--available` to either command to test only the ready engines. At least one must be installed. By default the checks require all three engines, Indian English for Apple, a shared clip, a valid scorecard and the full ordered letter sequence. Paced replay additionally requires multiple updates. The output separately reports exact lexical matches, spacing differences, word errors and anchor counts. A word join still counts against the original WER. A short synthetic fixture checks operation only. It does not predict an author's results.
