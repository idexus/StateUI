# From a request to a passing test

One way of working, for a person, for a coding agent, and for the two together:
say what the user should see, choose, write, prove it with a test, look at it,
go on. A test is what both can trust, whoever wrote the code.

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
| [1. The request](#1-the-request) | says what the user sees and does, and when it is done | asks about what is left open, before it writes |
| [2. What to read](#2-what-to-read) | | finds the element, its page and the exact names |
| [3. The code](#3-the-code) | joins in where they choose, and goes on by hand | writes the view for whoever joins next, and names what a test will touch |
| [4. The proof](#4-the-proof) | | writes the test, sees it fail, sees it pass |
| [5. What to show](#5-what-to-show) | runs the application and judges the look | says what is done, what to try, and what it has not checked |
| [6. After a correction](#6-after-a-correction) | says what they saw and what they wanted | turns that into a test first |

## 1. The request

Say what the user meets, not which control to use. Six lines are enough:

```text
On the Notes page, above the list: a field to search the notes.
Shows:   the notes whose words hold the query, in their order; all when it is empty.
The user: types, and clears it with one press.
Keeps:   nothing; it is empty at the next launch.
When it goes wrong: no match says "No notes with those words".
Done when: typing "mi" leaves Milk alone, and clearing brings all back.
```

What a request leaves out, an agent guesses, and the guess compiles. So an agent
asks about these before it writes, and a person says them unasked:

- **Who may change it:** the user alone, or the application too? A count of the
  user's choices and a count of all changes are two different handlers.
- **What stays:** as the page closes, at the next launch, in a second window.
- **A second press** while the first still works, and an answer that comes late.
- **Nothing to show, and a failure:** the words the user reads then.
- **Which platforms** it must work on.

`Done when` is the test, in words. A request with no such line is not ready.

## 2. What to read

In this order, and no further than the question needs:

| The question | Look in |
| --- | --- |
| Which element is it? | the table of [the control dictionary](../controls/README.md#start-from-what-you-want) |
| How is it written, and what does it do on each platform? | that element's page, whole |
| How do several work together? | the chapter, from the [handbook's table](../README.md) |
| What is the exact name, label and type? | [`stateui explain`](#look-up-a-symbol-offline) |
| How does this application do it already? | its `Sources/`, its `Tests/`, its `AGENTS.md` |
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

Write the smallest view that meets the request, in the application's shared
`Sources/`, with nothing of one platform in it. What most often goes wrong, and
how it shows:

| Slip | It shows as | Write |
| --- | --- | --- |
| a name that sounds right: `.bold()`, `.trailing` | it does not compile. *No member on `Binding<HorizontalAlignment>`* means a value misspelled, not a binding missing | `.font(.weight(.bold))`, `.alignment(horizontal: .end)` |
| an action that awaits, with no policy | it does not compile: an `async` function where none is expected | `Button("Save", policy: .ignoreWhileRunning) { … }` |
| `Slider(volume)` for `Slider($volume)` | it compiles, and nothing hears the user | `$` wherever the user changes the value |
| `.onChanged` for the user's own choice | it counts the application's writes as well | the control's event: `.onSelectionChanged`, `.onTextChanged` |
| a row's state lent by its place, `$rows[2]` | another row changes once the list is sorted | [the row's own state](filtered-tasks.md) |
| a list in a stack, with no height | an empty page, and `[EMPTY_VIEWPORT]` in the log | `.height(…)`, or a `Grid` row of `.fill` |
| the same `.id` on two views | `[REPEATED_IDENTITY]` in the log, and state in the wrong row | an identity of the item's own |

Give each view a test will touch an `accessibilityIdentifier`, and nothing else
for the test's sake.

### Written for whoever joins next

Nobody may read a change before it runs. Write it all the same so that whoever
opens the file next - a person, an agent asked to review it, an agent asked for
the next feature - goes on at once, having seen neither the request nor the
conversation it came from. Four things make it so.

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
- Then the application's own way: how its `Sources/` name, order and split
  things, and what its `AGENTS.md` says.

**It lets the library do the work.** The shortest code a person has to read is
the code the library already holds.

- The element that means it, not one built to look like it: a `Picker` for a
  choice, not a row of buttons and a state to tell them apart. Start from
  [what you want](../controls/README.md#start-from-what-you-want).
- The control's own event for what the user did, and the state for what
  changed: `.onSelectionChanged`, not a comparison of the old value with the
  new.
- The library's own answer to a second press, a late reply and a fast typist:
  `policy: .ignoreWhileRunning`, and `.onChanged(query, debounce:policy:)` in
  place of a timer of the application's.
- Before a helper is written, [`stateui explain`](#look-up-a-symbol-offline)
  is asked whether the library has it.
- Nothing extra: no helper used once, no option nobody asked for, no change to
  code the request did not touch.

**It leaves nothing in the conversation.** What the next one needs stands where
they start.

- What was asked is a test: `Done when`, and the slip it guards against, stand
  in `Tests/` under names that say them.
- What was decided for the whole application stands in its `AGENTS.md`. A rule
  said once in a conversation is a rule nobody else has.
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
second press, the late answer, the empty field. Then:

1. **See it fail.** Break the view on purpose, run the test, and read that it is
   this one that fails, for this reason.
2. **See it pass**, with the view mended.
3. **Run the whole suite**, so what worked before still does.

```sh
stateui test list
stateui test run --suite Notes --filter SearchTests
stateui test run --suite Notes
```

Check that the tests you meant did run. An exit status of zero says that nothing
failed, and a test that was skipped proves nothing.

- `stateui test list --suite Notes` names every test.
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

## 5. What to show

An agent ends with a few lines a person can check without reading the code:

```text
The Notes page has a search field above the list.
Proved: SearchTests/testTypingNarrows and testClearingBringsAllBack.
        Both failed with the filter taken out, and pass now. 14 tests pass.
Try:    stateui run --host appkit, then type "mi" and press the field's cross.
Not checked: how it looks, and the iPhone.
I assumed: capitals do not matter.
```

- **Not checked** is never empty: a test window
  [shows no pixels](../interface/testing.md#what-a-test-window-cannot-show).
- **I assumed** holds every answer the request did not give.
- A platform the element does only in part is named, from the marks on its page.

## 6. After a correction

The person says what they did, what they saw, and what they expected, and on
which platform: *"I typed `mi` and cleared it; Milk is still alone. On the Mac."*

1. The agent writes that as a test and sees it fail **in the same way**. A test
   that passes says the cause is elsewhere: a platform, a size, another order of
   steps.
2. It mends the view, not the test. An older test that now fails is a question
   to the person: is that still wanted?
3. What only the eye can judge, such as a color or a gap, gets no test. The
   agent says so and names the step that shows it.

A correction that holds for the whole application, *"we always ask before
deleting"*, goes into its `AGENTS.md`, so that nobody has to say it twice.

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
suggestion for StateUI goes, `stateui-suggestions.md`. The tool
renews that section when the library changes and touches nothing else, so write
the application's own words, rules and decisions outside it.

A workspace has one section for all its applications. A file without the two
markers is left alone: to get the section, write both on lines of their own and
run `stateui project library --checkout <path>`.

## Recipes

Each is a whole task: the request, what to choose and why, the code, the slip to
avoid and what it looks like, and the test. Copy the view and its test into the
application's `Tests/` and run them there.

| Task | It shows |
| --- | --- |
| [Count what the user chose](review-desk.md) | the user's event beside the state both write |
| [Put a heading over one page](note-reader.md) | what belongs to a page and what to the stack around it |
| [Filter a list, its rows keeping their state](filtered-tasks.md) | a row's own state, lent to its control |
| [Focus the first invalid field](validated-form.md) | a handle, and a test that does not hide the slip |
| [Keep the detail tied to its record](record-detail.md) | selecting and opening, kept apart |
| [Retry a failed request once](retry-page.md) | a second click, and an answer that comes late |

When a view moves from `Tests/` into the application's `Sources/`, import the
application's module in its test, `@testable import NotesUI`.
