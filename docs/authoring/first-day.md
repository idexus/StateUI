# The first day with a new application

> **You.** I want to take notes.

You can start with those five words. Give a coding agent a
[new Notes project](../getting-started.md#2-make-an-application) and
decide together what you want to try first. You can also
[run the finished example](#try-it-on-a-mac) and see what you would change.

This is an abridged account of a trial on a Mac. One agent builds the
application. A second agent plays the part of its owner.

<!-- stateui-explain TextEditor.onTextChanged -->

## Three questions

> **Agent.** I suggest a list with the newest notes first and the open
> note beside it. Press **New note** and start typing. The first line
> with words becomes the title. Quit, come back and pick up where you left off.

The project still shows the starter window. Before changing it, the agent asks
three questions.

> **Who will use it, and on which devices?** If you need the same notes on
> two devices, that changes where we keep them.
>
> **What do you write?** Is plain text enough for the first day, or do you
> already need checklists or pictures?
>
> **Should it save as you type?** You can't forget to save, but a change
> you regret gets saved too. We could give you a Save button and ask before
> you leave with unsaved words. I suggest saving as you type.

> **You.** Just me, on this Mac. Plain text is enough. Save as I type.
> Sync can wait.

**Done when** you can write a note, quit, reopen the application, find the
note in the list and keep writing where you left off. If a save fails,
you see which note is unsaved and can try again with your words still in
the editor. Deleting, searching and syncing go on the
[work plan](../../apps/Notes/docs/work-plan.md) for later.

## Where the words go

You decide what to keep when you quit. The agent looks up
[what the system restores](../interface/application-and-sessions.md#restoration).
The Mac can reopen a window. The application still has to save the document.

The agent chooses one file per note and writes down
[how Notes keeps your work](../../apps/Notes/docs/decisions/0001-note-storage.md).

| Choice | What it means when you use Notes |
| --- | --- |
| Give each note a file named by its ID | Two notes can have the same title. If one file is unreadable, you can still open the others. |
| Write the file on every edit | Waiting for a pause could lose the last few words if you quit while typing. Writing the whole file each time costs more as notes grow. |
| Keep the folder name and make new fields optional | A later version can find the files you have and read a note that lacks a new field. |

You asked for local saving. The agent chooses JSON for the files. If you
want to open them in another editor too, say so before settling on a format.

## The first handover

> **Agent.** Press **New note**, type *Shopping*, then *Milk* on the
> next line. Quit with ⌘Q. Run Notes again, choose *Shopping* and keep
> writing.

Eight tests pass. What does that tell you about quitting?

In [the editor](../../apps/Notes/Sources/NotePage.swift),
`TextEditor(note.$text)` writes each edit to the note before
`.onTextChanged { _ in notebook.noteChanged(note) }` asks the notebook
to save it. Loading text from disk updates the editor without triggering
another save. Return starts a new line in a `TextEditor`.

The [test for starting again](../../apps/Notes/Tests/MainPageTests.swift)
writes through the editor into a temporary folder. It closes the test
window, creates a fresh `Notebook(folder: folder)` and opens the row
named *Shopping*. It checks the words, adds *Bread* and reads the file again.
Keeping the note only in memory would fail that test.

The agent also reports finding two test notes after quitting and reopening
the application on the Mac. The second agent runs the tests independently
and sees five fail with saving disabled. It leaves the Mac check to the
first agent. Neither tries VoiceOver or two windows side by side on the Mac.

## What does “newest” mean?

> **You.** I added a line to an older note and it stayed where it was in
> the list. I expected the note I just changed to move to the top.

> **Agent.** I took “newest” to mean the note you started last.

| You | Last created first | Last edited first |
| --- | --- | --- |
| Write *Shopping* | Shopping | Shopping |
| Write *Call Ania* | Call Ania, Shopping | Call Ania, Shopping |
| Open *Shopping* | Call Ania, Shopping | Call Ania, Shopping |
| Add *Bread* to *Shopping* | Call Ania, Shopping | **Shopping, Call Ania** |

All eight tests pass with the first reading. Even a test that catches the
list in reverse order can miss this difference. The last row gives the
agent a [question worth asking](README.md#what-the-agent-can-decide)
before writing the first test.

> If you add a line to an older note, should it move to the top?

## Keeping the notes you already have

The agent turns the last two rows into a [test of the correction](../../apps/Notes/Tests/NoteOrderTests.swift).
The agent reports that the test fails because the edited note stays
second. To make it pass, the agent moves the note when you change the
words. If the list is scrolled down, it follows the note so you can
still see it.

What happens to a note you edited yesterday? Its file holds the time you
started it. The agent adds an optional `changedAt` field. When that field
is missing, [NoteFolder](../../apps/Notes/Sources/NoteFolder.swift)
uses the file's modification date. A copy can change that date, so it is
only an estimate. Opening an older file leaves its contents untouched.
The next edit records its time in the note itself. The example keeps each
edit later than the previous one even if the clock moves back.

The four new tests bring the total to twelve. One gives the edited file
an artificially old date and reads the folder again. *Shopping* must still
come first. Another writes two files in the original format, reads both
and checks that the bytes of *Shopping* stay the same.

## When the folder is missing

The owner also says there are already notes to keep. The agent looks in
the expected place and finds no folder. In the trial, the only notes
are test notes. What can the agent safely tell the owner? Here is a more
precise handover.

> I checked that this version opens test files in the earlier format. I
> couldn't find your notes in the usual folder, so I haven't checked yours.
> How did you start Notes? Were you using another account or another Mac?

The question is easy to lose when the conversation ends. In a project
with real notes, [record the question](keeping-project-knowledge.md#the-work-plan)
above the three requests that can wait.

> **Q1 · W4.** Where are the owner's notes? Ask how they opened Notes.
>
> **W4 · To verify.** Find the original folder. Check a copy of the owner's
> notes with the new version and confirm the titles and words with the owner.

## Try it on a Mac

[Notes](../../apps/Notes/README.md) includes the correction. From the root
of your StateUI checkout, run the application and try the same change.

```sh
stateui run --project apps/Notes --host appkit
```

Use sample text. Notes saves in your Mac's Application Support folder.
The tests use separate temporary folders.

1. Press **New note**. Type *Shopping*, then *Milk* on a new line.
2. Start a second note called *Call Ania*. Quit with ⌘Q and run the same command again.
3. Open *Shopping*. It stays second. Add *Bread* on a new line. It moves to the top.
4. Quit and run it once more. Open the first note and check all three lines.

![Notes on a Mac with Shopping above Call Ania and the editor showing Shopping, Milk and Bread on separate lines](../assets/first-day-notes.png)

Run all twelve tests from the same directory.

```sh
stateui repo test --suite notes
```

## Tomorrow

| You want to change | Start with |
| --- | --- |
| What each window shows | [NotesApp](../../apps/Notes/Sources/NotesApp.swift) and [MainPage](../../apps/Notes/Sources/MainPage.swift) |
| The title or the order of the rows | [Note](../../apps/Notes/Sources/Note.swift), [Notebook](../../apps/Notes/Sources/Notebook.swift) and [NoteList](../../apps/Notes/Sources/NoteList.swift) |
| What you see if saving fails | [The tests for a failed save and an unreadable file](../../apps/Notes/Tests/StorageProblemTests.swift) |

You can change the code by hand, ask the same agent or give the project to
[someone who has never seen the conversation](continuing-someone-elses-work.md).
The [project instructions](../../apps/Notes/AGENTS.md) point the next author
to the plan, the decision and the tests.
