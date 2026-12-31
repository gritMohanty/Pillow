# Pillow 1.3

[Try six illustrated writing exercises](docs/WORKSHOP.md) · [Install Pillow](README.md#install-on-mac) · [Set up local models](README.md#optional-local-models)

[Dictation](#dictation) · [Literary tools](#literary-tools) · [Writing](#writing) · [At the desk](#at-the-desk) · [Live suggestions](#live-suggestions) · [Working with Ozan](#working-with-ozan) · [Saving](#saving)

Open Pillow.app. Start typing in Untitled or use ⌘O to import a copy. Import reads UTF-8 text and Markdown, RTF and PDFs with a text layer. It creates one plain-text scene. Proofread PDF extraction and split at the cursor where needed. Formatting and images are not retained.

## Dictation

Dictation requires the separate Parakeet Ultra model. Ozan features require the Ozan model. See the repository README for setup. You can write, save and export without either model.

Place the cursor in a scene without selecting text. Click the microphone beside Music or press ⇧⌘I. Allow microphone access when prompted and wait for Listening. Provisional words appear below the draft. Pauses insert phrases and leave the microphone on. Long continuous speech also inserts in short sections. Press ⇧⌘I or Escape to finish. Switching apps or minimizing stops capture. Review sentence boundaries, especially during uninterrupted speech.

Typing, moving the cursor or switching scenes can interrupt insertion. Any held phrase appears below the editor for Insert here or Discard. Use ⌘Z to undo an insertion or Versions for the scene before dictation. Confirmed words use normal manuscript autosave and backups. The microphone runs only for dictation. Audio stays in memory. Recognition has no network fallback. Ozan does not rewrite dictation. To request help, select text and use Ask Ozan.

Writing → Dictation Settings… opens Pillow Dictation Lab. Save for Pillow applies to the next start. Lab does not need to stay open. The default pause is 0.8 seconds, voice threshold −48 dB and preview interval 0.6 seconds. Bias starts enabled at 4.5 with an empty list. Add shared names one per line, then a title in brackets such as [The Blue Gate] and names for that manuscript. [] resumes the shared list. Matching happens inside Pillow. macOS may request permission to read the lab’s settings.

Spoken formatting starts enabled. Say “command” followed in the same phrase by new paragraph, new line, open quote, close quote, comma, full stop, question mark, exclamation mark, em dash, colon, semicolon or ellipsis. “Literal command new paragraph” writes the words instead.

## Literary tools

Open Writing or search with ⌘K. All four tools are optional. Close a reading to stop it. Nothing writes into the draft.

- Literary fingerprint works per manuscript. Select writing before opening it or paste samples, then give feedback. Draft preferences with Ozan or write your own. Only Save and use enables the editable preferences for suggestions, reviews and manuscript conversations. Save disabled suspends them. Forget removes the profile and samples from the active library. Samples are copies, separate from the draft. Old backups may retain them. No model training.
- Continuity keeper groups original passages by people, relationships, places, time and facts. Possible conflicts are pairs to check, never decisions. Click a source to select it.
- Echo finder compares runs of three or more words regardless of case or punctuation. Repeated lines and recurring openings may be refrains. Trace imagery with Ozan looks for less literal connections.
- Reader’s perspective reads up to the cursor or selection end, using at most the last 9,000 characters across active scenes. It sees no later scenes, notes, preferences or conversations.

Continuity and imagery use short sections and carry up to ten source passages forward. Ozan may miss or misclassify links. Readings are temporary.

## Writing

Pillow remembers your place in each scene and marks the last playlist you opened in Music (⇧⌘M). Playback remains yours to start.

- Select a phrase and use ⇧⌘J for local alternatives in context. Choose one precise word, literary, restrained, sensory or voice-matched options. Literary suggestions focus on cadence, concrete detail and the existing voice. Options appear as they are ready. Use a suggestion immediately or wait for the others. Reopening the same selection can reuse the last completed result in memory. Close the lookup to cancel it. Compare the gain and trade-off in context. Use replaces only your selection. ⌘Z undoes the edit and removes its decision from Memory. Redo restores both.
- ⌘R reads from the cursor or reads the selection. Press again to pause or resume. ⇧⌘R stops. The speed control restarts the current sentence. Editing stops speech.
- ⇧⌘B opens the stylebook. Disable a preference to suspend its influence. Deleting an override reveals the underlying history. Open Memory to remove individual decisions or change your directions.
- Type TK on its own. ⇧⌘T lists loose ends. Resolve hides a marker from the list and leaves the text in exports. Use Show resolved to reopen it.
- Save with ⌘S. ⇧⌘D compares a snapshot with the current scene. Preview a word or passage before restoring it. ∅ marks an empty side of a change. Large rewrites can be grouped. ⌘Z undoes the restoration.
- ⇧⌘L sets review timing. In session mode use ⇧⌘U to review edited paragraphs in this manuscript since opening Pillow or completing the last session review. Unreviewed ranges are kept only while Pillow is open. Review shows coverage and proposals. Accept opens the affected scene for ⌘Z. Writing → Check Current Passage still checks just the nearby text. ⌘Return still opens manual review.

## At the desk

- ⌘K opens commands. You can rename the manuscript under Manage manuscript. Appearance includes white, paper and night.
- ⌘1 shows chapters and scenes. Use the dots beside an item to rename, move or archive it. Click the manuscript name in the sidebar to switch books. Use ⌘N for a scene, ⇧⌘N for a chapter, or Edit → Split Scene at Cursor.
- ⌘2 opens the private Notebook. Choose manuscript notes, notes for any scene, or a fragment. Everything autosaves locally. New fragment keeps an unfinished thought until you choose Keep fragment. Insert at cursor copies a saved fragment into your manuscript. Escape or ⌘2 returns to your place. Notebook pages stay outside exports and Ozan’s draft context. Use ⌘F to find text or TK markers. Browse all matches in groups of 100.
- ⇧⌘F hides controls. Escape returns. Use ⌃⌘F separately for macOS full screen.
- Click the bottom count for words added and removed. These are positive and negative word-count deltas per input event, not a count of keystrokes. Replacing words with the same number adds zero. Book count includes active scenes.
- ⇧⌘M opens music. Pin a Spotify playlist with Share → Copy playlist link. Choosing it opens the playlist in Spotify, where you can press Play. Transport controls can prompt for macOS Automation permission. Spotify is separate and optional.

## Live suggestions

Pillow checks the nearby passage automatically after a pause of about two seconds. The first check loads Ozan. The dot in the footer fills while it reads. Click it or choose Ozan → Live Suggestions to retry, turn off a category, or turn off background checks. Zen hides marks and suspends new checks. If a check is already running, its result is discarded. Long scenes are checked in windows of roughly 1,600 characters. Use Review for a full chapter or manuscript.

- Red waves flag grammar, spelling and punctuation.
- Aqua suggests a single word for a phrase, including gestures, movements and sounds.
- Yellow marks a sentence whose rhythm or clarity could improve.
- Violet dashes mark possible accidental repetition.

Right-click a marked phrase or put the cursor on it and press Option-Return. Accept or use My wording to edit only that span. Pillow takes a snapshot first. Dismiss once hides the mark temporarily. Reject is a local example. Rejecting the same change twice in a row suppresses it for this book. Always keep silences the exact wording for this book or all your writing. Teach Ozan saves an explicit instruction. Memory lets you inspect and forget examples, directions and protected phrases. Forgetting a decision will not undo an edit.

Pillow keeps the last 100 decisions per book and draws on up to eight recent and relevant examples for each check. No weights change. Suggestions may be incomplete or mistaken. Deliberate repetition and dialect are yours to judge.

## Working with Ozan

- Select a passage and type “Check” in Ask Ozan for a corrected example and brief explanation. For short proofreads with a matching source, use Apply change or expand Why this edit. Your draft stays unchanged until you accept. Review offers edits you can accept individually. Use the three dots beside Context to unload Ozan or clear the chat.
- ⌘J opens Ask Ozan. Choose General for an independent question. Other scopes include the draft and your directions. Questions and replies are saved with this book. Only the latest four turns in the same context, up to 2,400 characters, are carried into a follow-up.
- Select text, press ⌘Return, choose a review style and click Review with Ozan. Use Show before accepting. A suggestion must match the actual draft. Changing the underlying scene requires a fresh review. No edits are applied automatically.
- Use Memory to set directions across all writing or in one book. Recent and relevant decisions guide that book. Forget removes an example from active memory. No fine-tuning.
- Long drafts are read in sections of up to 7,200 characters with brief rolling notes. This can miss connections. Check the coverage message and verify all claims. General questions do not search the internet.
- Ozan starts on demand over a private Unix socket. Stop or unload from the panel. You can ask again immediately. Ozan reloads locally after Stop. It unloads after ten idle minutes or on quit.

## Saving

Autosave writes to ~/Library/Application Support/Pillow/Library.json. Use Pillow → Open Local Library Folder to find it. It is plain local data, including conversations and preferences. The Backups folder keeps up to 15 earlier copies. ⌘S takes a snapshot of the current scene. File → Scene History or ⇧⌘D shows scene status, snapshots and changes against the current draft. Set a status yourself or leave it unmarked. Locked makes scene text read-only until you choose Unlock. Other scenes can be inspected without leaving your place. Open a scene to restore a version. Name a checkpoint to keep it outside the 30 most recent rolling snapshots. Pre-update snapshots are retained. Old backups can retain prior text. Keep independent backups. To recover, quit first, preserve the current Library.json and put a copy of the selected backup in its place with the same name.

⇧⌘E exports the manuscript with chapter headings and scene breaks as plain text.
