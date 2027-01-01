# Testing an application

Use a `TestWindow` to check what a user can do and what changes on the
page. You can type in a field, press a button and inspect the resulting
text without launching a simulator. For native drawing, input methods
and assistive technology, [check the application on the platform](#what-a-test-window-cannot-show).

| You want to check | Write |
| --- | --- |
| what a button, a field or a picker does | [`try await element.perform(.activate)`](#acting) |
| what a view says or holds | [`try element.expect(TextElementContract.text, "Saved")`](#reading) |
| that something is there, or gone | [`try window.count("row.7")`](#finding-a-view) |
| that a mistake in a form puts the keyboard on its field | [`try element.hasFocus()`](#reading) |
| an answer to a question, a file, a request | [`TestResponses`](#answering-a-question-a-file-a-request) |
| what a second click does while the first still works | [`send(.activate)` twice](#acting) |
| where a movement is halfway, a drag, a throw | [a `TestClock`](#time-wound-by-hand) |
| sizes and places | [a `TestLayout`](#test-a-measured-page) |
| two windows of one scene | [`TestApplication`](#test-a-scene-with-two-windows) |
| that the page itself complained of nothing | [`window.complaints`](#what-the-page-says-by-itself) |

## Run a test in your application

An application made with `stateui new` has a test already, in
`Tests/MainPageTests.swift`. This is HelloWorld's; in an application named Notes
the module is `NotesUI`:

```swift quote
import StateUI
import StateUITesting
import XCTest
@testable import HelloWorldUI

/// The opening page used as its user uses it, in a test's window: the button counts its clicks.
@MainActor
final class MainPageTests: XCTestCase {
    func testTheButtonCountsItsClicks() async throws {
        let window = try await TestWindow(motionLaw: .none) { MainPage() }
        let button = try window.element("main.click")
        XCTAssertEqual(try button.value(TextElementContract.text), "Click me")

        try await button.perform(.activate)
        try await button.perform(.activate)

        XCTAssertEqual(try button.value(TextElementContract.text), "Clicked 2 times")
        try await window.close()
    }
}
```

Run it from the application's folder:

```bash
stateui test list
stateui test run --suite Notes
stateui test run --suite Notes --filter MainPageTests/testTheButtonCountsItsClicks
```

Use the suite identifier printed by `stateui test list`. For a standalone
app in a folder named `Notes` it's `Notes`. From the StateUI checkout
use `apps/HelloWorld` for the example above. `--filter` accepts a class
or `Class/test`. Separate multiple names with commas. Every name must
match a test. In VS Code, use **StateUI: Run Tests** or select a test in
the Testing view.

A new test is a new method, or a new file in `Tests/`: nothing lists them. See
each fail once before you trust it. Break the page, run the test, and check that
it is this test that fails.

The examples below leave the class out: each is the body of a test method.

## Finding a view

Give what a test touches an `accessibilityIdentifier`. The same name serves the
platform's own automation, and no user meets it.

| Write | Finds |
| --- | --- |
| `try window.element("note.add")` | the one view of that name; none or two fail |
| `try window.element("left").element("note")` | the one inside another |
| `try window.count("note")` | how many there are; zero is an answer |
| `try window.count("note", activeOnly: true)` | how many the user could touch now |
| `try window.element(page.name)` | the view a [handle](handles.md) of the page's is pinned on |

An element is looked for again at each use, so keep it and go on using it while
the page changes. A page covered by another is still found: count with
`activeOnly: true` to ask how many the user can touch now: a disabled one is left
out too, though it shows.

## Acting

Both `perform(_:)` and `send(_:)` take a `UserAction`, such as `.activate`
or `.type("Ada")`. Choose when the test should continue.

- Use `try await element.perform(.activate)` to wait for the handler,
  the work it awaits and the resulting page updates.
- Use `try element.send(.activate)` to continue immediately. For two
  quick clicks, send the action twice, then call `try await window.flush()`
  to process pending input.

| Act | What the user does |
| --- | --- |
| `.activate` | clicks a button, a link, a row of a list, an entry of a menu |
| `.tap(count: 2)` | taps so many times |
| `.toggle` | turns a switch or a box |
| `.type("Ada")` | leaves the field holding `Ada`, whatever it held before |
| `.selectText(TextSelection(start: 0, count: 2))` | selects text; `count: 0` puts the caret |
| `.submit`, `.focus` | presses Return in a field; puts the keyboard on a view |
| `.slide(to: 0.5)`, `.step(up: true)` | moves a slider; presses a stepper |
| `.choose("Week")` | picks from a picker, by the words it shows |
| `.pickDate(…)`, `.pickTime(…)`, `.pickColor(…)` | picks a day, a time, a color |
| `.performAccessibilityAction("Clear")`, `.adjust(.increment)` | acts through a screen reader |
| `.pressDown(at:)`, `.drag(to:)`, `.lift`, `.cancelPress` | [a press, phase by phase](#time-wound-by-hand) |

```swift
import StateUI
import StateUITesting

struct AddNote: View {
    @State private var words = ""
    @State private var notes: [String] = []

    var body: some View {
        VStack {
            TextField($words)
                .accessibilityIdentifier("words")
            Button("Add", action: add)
                .isEnabled(!words.isEmpty)
                .keyboardShortcut("n")
                .accessibilityIdentifier("add")
            Text(notes.joined(separator: ", "))
                .accessibilityIdentifier("notes")
        }
    }

    private func add() {
        notes.append(words)
        words = ""
    }
}

let window = try await TestWindow(motionLaw: .none) { AddNote() }
let add = try window.element("add")
try add.expect(EnabledElementContract.isEnabled, false)

try await window.element("words").perform(.type("Milk"))
try await add.perform(.activate)
try await window.element("words").perform(.type("Bread"))
try await window.perform(KeyPress("n", modifiers: .primary))

try window.element("notes").expect(TextElementContract.text, "Milk, Bread")
try await window.close()
```

- **The window acts as the user can.** A click on a disabled button, words typed
  into a read-only field, a day the calendar leaves out: each fails the test and
  says why.
- **A key goes to the window:** `window.perform(KeyPress(.return))`. An arrow
  moves a list's selection, a shortcut presses its button, and a key nothing
  takes fails the test. Letters are typed with `.type`.
- **`motionLaw: .none`** shows each change at once. Write it unless the test is
  about movement.
- **The wait belongs to the action.** Work the page started earlier,
  such as a request on appearance, can still be running. An action
  that takes longer than ten seconds fails the test.
- **Resuming a continuation in the test can race the assertion.** Let
  the action resume the continuation and await the result. Then
  `perform` can wait for the page to reflect it.

## Reading

| Write | Answers |
| --- | --- |
| `try element.expect(TextElementContract.text, "Saved")` | nothing, or fails with both values |
| `try element.value(ToggleElementContract.isOn)` | the value, `nil` where the view holds none |
| `try element.hasFocus()` | whether the keyboard is on this very view |
| `try element.presentation()` | how it shows on the page: its opacity, where it moved, whether it takes input |

A member is named by the contract that declares it: `TextElementContract.text`,
`EnabledElementContract.isEnabled`, `TextInputContract.selection`,
`VisualElementContract.accessibilityValue`. Each control's page lists its
members by those names, and `stateui explain Toggle` prints them.

A failed expectation says the step, the view, the member and both values:

```text
Step 4, the view "notes", TextElement.text expected Optional("Milk"), got Optional("")
```

To check that a form asks for the field in error, press its Save button and read
`hasFocus()` on the field. `perform(.focus)` would put the keyboard there
yourself and hide that the form does not
([focus the first invalid field](../authoring/validated-form.md)).

### What a failure means

Each failure is a `TestFailure`. Its words name the view, and its `code`, where it
has one, says which kind:

| Code | Look for |
| --- | --- |
| `.notFound` | the identifier, or a branch that is not shown |
| `.ambiguous` | the same identifier on two views, often on two rows |
| `.inactive` | a disabled view, one that ignores input, or one behind a sheet or another page |
| `.unsupportedAction` | an act this view does not take, such as a toggle of a text |
| `.mismatch` | the value: an expectation did not hold |
| `.handlerFailed` | an error a handler threw and nobody caught |
| `.windowClosed` | a window closed, or replaced by a newer one |

## Answering a question, a file, a request

A test window has no user to ask and no server. `TestResponses` answers in their
place, in order, each once. It reaches the window in a `TestConfiguration`:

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
replies.confirm { question in
    assert(question.title == "Remove?")
    return false
}
let window = try await TestWindow(configuration: .init(responses: replies), motionLaw: .none) { QuestionPage() }
try await window.element("remove").perform(.activate)
try window.element("status").expect(TextElementContract.text, "Draft")
try await window.close()
```

| The page calls | The test answers with |
| --- | --- |
| `window.confirm` | `replies.confirm { _ in true }` |
| `window.chooseAction` | `replies.chooseAction { _ in 0 }`, a place among its choices, or `nil` |
| `window.openFile`, `openFiles` | `replies.openFiles { _ in [TestResponses.file(named: "a.txt")] }` |
| `window.share` | `replies.share { _ in .cancelled }` |
| `window.saveFile` | `replies.saveFile { _ in nil }` |
| `application.send` | `replies.send { _ in HTTPResponse(status: 500) }` |

Use `TestResponses.file(named:)` for a name alone. To exercise `read()` or
`read(atMost:)`, give the script the bytes before answering the dialog.

```swift
import StateUI
import StateUITesting

var replies = TestResponses()
let note = replies.file(named: "a.txt", contents: Array("Hello".utf8))
replies.openFiles { _ in [note] }
```

Reads use the registered contents without consuming another reply. The script
has no filesystem access. Test replacement and launching on a platform.

Throw in an answer to play a failure. A question out of order fails the act, and
an answer nobody asked for fails `close()`. An `alert`, a `prompt`
and [the application's own acts](extending.md#host-extension-actions) have no
answer here: they throw `StateUIError.notPerformed`, so check what follows them
on a platform. A reply that comes late is in
[Retry a failed request once](../authoring/retry-page.md).

## Closing a window

`try await window.close()` takes the page away and waits for its
`.onDisappearing` and `.onDestroying`. End each test with it: it is also where
an unused answer is told. A new test window closes the last one by itself.

`try await window.requestClose()` asks as the user does, with the close button
or the system's Back, and answers whether the window closed. It is how to test
[a page that asks before it closes](application-and-sessions.md#asking-before-a-window-closes):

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

`TestApplication` runs a whole application and opens windows of its
`WindowGroup` with no kind. Each is a `TestApplicationWindow`, which finds views
in itself alone:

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

## What the page says by itself

An uncaught error in an action fails that action. Always call `try await
window.close()`. It waits for teardown and reports outstanding errors from
the page, including its appearance and farewell. Unexpected coded
[complaints](composition-and-identity.md#complaints) also fail close.
A test that deliberately causes a refusal acknowledges it by code.

```swift
import StateUI
import StateUITesting

let window = try await TestWindow(motionLaw: .none) {
    Menu("Share") {
        Button("Mail") {}
    }
    .contextMenu { Button("Pin") {} }
}
try window.expectComplaint(.unsupportedContext)
try window.checkForUnhandledErrors()
try await window.close()
```

`complaints` holds this window's own, from its first build on, whatever the log
has said before. Reading the history acknowledges nothing. Each
`expectComplaint(_:)` matches one existing occurrence and throws if missing.
For a throwing handler, `checkForUnhandledErrors()` reports outstanding
errors early. Each handler error is reported once. Messages without codes
remain informational. Releasing a window without awaiting close cannot
report teardown failures.

## Test a measured page

No platform measures in a test window, so a test that needs sizes says them.
`TestLayout` gives the window's room and the size of each view that has one of
its own. Stacks, wrapping ones too, grids, `ZStack`s and a `Layout` of your own
place them by the same arithmetic as on every platform:

```swift
import StateUI
import StateUITesting

var layout = TestLayout(size: Size(width: 320, height: 640))
layout.measure("name") { _ in
    TestMeasure(size: Size(width: 112, height: 32), firstBaseline: 22)
}
let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
    VStack { Text("Ada").accessibilityIdentifier("name") }
        .accessibilityIdentifier("card")
}
let name = try window.element("card").element("name")
let before = try name.presentation().generation
try await window.resize(to: Size(width: 640, height: 320))

let frame = try name.frame()
let after = try name.presentation().generation
assert(frame.height == 32)
assert(before == after)
try await window.close()
```

`frame()` is where the view was placed, in the window's coordinates. A grid's cell
or a child that fills its room has a frame with no measure of its own; give a
measure where the layout asks a view for its natural size. Asking fails, and says
why, where nothing placed the view, or where it is in a list's row nothing measures.
A split's division of its room is a platform's: test it there. `generation` is the same number while a view goes on, so two
equal readings prove it was not made anew.

A list needs room of its own, a height or a bounded parent, and its rows a
height or a `TestLayout` measure. It builds the rows in sight and a few beyond.

**A drag within the application:** `try await source.drag(to: target, at: .end)`
presses, moves and lets go. `TestDropPoint` is `.center`, an edge, or an exact
`.point(…)`; the `TestDropResult` is `.delivered`, `.refused` or `.cancelled`.
What the drop did, read from the page.

## Time wound by hand

A `TestClock` controls `Ticker` started in a window handler and `onChanged` debounce.
Ticks run at their deadlines even if a single step passes several of them.
An advance returns once every handler and every tick it woke has run, however
busy the machine.
Closing the window cancels its pending delays. Send input and call `flush()`
to deliver it without advancing time. For a 300 ms delay, an advance of
299 ms makes no request. The next millisecond admits the latest change.
Input already sent takes priority before the clock advances. Application
tasks that use `Task.sleep` still use real time.

A window given a `TestClock` stays still until the test moves the time, so a
test can stop halfway through a movement, look, and interrupt it:

```swift
import StateUI
import StateUITesting

struct PanelPage: View {
    @State private var lift = 0.0
    @State private var said = "closed"

    var body: some View {
        VStack {
            Rectangle()
                .fill(.steelBlue)
                .height(64)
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
        said = result == .reached ? "open" : "stopped on the way"
    }
}

let clock = TestClock()
let window = try await TestWindow(clock: clock) { PanelPage() }
let panel = try window.element("panel")

try window.element("panel.open").send(.activate)
try await clock.advance(by: .milliseconds(150))
let halfway = try panel.presentation().translation.y
assert(abs(halfway + 120) < 0.5)

try window.element("panel.stop").send(.activate)
try await window.flush()
try window.element("panel.said").expect(TextElementContract.text, "stopped on the way")
try await window.close()
```

| Write | It |
| --- | --- |
| `try element.send(…)` | acts and waits for nothing |
| `try await window.flush()` | runs what is ready and shows it, no time passing |
| `try await clock.advance(by:)` | moves the time on, a frame every ten milliseconds unless `step:` says otherwise |

`perform(_:)` waits by letting time pass, so in such a window it fails and names
`send(_:)`. The state holds where it is going all the while; `presentation()`
answers where the view is now, a `TestPresentation`: `opacity`,
`translation`, `scaleX`, `scaleY`, `rotation`, `takesInput`. Keep its `id`, a
`TestViewID`, to ask later with `window.presentation(id)`, which is `nil` once
the view is gone.

A press is told in phases. Its points are the view's own, and its speed is what
the clock says of its moves:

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
let dragged = try box.presentation().translation.x
assert(dragged == 30)

try box.send(.cancelPress)
try await window.flush()
let back = try box.presentation().translation.x
assert(back == 0)
try await window.close()
```

`.lift` lets go: a throw, at that speed, or a tap where nothing moved.
`.cancelPress` takes the press away, as a call arriving does.

## Repeat a scenario

A `TestScenario` is a page and its steps as one value, to be run again and again
from a fresh page, or by several tests:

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

Each `TestStep` is an act or an expectation. The first that fails ends the run
and is named by its number.

### Select a registered scenario

A scenario registered in the project's `stateui-tests.json` can be run by name,
and its outcome compared before and after a change:

```bash
stateui preview --list
stateui preview --scenario main.click
stateui preview --scenario main.click --format json > before.json
stateui preview --scenario main.click --compare before.json
```

An application has no such file until it registers one. Once it is beside
`Package.swift`, `stateui test list` finds the suites it names and no others, so
name the application's own as well:

```json
{
  "schemaVersion": 1,
  "suites": [{ "id": "Notes", "runner": "swiftpm", "package": "." }],
  "scenarios": [{
    "id": "main.click",
    "intent": "Count the clicks of the button.",
    "initial": "The first page, never clicked.",
    "suite": "Notes",
    "test": "MainPageTests/testTheButtonCountsItsClicks"
  }]
}
```

`test` is the one test that plays it. `start`, optional, names a test of the
first state alone, run with `--mode start`. `host` says a scenario runs on that
platform. Each run begins anew, so run it again after each change.

## What a test window cannot show

It shows what your page decides, the same on every platform. It draws nothing,
measures no words, and has no input method, no screen reader and no window
manager. So run the application for what the eye judges, for a hardware
keyboard and a finger, and for what the platform itself does. What each platform
does with a member is proved by the library's own tests, on its
[control's page](../controls/README.md).

A test window's device is set to UTC, wherever the test runs.
