# Testing an application

An application's tests show its pages in a test window and use them as its
user does: they find a view by the identifier automation knows it by, act on
it, and read what it holds. A test window runs on the StateUI core without a platform
toolkit. Use [`stateui test`](#run-a-test-in-your-application) to run
the test from your project folder.

```swift
import StateUI
import StateUITesting

struct CounterPage: View {
    @State private var clicks = 0

    var body: some View {
        Button("Clicked \(clicks) times") { clicks += 1 }
            .accessibilityIdentifier("counter.add")
    }
}

let window = try await TestWindow(motionLaw: .none) { CounterPage() }
let button = try window.element("counter.add")

try await button.perform(.activate)

let words = try button.value(TextElementContract.text)
assert(words == "Clicked 1 times")
try await window.close()
```

A test target depends on the `StateUITesting` product of
`lib/StateUI/StateUI.Testing` and imports both `StateUI` and
`StateUITesting`; its test functions run on `@MainActor`.

## Run a test in your application

Start in the project folder. Use the suite ID from `stateui test list`.
For an application whose package is listed as `Desk`, try the
[empty draft test](../../lib/StateUI/StateUI.Testing/Tests/Recipes/DraftTests.swift)
in your test target.

```bash
stateui test list
stateui test list --suite Desk
stateui test run --suite Desk --filter DraftTests
stateui test run --suite Desk --filter DraftTests/testEmpty --format json
```

The test starts with a disabled Save button, types a draft, then saves
and reads it back. In a temporary copy, replace the button's
`.isEnabled(!draft.wrappedValue.isEmpty)` with `.isEnabled(true)`.
The first assertion should fail. Restore the expression and run it again.

The package discovers new tests. Use the same installed tool to list
and run them. In VS Code, refresh Testing and expand the package to
choose a single test. Check that the selected ID appears in the results.
For an unusual name or an ambiguous method, pass the exact ID returned
by the list with `--test-id`. The package owns any
[custom test runner](../design/tooling/tests.md#project-runners).

## Finding a view

`window.element("counter.add")` finds the view whose `accessibilityIdentifier`
is that name, a `TestElement`; `window.element(page.name)` finds the view a
handle the page keeps - a `Control` - is pinned on. A view is found again each time it is used, so it
stays the same view while the page builds again. Finding no view, or two,
fails and names the view. One window stands at a time: a new one closes the
last, whose views are found no more.

Use `try window.element("left").element("note")` to search within a
panel. Each step must have one match. `try panel.count("note")` counts
its descendants, excluding the panel. Zero means no match under a parent
that still exists. A missing parent or closed window throws. Use
`try window.count("note", activeOnly: true)` to count only views
accepting contact. Omitting `activeOnly` counts all matches.

## Closing a window

`try await window.close()` removes the page, cancels the work it owns and
waits for its disappearing and destroying handlers. Calling it again waits
for the same cleanup; an old window never closes a newer one. The wait
throws `TestFailure` if cleanup still runs after ten seconds, or
`CancellationError` if the waiting task is cancelled. The window stays
closed in either case.

Replacing the window or releasing its last reference begins the same
cleanup. Call `close()` explicitly when a test needs to read the effects
of asynchronous cleanup before it finishes. The closed window has no
controls to act on. A host act begun by its farewell throws
`StateUIError.notPerformed`; host work needed by cleanup belongs before
closure. This restriction concerns closing the whole test window, not a
page leaving an application that keeps running.

`close()` ends the test's window and asks nobody. `try await
window.requestClose()` asks as the window's user does - the close button, the
system's Back - and answers whether the window closed: `false` where a page
keeps it open ([asking before a window
closes](application-and-sessions.md#asking-before-a-window-closes)), the page
standing with everything it held; `true` where it closed, as `close()` leaves
it. The request fails where the page's answer threw.

```swift
import StateUI
import StateUITesting

struct DraftPage: View {
    @State private var keepsOpen = true

    var body: some View {
        Toggle("Keep open", isOn: $keepsOpen)
            .accessibilityIdentifier("keeps")
            .onWindowCloseRequested { !keepsOpen }
    }
}

let window = try await TestWindow(motionLaw: .none) { DraftPage() }

let refused = try await window.requestClose()
assert(!refused)

try await window.element("keeps").perform(.toggle)
let closed = try await window.requestClose()
assert(closed)
```

### Test a scene with two windows

A `TestApplication` opens an application's default window group. A
`TestApplicationWindow` limits lookups to that window. Use the same ID
on both pages to verify the distinction between scene state and window
state. `requestClose()` asks one window for consent. `app.close()` ends
the session and releases both windows.

```swift
import StateUI
import StateUITesting

struct Documents: Application {
    var body: some Scene { Editing() }
}

struct Editing: Scene {
    @State private var document = "Start"

    var body: some Scene {
        WindowGroup {
            TextEditor($document).accessibilityIdentifier("document")
        }
    }
}

let app = try await TestApplication { Documents() }
let first = try app.firstWindow()
let second = try await app.openWindow()
try await first.element("document").perform(.type("Revised"))
try second.element("document").expect(TextElementContract.text, "Revised")
let accepted = try await first.requestClose()
assert(accepted)
try await app.close()
```

## Acting and reading

`perform(_:)` takes a `UserAction`, what a user does - `.activate`,
`.tap(count: 2)`, `.toggle`, `.type("Ada")`, `.submit`, `.focus`,
`.slide(to: 0.5)`, `.step(up: true)`, `.choose("Week")` by the words the
picker shows, `.pickDate`, `.pickTime`, `.pickColor`, a screen reader's
`.performAccessibilityAction("Clear")` and `.adjust(.increment)` - and returns
once the work it began is done: its handlers, what they started, and the
frames they asked for, whatever task the test calls it from. Work the page
began before the act, a service begun as it appeared, is not waited on, nor
is what that work begins. Work the act began that is still under way after
ten seconds fails the act, saying how many runs stand. `motionLaw: .none`
shows every change at once. The window
acts as the user can: an act on a disabled view, words typed into a
read-only field, a step past a stepper's range, a slide to no number, a day
its calendar leaves out or a choice the picker does not offer fails and says
why, as does an act the view does not take - a toggle of a text; words typed
are held as the field holds them - in its case, within its bound - a slider
let go past an end stands at that end, and a color picked keeps its opacity
only where the picker chooses it.

An act is made by its name and handed over; a test never takes one apart,
so an act the window comes to offer changes no test. Two acts are equal
where they do the same.

Use `.activate` on a row's text to click the item and give its list the
keyboard. A button inside the row keeps its own action. A double-click
(`.tap(count: 2)`) opens the item once - in a list selecting one or none; in
a list selecting several it opens nothing. In single selection,
`try await window.perform(KeyPress(.downArrow))` moves the selection
and `try await window.perform(KeyPress(.return))` opens the selected item.
The [record detail test](../authoring/record-detail.md) exercises both paths.

A tap on a view that hears none - the picture inside a layout's item, a
carousel's card - reaches the nearest view around it that hears taps, as a
click does; a control on the way keeps its own. A double-click there opens
the item once.

An error an action throws and nobody catches fails the act: `perform(_:)`
throws a `TestFailure` saying it, and after a `send(_:)` the `flush()` or
the clock's advance that ran the action does. A handler the action's write
raised counts as the action's. A dialog asked of the window - `confirm`, an
alert - that its configuration does not answer (`TestResponses`, in
[Script services](#script-services)) throws in the action asking it, and the
act fails the same way; a script's mismatch and the action's own error fail
the act together. Each error is said once. A `CancellationError` fails
nothing: it ends its action quietly, as a run something later took over ends. What the
page does by itself - as it appears, in a service it began, as it leaves -
is no act's: its error fails no act.

A view that carries a value (`dragValue(_:in:)`) takes a press, and let go
where it went down it is the view's click. For a drag, supply the window
size and the measurements the source and destination need. Without frames
the move fails and ends the press without a click.

`value(_:)` reads a contract member - `TextElementContract.text`,
`ToggleElementContract.isOn`, `VisualElementContract.accessibilityValue` - as the
member's own type, nil where the view holds none. Like `perform(_:)`, it
fails where no view, or two, is the one it names - a view gone with its
window included - and where the view wears no contract of the member's.

A mounted button behind a sheet is still readable. Clicking it fails with
`TestFailure.Code.inactive`. A hidden branch or one ignoring input also
blocks contact. A press loses its click when the target becomes inactive,
even if it returns before release. `presentation().takesInput` checks the
branch, without measuring any hit point.

Check `TestFailure.code` to distinguish `.notFound`, `.ambiguous`, `.windowClosed`,
`.inactive`, `.unsupportedAction` and `.handlerFailed`. Other failures can
have no code. The description includes details for the reader.

To test validation, activate the form's Save button, then check
`try email.hasFocus()`. It reports the exact control. The application's
`focus()` and `unfocus()` use the same keyboard as `perform(.focus)`.
A disabled field declines a focus request. Calling `perform(.focus)`
yourself would hide a missing focus request in the form.

A search field on the page's top bar accepts `.type("Ada")` through
its text binding. Use `.submit` to submit the current query. Clearing
the binding in application code changes the field without submitting it.

Send a shortcut to the window with `try await window.perform(KeyPress("s", modifiers: .primary))`.
The active layer receives it. An ordinary character shortcut gives way to typing.
Use `.type` to enter text. An unhandled key fails the step. With a manual clock,
use `try window.send(KeyPress(.escape))` followed by `try await window.flush()`.

Use `window.complaints` to check diagnostics from the window and work
it started, including initial rendering. They are collected before the
process log suppresses repeats. The first 1,000 are kept, followed by a
notice if more arrived. For example, check for `.unsupportedContext` when a
search field is left out of a standalone toolbar.

An uncaught handler error other than a `CancellationError` also produces a
`.handlerFailed` complaint. For example, a page may ask to scroll when it
opens. If the driver cannot scroll and the handler throws, the test can still
inspect the page and use its controls. Read `window.complaints` to check for that diagnostic. The process
route installed with `Complaints.route` receives only the first occurrence
of the same message.

Use `try window.checkForUnhandledErrors()` after an action or after
`try await window.close()` to fail on uncaught errors from the page itself.
It reports outstanding errors once and does not wait for an ongoing service.
An error already reported by a step is not reported again.

## Test a measured page

Use `TestConfiguration` for measurements and service replies. The default
window still accepts a motion law and a clock. A model window uses the
shared stack and layer arithmetic. Supply intrinsic sizes explicitly when
the result depends on a font. Read `frame()` in window coordinates.
`resize(to:)` changes the proposal on the same window.

```swift
import StateUI
import StateUITesting

var layout = TestLayout(size: Size(width: 320, height: 640))
layout.measure("name") { _ in
    TestMeasure(size: Size(width: 112, height: 32), firstBaseline: 22)
}
let window = try await TestWindow(configuration: .init(layout: layout)) {
    VStack { Text("Ada").accessibilityIdentifier("name") }
        .accessibilityIdentifier("card")
}
let name = try window.element("card").element("name")
try name.expect(TextElementContract.text, "Ada")
let before = try name.presentation().generation
try await window.resize(to: Size(width: 640, height: 320))
let after = try name.presentation().generation
let frame = try name.frame()
assert(before == after && frame.height == 32)
try await window.close()
```

An expectation uses the same member as `value` and reports its step,
target path, member and both values. For `ItemsView`, give the list a
height or a bounded parent. Each row stands at what it measures - its own
height, or a `TestLayout` measure for its identifier - and its cells are
reused after a scroll, as a platform's are. A row nothing measures stands
at the host layer's estimate, and a frame read in it says what is missing
instead of an invented size. The model builds nearby rows, so a lookup can
include buffered rows. Use a real host for clipping and the platform's own
text metrics.
A list with items that its parent gave no room, once the page settles,
reports `.emptyViewport` - by the rule every host keeps. A list its own
`.height(0)` folded reports nothing. See
[row tests](../../lib/StateUI/StateUI.Testing/Tests/RowTests.swift).

For a local drag use `try await source.drag(to: target, at: .end)`.
`TestDropPoint` names the center, an edge inset ten percent, or an exact
point. Start and end follow reading order. `TestDropResult` distinguishes
refusal - a target under no surface of the source's - cancellation - a view
gone or moved during the drag, or a point beyond the surface, where a host
cancels the drag - and delivery. `.delivered` describes input to the surface. Check the application state
separately to verify the decision. To change it during the gesture, send
a press and a move, flush, change the state, then send a lift or cancel.

## Script services

A strict script checks requests in order, even when the application catches
the failure. An unused reply fails close. A reply can suspend until a
test releases a continuation. A thrown error simulates service failure.

```swift
import StateUI
import StateUITesting

struct QuestionPage: View {
    @Environment(\.window) private var window
    @State private var status = "Draft"

    var body: some View {
        VStack {
            Button("Remove", policy: .ignoreWhileRunning, action: remove)
                .accessibilityIdentifier("remove")
            Text(status).accessibilityIdentifier("status")
        }
    }

    private func remove() async throws {
        if try await window.confirm("Remove?") { status = "Removed" }
    }
}

var replies = TestResponses()
replies.confirm { _ in false }
let window = try await TestWindow(configuration: .init(responses: replies)) { QuestionPage() }
try await window.element("remove").perform(.activate)
try window.element("status").expect(TextElementContract.text, "Draft")
try await window.close()
```

The [service tests](../../lib/StateUI/StateUI.Testing/Tests/ResponseTests.swift)
also check the choice index, open and save dialogs and HTTP requests.
`TestResponses.file(named:)` creates a test token with no filesystem access.

## Repeat a scenario

```swift
import StateUI
import StateUITesting

struct SwitchPage: View {
    @State private var enabled = false

    var body: some View {
        Toggle("Preview", isOn: $enabled).accessibilityIdentifier("preview")
    }
}

let scenario = TestScenario(id: "preview.enable", intent: "Turn on the preview",
    page: { SwitchPage() }, steps: [
        .perform(.toggle, on: "preview"),
        .expect("preview", ToggleElementContract.isOn, true)
    ])
let results = try await scenario.run()
assert(results.count == 2)
```

Each `TestStep` describes one required action or expectation. Each run starts with a new page. An empty scenario or a failed step throws.
The results identify the input source. A model or driver action alone
cannot prove physical keyboard, pointer or touch behavior.

### Select a registered scenario

From this checkout, list the scenarios declared in `stateui-tests.json`.
The same inventory supplies the description and exact suite and test
selector for a run. A host-specific run needs its own registration.

```sh
stateui preview --list
stateui explain --scenario studio.editor --project apps/Studio
stateui preview --scenario studio.editor --project apps/Studio --mode start
stateui preview --scenario studio.editor --project apps/Studio --mode replay --format json
stateui preview --scenario studio.editor --project apps/Studio --host appkit
```

`start` runs the initial-state test where one is registered. `replay`
runs the full test from new state. Neither keeps a running window.
Rerun after changing code. The JSON result includes the registered initial
conditions, pass status, the first available failure diagnostic and an
argument array for repeating the run. A failed test exits unsuccessfully.

To compare tested outcomes, save a baseline and repeat the same input after
editing. The tool rejects incompatible result versions, initial conditions,
hosts and selectors. Each run restarts the test. The result names the
checkout revision where the project resolves to one library. For a typed
expectation, `difference` gives the step, target, expected and actual
values when the runner preserves that diagnostic. Use synthetic data in
test results intended for sharing.

```sh
stateui preview --scenario form.greeting --format json > before.json
stateui preview --scenario form.greeting --compare before.json --format json
```

For a new entry, give `id`, `intent`, `initial`, the `suite` printed by
`stateui test list`, and a single `test` in `Class/method` form. Add `start`
for the initial-state test and `host` for a native suite. The model
and host entries may share an ID. The format is demonstrated in the
[repository manifest](../../stateui-tests.json).

## Time wound by hand

A window given a `TestClock` stands at the clock's time. A movement begun
in it travels only as far as the test advances the clock, so a test stops
half-way, reads, interrupts and goes on, and never waits:

```swift
import StateUI
import StateUITesting

struct PanelPage: View {
    @State private var lift = 0.0
    @State private var said = "closed"

    var body: some View {
        VStack {
            Rectangle()
                .translationY($lift)
                .accessibilityIdentifier("panel")
            Text(said)
                .accessibilityIdentifier("panel.said")
            Button("Open", policy: .ignoreWhileRunning, action: open)
                .accessibilityIdentifier("panel.open")
            Button("Stop") { try $lift.motionChannel?.stop() }
                .accessibilityIdentifier("panel.stop")
        }
    }

    private func open() async throws {
        guard let channel = $lift.motionChannel else { return }
        let result = try await channel.move(to: -240, .eased(.milliseconds(300), curve: .linear)).result()
        said = result == .reached(.animated) ? "open" : "stopped on the way"
    }
}

let clock = TestClock()
let window = try await TestWindow(clock: clock) { PanelPage() }
let panel = try window.element("panel")

try window.element("panel.open").send(.activate)
try await clock.advance(by: .milliseconds(150))
let halfWay = try panel.presentation()
assert(abs(halfWay.translation.y + 120) < 0.5)

try window.element("panel.stop").send(.activate)
try await window.flush()
let words = try window.element("panel.said").value(TextElementContract.text)
assert(words == "stopped on the way")

try await clock.advance(by: .seconds(1))
let later = try panel.presentation()
assert(abs(later.translation.y + 120) < 0.5)
try await window.close()
```

`TestWindow(clock:)` mounts the page moving no time. `send(_:)` does an act
and waits for nothing. `flush()` runs the work that is ready - the handlers
the act raised, the build they asked for - and shows it at the present
time: a movement begun stands where it began. `clock.advance(by:)` moves
the time on a display frame at a time, every ten milliseconds unless `step:`
says otherwise, with a last shorter step for what is left; `clock.now` is
how far it has come. A clock is never wound back, winds one window at a
time, and winds nothing once its window closed - each a `TestFailure`.
Closing moves no time. `perform(_:)` waits by running frames, so in a
window wound by hand it fails and names `send(_:)`.

Every movement of the page travels on that clock: a state's, a property
described anew under a `.motionLaw`, one the page sends through a binding's
channel, and a child a change moved within its stack, which a frame read
straight after the flush finds where it stood. `try $fade.motionChannel?.move(to: 0.2, .eased(.milliseconds(200),
curve: .linear))`, from 1, shows 0.6 once the clock stands at 100
milliseconds, and its result - reached, superseded by a later movement,
stopped, detached with the state's last consumer - is the page's to
hear as the clock comes to it.

A press is told in phases: `.pressDown(at:)`, `.drag(to:)`, then `.lift`
or `.cancelPress`, the press taken away as a call arriving takes it.
A point is the view's own, in the rectangle its layout put it in. Past
where it went down the press is a pan, at the speed the clock gives its
moves - twenty points in ten milliseconds is two thousand a second; let go
where it went down it is the view's tap, or a button's click.

```swift
import StateUI
import StateUITesting

struct SlidingPage: View {
    @State private var across = 0.0

    var body: some View {
        Rectangle()
            .translationX($across)
            .onPanUpdated { update in
                switch update.phase {
                case .changed: try $across.motionChannel?.move(to: update.total.x, .none)
                case .cancelled: try $across.motionChannel?.move(to: 0, .none)
                default: break
                }
            }
            .accessibilityIdentifier("slide")
    }
}

let clock = TestClock()
let window = try await TestWindow(clock: clock) { SlidingPage() }
let box = try window.element("slide")

try box.send(.pressDown(at: Point(x: 10, y: 10)))
try await clock.advance(by: .milliseconds(10))
try box.send(.drag(to: Point(x: 40, y: 10)))
try await window.flush()
let dragged = try box.presentation()
assert(dragged.translation.x == 30)

try box.send(.cancelPress)
try await window.flush()
let back = try box.presentation()
assert(back.translation.x == 0)
try await window.close()
```

`presentation()` answers a `TestPresentation`, how a view stands now - its
`opacity`, its `translation`, `scaleX`, `scaleY` and `rotation`, whether it
`takesInput` and its `accessibilityPresence` - where a movement has got it
to, while its states hold where they are going. Its `id`, a `TestViewID`, may be
kept: `window.presentation(id)` answers how that view stands later, nil
once it is off the page, and `generation` tells one mounting of a view from
the next. It reads what StateUI decided, the same on every platform, and
proves nothing of a platform's pixels. Nor does a window with no toolkit
size anything of its own: a view a layout measures
(`sizeThatFits(width:height:)`) answers nought in it but for the sizes a
`TestLayout` gives, so arithmetic of other measured sizes is proved on a
platform.
