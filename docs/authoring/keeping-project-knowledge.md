# Keeping project knowledge

A new application has its code, its tests and its `AGENTS.md`, and
[a page is added when its day comes](README.md#as-the-project-grows). This
page says where each thing is written then, so that whoever joins next finds
the plan, the reason or the result in the project and not in a conversation.

| What you need | Where to look or write in the project |
| --- | --- |
| What the application does and how to run it | `README.md` |
| How everyone works, including conventions and commands | [`AGENTS.md`](README.md#the-applications-agentsmd) |
| What to do next, and what waits for an answer or for a check | [the work plan](#the-work-plan), `docs/work-plan.md` |
| What the application does in a particular case | the code in `Sources/` and the test in `Tests/` |
| Why a significant design choice was made | an [architecture decision record](#architecture-decision-records) in `docs/decisions/` |
| How the parts fit together today, who owns state and how data moves | `docs/architecture.md`, with links to the relevant decisions |
| What someone has already tried and measured | a note by topic, such as `docs/notes/search.md` |
| Which pages to read for a task | `docs/README.md`, once there are several pages |
| A gap or defect in StateUI | [`stateui-suggestions.md`](README.md#when-stateui-lacks-something) |

Someone adding a second window to Notes needs to know which state the windows
share. Someone correcting a button label can skip that reading. Keep
`AGENTS.md` short enough to read on every task. At around 50–100 lines,
look for details that belong with a particular topic.

Create a page when you have something to put in it. In a workspace, put
shared decisions in the workspace's `docs/` and those for one application
in that application's `docs/`. Link to the original wherever else it matters.

Once there are several pages, use `docs/README.md` to point from a task to
the few it needs. For example, an entry for opening a window can link to the
window section of `architecture.md` and decision 0003. If the decisions need
an index of their own, list their numbers, titles and status in
`docs/decisions/README.md`. Follow the links for the task at hand.

Before investigating a problem, check its topic note. Add the symptom, what
you tried, what you observed and how to repeat the check. Label a hypothesis
and say how to test it. The next author continues the same note.

## The work plan

When a request or a check has to wait, or work spans sessions or authors,
keep a short **`docs/work-plan.md`**. If the team already tracks work
elsewhere, link there and keep one list. Give each task a stable number.
Record new requests as they arrive, even during another task.

The questions that wait for an answer stand in the same file, at its top: an
unanswered question holds work up, and it stands beside the task it holds.
Then comes work in progress, work that waits for a check, what comes next in
order, and anything deferred with the condition for returning to it.

```markdown
# Work plan

## Waiting for an answer

**Q1 · W4.** Record 10 is open and 20 is highlighted. Should Remove delete
10 or 20? The button sits beside the detail, so I suggest deleting 10 and
labeling it “Remove open record”.

## Tasks

| Task | State | Done when | Where to resume |
| --- | --- | --- | --- |
| W3 · Sort notes by title | In progress | Sorting keeps the search and hides archived notes | The archive test passes. Add a check for row order in `NoteSearchTests`. |
| W2 · Search the notes | To verify | Typing "mi" leaves Milk alone, on the Mac and the iPhone | The tests pass and the Mac shows it. On the iPhone: type "mi", then clear the field with its cross. |
| W4 · Remove a record | Next | Only the intended record disappears | Resolve Q1 before wiring the button. |
| W5 · Sync notes | Deferred | An edit reaches a second device | Revisit after local saving works. |
```

A question names the task it affects. It states the smallest case that needs
an answer, the options and their effects, and your recommendation with its
reason. Ask the person. While waiting, continue W3. Once answered, put the
agreed behavior in W4's `Done when` and its [test](record-detail.md#the-test),
and take Q1 out of the file. A lasting working rule goes into `AGENTS.md`,
and a significant design decision into a
[decision record](#architecture-decision-records).

Before handing work over, update the last verified result and the next
step.

A task whose tests pass can still wait for a check the request asked for
and nobody could run: the iPhone it names, with none at hand. Such a task is
not done. Its state is `To verify`, and its row names the check for whoever
can run it. What the hand-over of [step 5](README.md#5-what-to-show) lists
as not checked beyond the request stays in the hand-over.

When a task is done, leave a link to the proof in the project's history or
tracker and take it off the plan. Keep its number for that task alone.

Two slips, and how they show. A question answered in a conversation and left
in the file: the next author waits for an answer already given, or asks it
again. A task taken off the plan while its check still waits: nobody runs
the check, and the first to meet the fault is the user.

## Architecture decision records

Could someone who missed the discussion undo a choice in good faith and
break something? If so, write a short architecture decision record (ADR).
Who owns a document, how it is stored and which modules may write it often
deserve one. An ordinary choice of control rarely does.

Give each decision the next unused number and a short name. Here is
`docs/decisions/0003-window-state.md` for Notes.

```markdown
# 0003. Each window owns its search query

Status: Accepted
Date: 2026-12-30

## Context
Readers compare two searches over the same notes side by side.

## Decision
The windows share the notes. Each window owns its query.

## Alternative
One shared query would replace the results in both windows as the reader types.

## Consequences
Opening a window starts a fresh search. Editing a note updates both windows.

## Verification
- WindowStateTests/testSearchIsIndependentBetweenWindows
- WindowStateTests/testEditingUpdatesBothWindows
```

In the first test, [open two windows](../interface/testing.md#test-a-scene-with-two-windows)
on the notes Milk and Bread. Search for Milk in one window and Bread in the
other. Clear the second search. The first window must still show Milk alone.
A test that checks only the second window would miss a shared query.

Use `Proposed` while a choice is open and `Accepted` once agreed. Keep a
`Rejected` proposal when its reason will save someone repeating the work.
Give a replacement its own number. Once it is accepted, mark the earlier
record `Superseded`, link the two in both directions and keep the original
reasoning. Update the architecture and any index in the same change so the
next author can find the current decision.

## What it adds to the six steps

[The six steps](README.md) hold for every project. Whoever starts a task
reads what the project's `docs/` say about it in step 2, and keeps to the
decisions accepted there in step 3. Once the project keeps decision records,
four steps gain a line each.

| Step | It adds |
| --- | --- |
| [3. The code](README.md#3-the-code) | For a significant design choice, write the record, and update the description of the affected part in `docs/architecture.md` in the same change. |
| [4. The proof](README.md#4-the-proof) | When a change touches what a record decides, run the tests the record names as chosen tests and read `passed` at each: the whole suite can pass with one of them skipped. When you rename a test, rename it in the record. |
| [5. What to show](README.md#5-what-to-show) | Link the record you wrote or superseded, and name the test that shows its effect. |
| [6. After a correction](README.md#6-after-a-correction) | A change that overturns an accepted decision gets a record of its own, and the earlier one is marked `Superseded`. |

[From a request to a passing test](README.md)
