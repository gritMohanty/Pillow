# Six ways to write with Pillow

[Download Pillow for Mac](https://github.com/gritMohanty/Pillow/releases/latest/download/Pillow.dmg) · [Installation](../README.md#install-on-mac) · [Full writing guide](../GUIDE.md)

Pick a draft below or use your own. The first four exercises work without model downloads. The last two use optional on-device models. The screenshots show invented drafts in Pillow 1.3. Ozan’s responses are examples from a local run and yours may differ.

| Exercise | Sample draft | What you’ll try |
| --- | --- | --- |
| [Try two openings](#try-two-openings) | [The Ferry Home](examples/The%20Ferry%20Home.txt) | Move a scene, save a checkpoint and bring back one phrase |
| [Finish the essay first](#finish-the-essay-first) | [The Rialto](examples/The%20Rialto.txt) | Turn gaps in your research into a checklist |
| [Listen for a refrain](#listen-for-a-refrain) | [The Night Shift](examples/The%20Night%20Shift.txt) | Decide which repetitions earn their place |
| [Turn a journal entry into a scene](#turn-a-journal-entry-into-a-scene) | [Small Hours](examples/Small%20Hours.txt) | Listen for the moment a memory begins |
| [Stop before the reveal](#stop-before-the-reveal) | [The Ferry Home](examples/The%20Ferry%20Home.txt) | Get a reading that stops at your cursor |
| [Dictate a conversation](#dictate-a-conversation) | [The Ferry Home](examples/The%20Ferry%20Home.txt) | Speak dialogue and give a character’s name to the recognizer |

**Open a sample.** Follow its link, choose **Download raw file** on GitHub and press **⌘O** in Pillow to import a copy. Each file opens as one scene. To make the scenes shown below, put the cursor before a new section and choose **Edit → Split Scene at Cursor**. Press **⌘1** and use the dots beside a scene to rename it.

## Try two openings

> By the time Leela reached the jetty, the river had given back the steps.

What happens if you meet the boy before you see the river?

1. In *The Ferry Home*, split before “The ferryman knew”, “It was addressed” and “On the way back”. Name the four scenes *Low tide*, *The crossing*, *The letter* and *After the rain*.
2. Open *Low tide*. Press **⇧⌘D**, choose **Name checkpoint** and call it *River first*. A named checkpoint survives the rolling limit of 30 snapshots.
3. Move the paragraph about the boy to the top. In the next paragraph, change “had given back the steps” to “had receded”. Read both paragraphs aloud with **⌘R**.
4. Open **⇧⌘D** again and select *River first*. Choose **Preview restore** beside the change you want. Check the highlighted span before choosing **Restore passage**. If rearranging paragraphs grouped the changes together, cancel and copy just the phrase you want from the comparison.

![Scene history compares “receded” with “given back the steps” and shows the changes individually](scene-history.png)

In **Scene history**, flag a scene as **Needs revisit** while you decide. The status dot appears in the outline. **Locked** keeps a finished scene read-only while its notes stay editable.

**Try a bigger change.** In **⌘1**, drag *After the rain* above *Low tide*. Now the reader sees six steps before learning there were seven. Does the opening feel like a mystery? Move the scene back when you’re done. A snapshot saves one scene’s text, so it won’t reverse a change in scene order.

### Keep a line for later

Press **⌘2**. Write the question “When should we see the handwriting?” in **Manuscript notes**. Leave the exact position of the envelope in the scene notes for *The crossing*. Notebook pages stay out of the manuscript export and Ozan’s draft context.

![The notebook holds separate questions about the whole book and each scene](notebook.png)

Choose **New fragment**, type “The boatman waits until the last cup has been washed.” and click **Keep fragment**. Return to the draft, place the cursor on a new line, reopen the notebook and select the fragment. **Insert at cursor** copies it into the scene. The saved fragment remains available if you undo the insertion.

![A saved fragment with Insert at cursor available](fragments.png)

## Finish the essay first

In *The Rialto*, the opening year, ticket price and final film are still missing. Split before “A ticket” and “The last film” if you want a separate scene for each question.

Write a paragraph about the first time you sat in a cinema. Leave a standalone **TK** wherever a missing fact threatens to stop you. Try writing the next sentence immediately.

![Loose Ends collects the opening year, ticket price and final film from three scenes](essay.png)

Press **⇧⌘T** to collect the gaps. Choose **Go to marker** and replace each TK with a verified fact, or rewrite the sentence so it no longer needs one. For instance, “My grandmother kept her first balcony ticket in a tin of buttons” gives the reader something to picture even if the price is lost.

**Before sharing**, use **⌘F** to search for `TK`. **Resolve** hides a marker from the open list but leaves the letters in the draft. **⇧⌘E** exports plain text with chapter headings and scene breaks. Check the exported copy for placeholder headings too.

## Listen for a refrain

In *The Night Shift*, split at the second and third occurrences of “Leave the light on.” Name the scenes *Platform one*, *The kitchen* and *First train*.

Choose **View → Appearance → Night** and press **⇧⌘F** for Zen. Write a fourth stanza that opens with the same line. This time, let it be a warning.

![The first poem in Night mode with the outline and controls hidden](poem.png)

Press **Escape**, then **⌘K** and search for **Echo finder**. Choose **Find phrases**. It compares runs of at least three words across active scenes, ignoring case and punctuation. Click a scene link to jump to that occurrence.

![Echo Finder distinguishes three openings of “Leave the light on” from two uses of “the last train home” in the original sample](refrain.png)

In the original sample, “Leave the light on” opens three poems. “The last train home” appears twice. Try dropping only the second train reference. Read the collection again and decide which repetition you miss. **Trace imagery with Ozan** is a separate, optional way to look for related images that use different words.

## Turn a journal entry into a scene

In *Small Hours*, a sound on the path takes the narrator back to childhood. Select the first paragraph and press **⌘R**. Listen again with all three paragraphs selected. Press **⌘R** to pause or resume, or **⇧⌘R** to stop.

![Read Aloud paused on the first sentence of a journal entry, with playback speed controls](aloud.png)

Save a snapshot with **⌘S**. Cut the last sentence and listen again. Without the neighbour, where does the reader think the narrator is standing? Put back only enough of the present day to make that clear.

**Optional with [Ozan](../README.md#review-a-passage-with-ozan).** Select “the sound of dry leaves” within the first sentence and press **⇧⌘J**. Choose **More sensory**. Read the entire sentence with each alternative before you click **Use**.

![Find the Right Word shows rustling, crackling and whisper in the same sentence](sensory.png)

“A rustling” is shorter, but the reader loses the dry leaves. If those leaves are what brought back the memory, keep them. **⌘Z** undoes an accepted word choice and removes that decision from Memory.

## Stop before the reveal

Requires [Ozan](../README.md#review-a-passage-with-ozan). In *The Ferry Home*, put the cursor immediately after “Eventually,” he said. Choose **Writing → Reader’s perspective → Read with Ozan**.

![Reader’s perspective separates what the model understands, suspects, feels and finds unclear at the end of Low tide](reader.png)

This reading uses up to the last 9,000 characters through the cursor or selection end, including preceding active scenes. Later text, notes, preferences and conversations stay out. Move the cursor past the paragraph about the ticket and run it again. What changed from a hunch into a fact?

For a focused follow-up, open *Low tide* as a separate scene or select only its text. Press **⌘J**, check **Context** and choose **Scene** or **Selection** accordingly. Ordinary chat can see the whole scope you choose, even past the cursor.

> Which detail makes us wait for the answer? Quote the line and tell me briefly what would change if I cut it.

![Ask Ozan considers the delay while the boy lets water run out of his shoe](conversation.png)

In this run, Ozan paraphrased the line and interpreted the boy’s pause as indifference. Read the actual sentence again. Could he simply be busy? Keep the interpretation that fits your story.

### Give the editor a brief

Open **Ozan → Memory**. Under **All writing**, try “Keep Indian English and intentional fragments.” Under **Only The Ferry Home**, try “Stay close to Leela. Let the river mark the passage of time.”

![Memory separates general writing directions from instructions for The Ferry Home](memory.png)

- **Literary fingerprint** lets you add a passage you like, describe what to preserve and edit the resulting preferences. Choose **Save and use** to enable them for this manuscript.
- **Continuity keeper** links passages about people, relationships, places and time. Compare both source passages before treating a possible conflict as an error.
- **Quiet Mode** lets you choose **When I finish the session**. Press **⇧⌘U** before quitting to review paragraphs edited during this session. You can accept individual suggestions or leave the draft alone.

## Dictate a conversation

Requires [Parakeet Ultra in Pillow](../README.md#dictate-into-a-scene). Dictation Lab is optional for custom vocabulary. Open it once, then choose **Writing → Dictation Settings** in Pillow.

Add one term per line. In this example, *Rialto* is shared. The names below the bracketed title apply to manuscripts named *The Ferry Home*. Use `[]` to return to shared words.

```text
Rialto
[The Ferry Home]
Leela
Mahanadi
Cuttack
```

![Pillow Dictation Lab showing a shared word, manuscript vocabulary, pause timing and spoken formatting](voice-settings.png)

Click **Save for Pillow**. Place the cursor on an empty line in the scene, press **⇧⌘I** and wait for **Listening**. With spoken formatting on, say the following in one phrase.

> Command open quote Leela command comma wait command full stop command close quote

Aim for **“Leela, wait.”** Pause for insertion, then press **Escape** to stop. Check the punctuation and spelling. Vocabulary hints can help recognition but can also introduce false matches.

**Try a second take.** If the first half of a sentence appears while you are still thinking, increase **Pause before insert**, save and start dictating again. To compare speech engines on the same recording, use the [lab’s guided reading](../DictationLab/README.md#your-first-voice-test).

---

[Back to Pillow](../README.md) · [Shortcuts and features](../GUIDE.md) · [Backups and recovery](../GUIDE.md#saving)
