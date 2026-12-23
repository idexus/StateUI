# Contributing to StateUI

StateUI is one platform-neutral Swift model with independent native hosts.
Changes should make that model smaller, clearer, and more deterministic.

## Know the decisions first

[Why StateUI is shaped this way](docs/concepts/why.md) states the decisions
every API follows and the shapes deliberately rejected - among them a modifier
without an argument such as `.bold()` or `.center()`, tracking `@Observable`
models, and routers. Every contribution follows them. A rejected shape is not a
gap waiting to be filled: a change to one of these decisions starts as a
**Proposal** issue that answers the reason the page gives.

## Start with an issue

| You have                             | Start with           |
| ------------------------------------ | -------------------- |
| a bug                                | a **Bug** issue      |
| a feature, an API or a design change | a **Proposal** issue |
| a typo, docs or maintenance          | a pull request       |

Every bug fix starts with an issue. Before writing the fix:

1. Open a **Bug** issue with the smallest example that reproduces it.
2. Confirm the behavior on the current `main`.
3. Create a branch from `main`, named for the issue:
   `fix/<issue>-<short-name>`.
4. Add a regression test that fails because of the reported behavior.
5. Implement the fix.
6. Run the suites, and the Gallery, of every host the change reaches.
7. Open a pull request against `main` that links the issue with
   `Fixes #<issue>`.

```bash
git switch main
git pull
git switch -c fix/142-button-disabled-state
```

The issue records the problem and its reproduction; the pull request records
the solution. A bug-fix pull request without an issue is not reviewed.

A **Proposal** issue comes first, agreed before any code, for a new or renamed
public API, a change to the host contract, a new dependency, a change to one
of the decisions in [Why StateUI is shaped this way](docs/concepts/why.md), or
another substantial design decision. Its branch is `feature/<issue>-<short-name>`.

A documentation-only correction, or repository maintenance that changes
nothing StateUI does, needs no issue and may go straight to a pull request
(`docs/<short-name>`, `chore/<short-name>`).

## Begin with evidence

Reproduce the behavior before changing it. A testable defect should have a
failing test that states the invariant. A native rendering or interaction issue
also needs a live Gallery check on the affected toolkit; a green core suite
proves only the contract it exercises.

## Change one vertical slice

A control, property, or event decision reaches every active layer together:

- Swift API and vocabulary;
- its `ElementContract` and the layer each member declares;
- every applicable host;
- focused core and host tests;
- the Gallery, on every host the change reaches;
- the handbook (`README.md`, `docs/`, and public `///` documentation).

Update `docs/platform-contract.md` and `docs/controls/` in the same change.
Record the affected [conformance families](docs/development.md#conformance-and-marks)
on their hosts. Run `stateui repo docs update` to render the documents
from those verdicts, then `stateui repo docs check` to verify them.
Every mark comes from a test.

Remove obsolete API, examples, and tests when the contract deliberately drops
the capability. Do not preserve aliases unless compatibility is an explicit
requirement.

## Keep the core platform-neutral

Code under `lib/StateUI/Core/Sources` and `lib/StateUI/StateUI.Host/Sources` does not
import a platform UI framework, nor Foundation but for `Date` in the three sources of
the pickers of a moment. Each host is a sibling package of
its own - `lib/StateUI/StateUI.AppKit`, `lib/StateUI/StateUI.UIKit`, `lib/StateUI/StateUI.Android`,
`lib/StateUI/StateUI.WinUI`, `lib/StateUI/StateUI.GTK`, `lib/StateUI/StateUI.Web` - standing on the
host layer, built by the `stateui` tool. Swift written for one host alone stands under
that host's condition - `#if APPKIT`, `#if UIKIT`, `#if ANDROID`, `#if WINUI`,
`#if GTK`, `#if WEB` - which its builds define.

The core schedules nothing on Foundation's `Timer` or `RunLoop` - nothing
turns them off Apple - and nothing on `DispatchQueue.main` but the one drain
`UIThread.swift` posts there. Every native host off Apple drains that queue on
its UI thread, for an application's own posts; the library's work for the UI
thread goes to `MainActor`, and a timer is `Task.sleep` or `Ticker`. Memory allocated in Swift is freed in Swift - never
`strdup` and `free` - because several C runtimes can share a Windows process.

StateUI's core owns identity, diffing, state, channels, and motion
descriptions. Hosts own native objects, platform callbacks, and display-frame
property motion. Keep renderers thin and derive richer behavior from StateUI
primitives where that produces one honest cross-platform contract.

## Write current documentation

README, `docs/`, and public API documentation are the handbook. Describe what
StateUI is now, why the current rule exists, and any current trap. Do not
narrate migration history or explain the API by comparison with another
framework.

Every public Swift declaration needs `///` documentation. Gallery pages use
minimal on-screen prose: show behavior directly and tell the user only what
they need to try.

## Comments and design notes

The code says what a declaration is; `docs/design/` says why. One rule keeps
it so, and `DesignNotesTests` holds it in every source directory of the
library, its hosts and its backends:

- **Comments stay under 30% of every source file's lines.** The license
  header is not counted, nor is the `///` documentation of a public
  declaration - what an editor shows on `.`: it says enough to choose and use
  the declaration, and no more.
- **A reason, a trap or a rule is a design note.** It belongs in
  `docs/design/<area>/<note>.md`, in the section about it - add a section
  where none fits. The code keeps two or three lines saying what the
  declaration is, and one line pointing to the note:

  ```text
  /// The words' size: a line that never wraps keeps its own whatever room it is offered.
  /// Design: docs/design/platforms/winui/layout.md#measured-every-pass
  ```

  The anchor is the heading's: lowercase, letters and digits kept, each run of
  spaces or hyphens one hyphen. The test checks that every reference resolves.
- **Write the present.** A comment and a note say what the code is and why it
  is so: no history ("now", "used to", "was changed to", an issue as the
  reason), no text about the text, no comparison with another framework or
  toolkit.
- **Use the common word.** Where a common term exists - user, animation,
  key - use it; [the glossary](docs/design/glossary.md) maps StateUI's own
  words. Spell American English in names, files and words alike - color,
  behavior, center, gray, license; `cancelled` keeps Swift's spelling.
- **Name a source by its file name alone.** A file holds one element and its
  name is unique in its module, so a comment, a note or a test names
  `WinUITextualView.swift`, never its folder.

A comment inside a Gallery listing region (`// listing: <name>` ...
`// listing: end`) is written for the reader the Gallery page shows it to, and
is not counted. [The design notes](docs/design/README.md#the-golden-rule) hold
the rule as the test reads it.

## Test

Run the suite owned by the area while iterating, then every suite before
handing off a complete vertical change. In VS Code, run **StateUI: Run Tests**
once with each host this machine runs - AppKit, UIKit, Android and the Web on
a Mac. From a terminal, `stateui repo test --plan portable` runs the suites
of the library, the host layer, the conformance package, application testing,
the applications and the tool, `stateui repo test --suite host:appkit` the
AppKit host's, `stateui repo test --suite host:uikit` the UIKit host's on a
simulator, `stateui repo test --suite host:android --device <serial>` the Android host's on a
device, and `stateui repo test --suite host:web` the Web host's:

```bash
stateui repo test --plan portable
stateui repo test --suite host:appkit
stateui repo test --suite host:uikit --device "iPhone 18 Pro"
stateui repo test --suite host:android --device emulator-5554
stateui repo test --suite host:web
```

Use `stateui repo test --suite core --filter PageTests` for a focused
package check. A portable suite only compiles shared code. Run the
corresponding host suite to check platform-specific code. See
[Testing the CLI](docs/development.md#testing-the-cli) to check the tool itself.

Run the Gallery with **StateUI: Debug** on each host the change reaches. From a
terminal:

```bash
stateui build --project apps/Gallery --host appkit
stateui run --project apps/Gallery --host android --device emulator-5554
```

Run one application build at a time. Concurrent application builds share Swift
object directories and can silently execute stale output.

## Pull requests

Open every pull request against `main`. A release is a tag on `main`. A pull
request runs the core's workflows - `Core macOS`, `Core Windows` and
`Core Linux` - and each host's - `AppKit`, `UIKit`, `Android`, `WinUI`, `GTK`
and `Web`.

A pull request that adds a feature targets `main` too. When the feature needs
more work before it belongs there, a maintainer decides where it is finished:

- on the pull request's own branch, where **Allow edits by maintainers** is
  ticked - the same pull request is then merged into `main`;
- on a `feature/<issue>-<short-name>` branch of this repository, where the
  pull request allows no edits or the feature waits for a later release - the
  pull request is retargeted to that branch and merged there, its commits kept
  as they are, and a second pull request takes the finished feature to `main`.

Ticking **Allow edits by maintainers** lets a feature be finished in its own
pull request.

## Keep changes reviewable

Every source under `lib/` and `editors/` starts with the project's two SPDX
lines, apart from the documented `Package.swift` exception. Preserve unrelated
worktree changes; they belong to their author.

A commit message is a short declarative sentence describing what is now true.
Do not include generated-by text or authorship trailers.

## Contribution terms

StateUI is distributed under the Apache License 2.0. A submitted contribution
is accepted under the terms of the current [StateUI contributor agreement](CLA.md)
as well as the project's source license. The first pull request from a
contributor triggers the repository's electronic CLA record; do not include
work owned by another party unless its source, license, and submission authority
are stated as required by that agreement.
