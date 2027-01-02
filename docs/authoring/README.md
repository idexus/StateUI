# From a request to a passing test

One way of working, for a person, for a coding agent, and for the two together:
say what the user should see, choose, write, prove it with a test, look at it,
go on. A test is what both can trust, whoever wrote the code.

This workflow is optional. You can [use your project's own
workflow](choosing-your-own-workflow.md) when creating a project or later.

The code is what the two share. Not every change is read by a person before it
runs, and a person can still join at any line of it, the same day or a year on.
So can another agent that never saw the conversation: one asked to review the
change, or one asked for the next feature. So an agent writes it
[for whoever joins next](#written-for-whoever-joins-next): readable, in the
library's own way, with the library doing what it already does, and with
nothing left behind in a conversation. Code that passes its test and that only
its author can follow is not done.

| Step | The person | The agent |
| --- | --- | --- |
| [1. The request](#1-the-request) | describes the outcome and decides the open choices that matter | proposes a way to check it and knows [when to ask](#what-the-agent-can-decide) |
| [2. What to read](#2-what-to-read) | | finds the element, its page and the exact names |
| [3. The code](#3-the-code) | joins in where they choose, and goes on by hand | writes the view for whoever joins next, and names what a test will touch |
| [4. The proof](#4-the-proof) | | writes the test, sees it fail, sees it pass |
| [5. What to show](#5-what-to-show) | judges whether the result fits the need | tries the application where it can and reports the evidence and its limits |
| [6. After a correction](#6-after-a-correction) | says what they saw and what they wanted | turns that into a test first |

## 1. The request

**Starting a new application.** *"I want to take notes"* is enough to start
the conversation. Find out who will use it, on which devices and what they
need to keep. Propose the smallest useful task they can finish and try.

> On my Mac I can write a note, save it locally, quit and find it on the
> list when I reopen the application. Sync can wait.

Agree on that first outcome and what can wait. [Create and run the
application](../getting-started.md#2-make-an-application), then build that
one task through to its test. Let the person try it before planning more
screens. Keep further requests in a [work plan](keeping-project-knowledge.md#the-work-plan).

[The first day with a new application](first-day.md) follows Notes from
“I want to take notes” through three questions, a working application and
the first thing its owner wants changed.

**Adding a feature.** Say what the user sees and does. For example, once
Notes has a list, a request for search can fit in six lines.

```text
On the Notes page, above the list: a field to search the notes.
Shows:   the notes whose words hold the query, in their order; all when it is empty.
The user: types, and clears it with one press.
Keeps:   nothing; it is empty at the next launch.
When it goes wrong: no match says "No notes with those words".
Done when: typing "mi" leaves Milk alone, and clearing brings all back.
```

`Done when` is the test in words. If it is missing, the agent proposes one.
Check the request and what the application already does for the answers that
matter here.

- **Who may change it:** the user alone, or the application too? A count of the
  user's choices and a count of all changes are two different handlers.
- **What stays:** as the page closes, at the next launch, in a second window.
- **A second press** while the first still works, and an answer that comes late.
- **Nothing to show, and a failure:** the words the user reads then.
- **Which platforms** it must work on.

### What the agent can decide

| Decision | What the agent does |
| --- | --- |
| Local and easy to undo, such as naming a private view | Decides independently. |
| Changes behavior following an existing pattern, such as ignoring case in search as other pages do | Follows the pattern and reports the assumption in [step 5](#5-what-to-show). |
| Architectural, costly or hard to undo, such as changing storage or discarding a draft | Consults the person before proceeding with that choice. |
| Outside the code, such as a commit, a push, a release, or deleting a file or the user's data | Follows the project's standing rules in `AGENTS.md` and what the person asks for explicitly. Asks when neither gives permission. A yes to one commit covers that commit: writes into `AGENTS.md` only a rule the person means for later work. |

Where two rows fit, consulting takes priority. Follow an explicit decision
already made for this case. If two reasonable interpretations still give
different results for the user, show the shortest example that tells them
apart and ask which result they want.
[Which record should Remove delete?](record-detail.md) shows why the answer
matters. Continue work independent of that choice.

## 2. What to read

When [continuing someone else's work](continuing-someone-elses-work.md),
start with the files as they stand now. Check the project's instructions
and local edits, including work still in progress: in a Git repository,
`git status` lists them, `git diff` shows what is not staged and
`git diff --cached` what someone has staged for a commit. Read the affected
code and run its tests before editing. Say which checks already fail.
Preserve the other author's work, including changes made since the last
conversation.

In this order, and no further than the question needs:

| The question | Look in |
| --- | --- |
| Which element is it? | the table of [the control dictionary](../controls/README.md#start-from-what-you-want) |
| How is it written, and what does it do on each platform? | that element's page, whole |
| How do several work together? | the chapter, from the [handbook's table](../README.md) |
| What is the exact name, label and type? | [`stateui explain`](#look-up-a-symbol-offline) |
| How does this application do it already? | its `AGENTS.md`, the current `Sources/` and `Tests/`, including local edits |
| What is planned and decided here already? | the project's `docs/`, if it has one: [its plan and its decisions](keeping-project-knowledge.md) for this task |
| How is a whole task like this one done? | [a recipe](#recipes) |
| Is what I miss left out on purpose? | [What you will not find](../concepts/why.md#what-you-will-not-find) |

Read the version the application builds with: `stateui project describe`, run in
its folder, says where that is.

### Look up a symbol offline

`stateui explain` answers from that version, with no network. Run it in the
application's folder:

```sh
stateui explain Toggle
stateui explain Toggle.onToggled
stateui explain TextEditor.selection --full
stateui explain Picker.kind --host uikit
stateui explain 'Button.onDropped(_:)' --host web
stateui explain 'Button.onDropped(files:_:)' --host web
```

| Written | It prints |
| --- | --- |
| a type | every member it has, by the protocol that gives it |
| a type and a member | each way to write it, and, where there is one, an example that compiles and a test |
| `--full` | also what it does, every platform, the example whole, and the sources |
| `--host uikit` | what that platform does with it |
| `--format json` | the same, for a program |
| `--project`, `--checkout` | the same from another folder: an application's, or a StateUI checkout's |

Use the full argument labels when the same name handles different events.
For example, `Button.onDropped(_:)` receives text and `Button.onDropped(files:_:)`
receives files. Asking about `Button.onDropped` lists the choices. Each
specific event has its own support record.

What it refuses is worth as much:

| It says | So |
| --- | --- |
| *Toggle has no public member …*, and lists those it has | the name comes from somewhere else: choose from the list |
| *No public receiver named …* | there is no such type here: go back to the table of elements |
| *No verified handbook example* | the member is there; read its description with `--full` |
| *The checkout has changed* | that StateUI is being worked on: read its lists in `lib/StateUI/exports/api/` instead |

<!-- stateui-unavailable Menu.contextMenu -->
A `Menu` already opens its entries. Put additional commands inside it, directly or in a submenu.

## 3. The code

Write the smallest view that meets the request in the application's shared
`Sources/`. For the [search request](#1-the-request), declare
`@State private var query = ""` and let `SearchField($query)` edit it.
Filter the [list of notes](continuing-someone-elses-work.md#the-code) by
reading `query` where you build the rows. Each edit runs that code again.
You need no event handler to keep the list in sync.

To display the query as well, use `Text($query)`. A read-only label can
take a binding. It updates directly, while the code that reads `query`
still runs to choose the rows. [Where you read the value](../concepts/state-and-reactivity.md#selecting-a-reactive-path)
determines what runs again.

**If the request also calls for an action, choose its trigger.**
“Search as I type” and “Search when I press Return” call for different tests.

| What should trigger the action? | What to write |
| --- | --- |
| An edit by the user | [`.onTextChanged { text in … }`](../interface/controls-and-input.md#who-hears-a-change) on the field. Setting `query` in code skips this handler. |
| A change to the value, including a reset from code | [`.onChanged(query) { old, new in … }`](../interface/composition-and-identity.md#reacting-to-a-changed-value). It compares values across builds and skips the initial value. |
| Return or the keyboard's search key | [`.onSubmitted { … }`](../controls/tiers/SubmitElement.md#what-return-does) on the search field. Read `query` inside the handler, which takes no argument. In a `TextEditor`, Return inserts a newline. |

For a search that waits for Return, [test both steps](../interface/testing.md).
After `try await field.perform(.type("mi"))` the results should still
show all notes. After `try await field.perform(.submit)` only Milk should
remain.

**Common mistakes**

| Slip | It shows as | Write |
| --- | --- | --- |
| a name that sounds right: `.bold()`, `.trailing` | it does not compile. *No member on `Binding<HorizontalAlignment>`* means a value misspelled, not a binding missing | `.font(.weight(.bold))`, `.alignment(horizontal: .end)` |
| an action that awaits, with no policy | it does not compile: an `async` function where none is expected | `Button("Save", policy: .ignoreWhileRunning) { … }` |
| `Slider(volume)` for `Slider($volume)` | dragging moves the thumb but leaves `volume` unchanged | `Slider($volume)` to write the state |
| a row's state lent by its place, `$rows[2]` | another row changes once the list is sorted | [the row's own state](filtered-tasks.md) |
| a list in a stack, with no height | an empty page, and `[EMPTY_VIEWPORT]` in the log | `.height(…)`, or a `Grid` row of `.fill` |
| the same `.id` on two views | `[REPEATED_IDENTITY]` in the log, and state in the wrong row | an identity of the item's own |

Give each view your test needs to find an `accessibilityIdentifier`.

### Written for whoever joins next

The next author may see only the files. Write the code so a person or
an agent can review it, change it and check the result without the
original conversation.

**It reads plainly.**

- A name says what the thing is on the page: `query`, `visibleNotes`,
  `clearSearch`, never `value2`, `helper` or `handle`.
- A view reads from top to bottom as the page looks. A part with a meaning of
  its own, such as a row or an empty state, is a view with a name of its own.
- An action longer than a line is a function with a name, passed as `action:`,
  and each `label:` and `content:` stands on lines of its own, as in this
  handbook's examples.
- A comment says why where the code cannot: a decision, a trap. It never repeats
  the line under it.

**It keeps to the library's way,** so that what a person knows of StateUI holds
in this file too.

- A state is declared once, with `@State`, and lent with `$`. What is shown,
  opened or selected is a state, never a command sent to a view.
- What an element cannot be without stands in its initializer, and everything
  else is a modifier, written as the element's page writes it.
- The shared `Sources/` name no platform.
- Follow the application's naming, file structure and accepted decisions.
  If a request conflicts with a decision, show the person the effect and
  agree on the new behavior before changing it.

**It lets the library do the work.** The shortest code a person has to read is
the code the library already holds.

- The element that means it, not one built to look like it: a `Picker` for a
  choice, not a row of buttons and a state to tell them apart; a `CarouselView`
  for cards the hand turns, not a `Layout` with a gesture. Start from
  [what you want](../controls/README.md#start-from-what-you-want).
- Count the user's selections with [`.onSelectionChanged`](review-desk.md).
- For a save that should ignore a second press, use `policy: .ignoreWhileRunning`.
  For a remote search, [wait for a pause in typing](../interface/composition-and-identity.md#waiting-for-a-pause)
  and cancel the previous lookup when the query changes.
- Before a helper is written, [`stateui explain`](#look-up-a-symbol-offline)
  is asked whether the library has it.
- Nothing extra: no helper used once, no option nobody asked for, no change to
  code the request did not touch.

**It leaves nothing in the conversation.** What the next one needs stands where
they start.

- What was asked is a test: `Done when`, and the slip it guards against, stand
  in `Tests/` under names that say them.
- Keep everyday working rules in `AGENTS.md`. A reason that outgrows a line
  there has [a place of its own](#as-the-project-grows).
- What was assumed and what was not checked stands in the hand-over of
  [step 5](#5-what-to-show), in words a commit or a pull request keeps.
- Everyone works by these same six steps. A reviewer looks for the proof where
  step 4 leaves it, and an agent given the next feature begins at step 1 from
  the files alone. A way of working of one agent's own is one the next cannot
  follow.

How a slip shows: every test passes, and whoever opens the file asks what a
line does, finds forty lines where the library has a modifier, or cannot tell
why a thing was done. Each is a defect as a failing test is. Rename, split, put
the library's own in its place or write the reason down, and say in
[what to show](#5-what-to-show) what was changed.

## 4. The proof

Write `Done when` as a test, and one more for the slip most likely here: the
second press, the late answer, the empty field.

A test that nothing happened starts from where it would show.
[Save a name first](validated-form.md), then press Save on an empty field and
read the name: on a form that has saved nothing yet, refusing and saving the
empty name look the same.

1. **See it fail.** Break the view on purpose, run the test, and read that it is
   this one that fails, for this reason.
2. **See it pass**, with the view mended.
3. **Run the whole suite**, so what worked before still does.

Run these commands in the application folder. This example assumes you
added a class called `SearchTests` to a project named Notes. Use
`stateui test list` to find your suite and `stateui test list --suite Notes`
to find the exact test names in that suite.

```sh
stateui test run --suite Notes --filter SearchTests
stateui test run --suite Notes
```

Check that the tests you meant did run. An exit status of zero says that nothing
failed, and a test that was skipped proves nothing.

- A run of chosen tests, with `--filter` or `--test-id`, prints a line for each:
  `passed`, `skipped` or `FAILED`. Only `passed` proves the change. A program asks
  for `--format json`, looks for its tests in `selected`, and for the `status`
  `passed` at each of them in `phases`.
- A run of the whole suite may answer with one line for all of it, and may pass with
  tests skipped. It shows that the rest still works; the run of the chosen tests is
  the proof of the change.

Lines in brackets, such as `[SUPERSEDED_RUN]`, are
[the library's complaints](../interface/composition-and-identity.md#complaints):
each is a slip, even where every test passes.

[Testing an application](../interface/testing.md) has the acts, the answers to a
question or a request, and what a test cannot show.

### Reviewing a change

When asked to review, start with the request and the current files. Look for
a case where every test could pass and the person would see the wrong result.
Try it. For each testable finding, give a failing test, the steps, the
expected result and what happened. For a platform issue, name the device
and show how to reproduce it there.

Check that earlier behavior survives, that the code uses the library's
existing capabilities, and that the next author can find and change the
rule. Separate defects from suggestions for simpler code.

A review is optional. It is worth the most where a change can lose what the
user kept: the author's tests prove the code against the author's reading of
the request, and a reviewer brings a second reading.

## 5. What to show

Run the application on the requested platforms available to you. Try the
feature with the relevant input, such as a hardware keyboard or a finger.
For a layout change, resize the window or rotate the device and try longer
labels and larger text. For an action, check its focus and how a
[screen reader](../interface/accessibility.md) finds and names it. The
person judges the result and how well it meets the need.

An agent ends with a few lines a person can check without reading the code:

```text
The Notes page has a search field above the list.
Tests:  SearchTests/testTypingNarrows and testClearingBringsAllBack.
        Both failed with the filter taken out, and pass now. 14 tests pass.
Tried:  On the Mac, clearing the field with its cross restored all rows.
Try:    stateui run --host appkit, then type "mi" and press the field's cross.
Not checked: VoiceOver and the iPhone.
I assumed: search ignores case, as it does on the Archive page.
```

- Separate what the tests prove from what you tried on a platform. A
  [test window](../interface/testing.md#what-a-test-window-cannot-show)
  draws nothing. If a device is unavailable, name the check still to run. A
  check the request asked for
  [keeps the task open](keeping-project-knowledge.md#the-work-plan) until
  someone runs it.
- **I assumed** names the behavior you inferred and the pattern you followed.
- A platform the element does only in part is named, from the marks on its page.

## 6. After a correction

The person says what they did, what they saw, and what they expected, and on
which platform: *"I typed `mi` and cleared it; Milk is still alone. On the Mac."*

1. The agent writes that as a test and sees it fail **in the same way**. A test
   that passes says the cause is elsewhere: a platform, a size, another order of
   steps.
2. For a defect, keep the expected result and mend the view. If an older
   test expects something else, check with the person which rule holds.
3. What only the eye can judge, such as a color or a gap, gets no test. The
   agent says so and names the step that shows it.

For an agreed change of behavior, update the test first and see it fail on
the old behavior. For *"we always ask before deleting"*, test both answers.

## As the project grows

A new application has its code, its tests and its `AGENTS.md`. One task
after another, from the request to its test, needs nothing more. A page is
added when its day comes:

| When | The project gets |
| --- | --- |
| a request or a check has to wait, or work outlasts a session or changes hands | [a work plan](keeping-project-knowledge.md#the-work-plan), `docs/work-plan.md`, with the questions that wait for an answer |
| someone who missed the discussion could undo a choice in good faith | [a decision record](keeping-project-knowledge.md#architecture-decision-records) in `docs/decisions/` |
| the next author needs how the parts fit, or what was tried and measured | [`docs/architecture.md`, a note by topic](keeping-project-knowledge.md) |
| the library lacks something | [`stateui-suggestions.md`](#when-stateui-lacks-something) |

[Keeping project knowledge](keeping-project-knowledge.md) has how each is
written and what it adds to the six steps. The slip, and how it shows: a
plan, an index and a decision record made on the first day, for an
application of one page. Each is a page the next author reads and learns
nothing from, and keeps up from then on.

## When StateUI lacks something

An agent that builds an application does not change StateUI. Where the library
lacks something, or does something wrong, it does not edit the checkout the
application builds with, keeps no copy of the library's sources to mend, and
builds no way around it with a platform's own control. It writes what it found
in `stateui-suggestions.md`, in the application's folder - a workspace has one
for all its applications, beside its `AGENTS.md` - and goes on with what the
library has.

An entry says:

- **What was wanted,** in the request's words, with the smallest view that shows
  it.
- **What the library does today,** on which platform and in which version
  (`stateui project describe`).
- **Whether it was left out on purpose.**
  [Why StateUI is shaped this way](../concepts/why.md) says what holds
  everywhere, and its last table what was weighed and left out. What stands
  there is no gap: the entry then says why this case is another one, or is not
  written.
- **What is suggested, in the library's own way:** one spelling for one thing, a
  state and not a command, the same meaning on every platform. A suggestion that
  fits one application and breaks one of these is said to be so.
- **How the application manages meanwhile,** with what the library has.

A person reads the file and decides what goes on to StateUI, as a bug or as a
proposal. The slip, and how it shows: a mended checkout builds this application
and no other, and the next version of the library takes the mend away without a
word.

## The application's `AGENTS.md`

`stateui new` and `stateui workspace create` write a section between
`<!-- stateui:begin -->` and `<!-- stateui:end -->`: which StateUI the
application builds with, where this page is, how to run a test, how the code
is written - for a person or another agent to join at any line - and where a
suggestion for StateUI goes, `stateui-suggestions.md`. It names no page of
the project's `docs/`, and points to [As the project grows](#as-the-project-grows)
for the day one is needed. The tool renews only that section when the
library changes. Write the project's own working rules and links outside it.

A workspace has one section for all its applications. Keep the two markers
on lines of their own. To work by the project's own rules instead of this
page, [turn the guide off](choosing-your-own-workflow.md).

## Recipes

Each recipe includes a request, a working view, a likely mistake and a
test that catches it. Copy the view and its test into `Tests/` and run
the commands from your application folder. Replace `Notes` with the suite
ID from `stateui test list`. To try the recipe without copying files,
run its `stateui repo test` command from the StateUI checkout.

| Task | It shows |
| --- | --- |
| [Count what the user chose](review-desk.md) | the user's event beside the state both write |
| [Put a heading over one page](note-reader.md) | what belongs to a page and what to the stack around it |
| [Filter a list, its rows keeping their state](filtered-tasks.md) | a row's own state, lent to its control |
| [Focus the first invalid field](validated-form.md) | a handle, and a test that does not hide the slip |
| [Keep the detail tied to its record](record-detail.md) | selecting and opening, kept apart |
| [Retry a failed request once](retry-page.md) | a second click, and an answer that comes late |
| [Continuing someone else's work](continuing-someone-elses-work.md) | a hand-written search rule that survives sorting and review |

When a view moves from `Tests/` into the application's `Sources/`, import the
application's module in its test, `@testable import NotesUI`.
