# 0001. Save each note in its own file on every edit

| Status | Date |
| --- | --- |
| Accepted | 2026-12-30 |

## Context

The owner wants plain text on one Mac, automatic saving and the same words
after quitting and reopening Notes. The owner also wants the last note
edited to appear first. The agent chooses the file format and layout.

## Decision

All windows share one [notebook](../../Sources/Notebook.swift). A new note
gets a file on its first edit. [NoteFolder](../../Sources/NoteFolder.swift)
atomically replaces that file on each change. The file is named
`<UUID>.json` in `~/Library/Application Support/com.example.firstday.notes/Notes`.
Changing a title leaves the file name alone.

## Alternatives

A single file for the notebook puts every note at risk if that file
becomes unreadable. Waiting for a pause in typing saves writes but can
lose the last words if the owner quits during the pause.

## Consequences

- Keep the folder name stable across releases. Moving the files requires
  a migration.
- A file that cannot be read stays untouched. Notes names it and opens the
  others. A failed write leaves the edited words in memory until the owner
  retries or quits.
- Each edit rewrites one whole note. Measure the cost before extending
  this design to long documents.
- Keep older files readable. When `changedAt` is absent, use the file's
  modification date if available and otherwise the note's `startedAt`.
  The next edit saves `changedAt`. Its value must be later than the
  previous edit even if the clock moves back.

## Verification

- [MainPageTests](../../Tests/MainPageTests.swift)
  - `testANoteIsFoundAndContinuedAfterStartingAgain`
  - `testEveryChangeIsOnTheDiskAtOnce`
  - `testTwoWindowsWriteTheSameNote`
- [NoteOrderTests](../../Tests/NoteOrderTests.swift)
  - `testNotesOfTheFirstVersionOpenByTheTimeTheirFilesChanged`
  - `testChangingAnOlderNoteMovesItToTheTopForGood`
- [StorageProblemTests](../../Tests/StorageProblemTests.swift)
  - `testAFailedSaveSaysSoKeepsTheWordsAndCanBeTriedAgain`
  - `testAnUnreadableFileIsNamedAndLeftAloneWhileTheOtherNotesOpen`
