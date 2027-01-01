# Concurrency

StateUI calls your event handlers on `MainActor`, the UI thread on each
platform. While a handler waits at `await`, another event can arrive.
For example, the user can press **Save** again before the first save
finishes. Choose what that second press should do with `policy:`.

| You want | Write |
| --- | --- |
| an action that is over at once | `Button("Add") { count += 1 }` |
| an action that waits: a request, a file, a question | `Button("Load", policy: .ignoreWhileRunning) { try await … }` |
| only the newest of many to count: a search | [`policy: .cancelPrevious`](#when-the-event-comes-again) |
| two buttons that never work at once | [one `Gate`](#one-gate-for-several) |
| work a model starts: an autosave | [`Task(gate:)`](#work-started-from-code) |
| work that goes on after its page closed | [`Task.detached`](#work-that-outlives-its-element) |
| arithmetic long enough to stop the screen | [`Task.detached { … }.value`](#work-off-the-ui-thread), on every host but the Web |
| a state written by another thread | [`$state.post(…)`](../concepts/state-and-reactivity.md#writes-from-other-threads) |
| a pause; something every second | [`Task.sleep`; a `Ticker`](#sleeping-and-ticking) |

## Event handlers

A handler with no `await` runs whole inside its event. Several handlers of one
event run in the order they are written, and a control's own state holds the
new value before the first of them starts
([hearing the user](controls-and-input.md#who-hears-a-change)). A
write of the application's own raises no user event.

A handler may throw. An error nobody catches is told in the log and ends that
run alone; the application goes on. Catch one where the user should see it:

```swift
struct Forecast: View {
    @Environment(\.application) private var application
    @State private var words = "Not asked yet"

    var body: some View {
        VStack {
            Button("Ask", policy: .ignoreWhileRunning, action: ask)
            Text(words)
        }
    }

    private func ask() async throws {
        words = "Asking"
        do {
            words = try await application.send(HTTPRequest("https://example.com/forecast")).text
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            words = "No answer. Try again."
        }
    }
}
```

`CancellationError` goes on being thrown: it says the run is no longer wanted,
and ends it quietly.

A view of yours that takes an action takes an `EventHandler`, or a
`ValueEventHandler` where the action is handed values:

```swift
struct ConfirmButton: View {
    let words: String
    let action: EventHandler

    var body: some View {
        Button(words, policy: .ignoreWhileRunning, action: action)
            .role(.primary)
    }
}
```

## When the event comes again

If the compiler says you passed an `async` function where it expected a
synchronous one, check the event's `policy:` argument. For a button,
`Button("Save") { … }` takes a synchronous action. Choose a policy to
use the asynchronous overload.

| Policy | The event that comes while a run is under way | For |
| --- | --- | --- |
| `.ignoreWhileRunning` | ignores the new event | a save, an order, a dialog |
| `.cancelPrevious` | cancels that run and starts its own | a search, a movement to a new place |
| `.waitForPrevious` | waits its turn, in the order they came | messages sent one by one |
| `.runConcurrently` | runs beside it | downloads that do not touch each other |

It is written `policy:`, after the event's own arguments:

```swift
struct Search: View {
    @State private var query = ""
    @State private var results: [String] = []

    var body: some View {
        VStack {
            SearchField($query)
                .onTextChanged(policy: .cancelPrevious) { words in
                    try await Task.sleep(for: .milliseconds(250))
                    results = words.isEmpty ? [] : ["\(words) 1", "\(words) 2"]
                }
            Text(results.joined(separator: ", "))
        }
    }
}
```

Type `abc` quickly. After a quarter of a second the example displays
`abc 1, abc 2`. Each user edit cancels the previous handler, including
its sleep. A programmatic change to `query` skips `.onTextChanged`.
To include changes made by code and test the delay with `TestClock`,
use [`.onChanged(query, debounce:policy:)`](composition-and-identity.md#waiting-for-a-pause).

Three events take no policy, even when they await: `.onCreated` and
`.onDestroying`, which come once, and `.onWindowCloseRequested`, whose second
question waits for the first one's answer.

### A run no longer wanted

A run is over when a later event cancels it under `.cancelPrevious`, or when the
view that owns the handler leaves the page. From then on its writes to a state, its
movements and its questions are refused, so a slow old answer never covers a new
one. What it awaits from the platform throws `CancellationError` at once, and a
request is cancelled. The log says each refusal once:

```text
[SUPERSEDED_RUN] a write of `results` came from a run that a later event, its
task's cancellation or its element leaving superseded; it was refused. …
```

A `Task { }` the run started is refused with it. One started with `Task(gate:)`
or `Task.detached` is not.

Everything else goes on, and is yours to check:

- **A page under a sheet or another page has not left.** Its handlers run on.
- **Another control's handler is another run**, unless both pass through [one
  gate](#one-gate-for-several).
- **A write to a plain property**, one that is no `@State`, is not refused.
- **A server may have done its work** before the request was cancelled.

Where an answer may no longer belong - after a reset, for another document - keep
a revision or an identity from before the `await` and compare it after:
[Retry a failed request once](../authoring/retry-page.md).

### A value read before an `await`

While a handler waits, others run, and may write what it read. Read the state
again after the `await`:

| Write | Not |
| --- | --- |
| `try await save(); count += 1` | `let old = count; try await save(); count = old + 1` |

The second loses what was written meanwhile. A debug build says so in the log as
it happens: *was written by a handler that read it before an `await`*.

### One gate for several

A policy gives its handler a gate of its own: two buttons with
`.ignoreWhileRunning` never hold each other back. Where several actions touch
one thing, they pass one `Gate`, kept in a state or a model. Its `isBusy` is a
state to dim a control by:

```swift
@MainActor
final class Document {
    @State var said = "Unsaved"

    func save() async throws {
        try await Task.sleep(for: .milliseconds(200))
        said = "Saved"
    }

    func delete() async throws {
        try await Task.sleep(for: .milliseconds(200))
        said = "Deleted"
    }
}

struct DocumentActions: View {
    let document: Document
    @State private var busy = Gate(.ignoreWhileRunning)

    var body: some View {
        HStack {
            Button("Save", policy: .through(busy)) { try await document.save() }
            Button("Delete", policy: .through(busy)) { try await document.delete() }
            Text(document.said)
        }
        .isEnabled(!busy.isBusy)
    }
}
```

A view that leaves ends its own runs. The other handlers sharing the gate
continue. Pass `policy: .through(busy)` directly. Creating a second gate
with `Gate(.through(busy))` copies the policy and starts an independent
group of runs, reported as `UNSHARED_GATE`.

### Work started from code

Work a model starts itself passes a gate with `Task(gate:)`, so an autosave and
a save the user asks for never run at once:

```swift
@MainActor
final class Draft {
    let saving = Gate(.ignoreWhileRunning)
    @State var saves = 0

    func save() {
        Task(gate: saving) {
            try await Task.sleep(for: .milliseconds(200))
            self.saves += 1
        }
    }
}

struct DraftActions: View {
    let draft: Draft

    var body: some View {
        Button("Save \(draft.saves)") { draft.save() }
            .isEnabled(!draft.saving.isBusy)
    }
}
```

The task belongs to the gate, not to the handler that started it, so no view
leaving ends it. Awaiting its `value` waits for the work; cancelling it ends the
work as a later event would. A task the gate lets go ends at once, its work not
done.

### Work that outlives its element

A save the user asked for before a sheet closed must not end with the sheet.
Give it a task of its own:

```swift
@MainActor
final class Notes {
    @State var saved: [String] = []

    func save(_ draft: String) async {
        try? await Task.sleep(for: .milliseconds(200))
        saved.append(draft)
    }
}

struct DraftSheet: View {
    let notes: Notes
    @Binding var shown: Bool
    @State private var draft = ""

    var body: some View {
        VStack {
            TextField($draft)
            Button("Save", action: save)
                .role(.primary)
        }
    }

    private func save() {
        let words = draft
        Task.detached { await notes.save(words) }
        shown = false
    }
}
```

Awaited in the handler instead, the save would be the sheet's run: the sheet
leaves, the write to `saved` is refused, and the log says `SUPERSEDED_RUN`.

## Work off the UI thread

While a handler works, nothing else on screen does. On every host but the Web,
work that takes longer than a frame goes to another thread, and its answer comes
back to the handler:

```swift
struct Primes: View {
    @State private var count = 0

    var body: some View {
        VStack {
            Button("Count", policy: .ignoreWhileRunning, action: countThem)
            Text("\(count) primes")
        }
    }

    private func countThem() async throws {
        count = await Task.detached {
            (2...20_000).count { number in
                !(2..<number).contains { number % $0 == 0 }
            }
        }.value
    }
}
```

A browser's page has one thread, and every Swift task of it runs there: detached
work stops the page as any other. Do it in short pieces with
`try await Task.sleep(for: .milliseconds(1))` between them, or on a server.

Reading or writing a state on another thread does not compile. Work that says
how far it has come posts to a state instead: `$done.post { $0 + 1 }`
([writes from other threads](../concepts/state-and-reactivity.md#writes-from-other-threads)).

An asynchronous function of yours stays on the thread that called it, because
every target of an application turns on one setting, which `stateui new` writes
into its manifests:

```swift quote
let settings: [SwiftSetting] = [
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"), .enableUpcomingFeature("MemberImportVisibility"),
] + hosts.map { .define($0.uppercased(), .when(traits: [$0])) }
```

Give `swiftSettings: settings` to every target you add. The second setting asks
each file to import the modules whose members it uses.

`DispatchQueue.main` runs its work on the UI thread on every native host; the Web
has none. Write `MainActor`, whose isolation the compiler checks.

## Several questions in one handler

Requests are answered in their own time, so `await` is what orders them:

```swift
struct RenameButton: View {
    @Environment(\.window) private var window
    @State private var title = "Draft"

    var body: some View {
        Button("Rename \(title)", policy: .ignoreWhileRunning, action: rename)
    }

    private func rename() async throws {
        guard let name = try await window.prompt("Rename", message: "New name", placeholder: "Name") else { return }
        title = name
        try await window.alert("Renamed", message: name)
    }
}
```

Two requests that do not depend on each other start together with `async let`.
Between two `await`s nothing else touches your states, so states that must agree
are written together there.

## Sleeping and ticking

`Task.sleep` is a pause. A loop of pauses runs late, each lap adding the time
its work took. For something regular write a `Ticker`, which keeps its beat:

```swift
struct Countdown: View {
    @State private var ticker = Ticker(every: .seconds(1), limit: 10)

    var body: some View {
        VStack {
            Text("\((ticker.limit ?? 0) - ticker.ticks)")
            Button(ticker.isRunning ? "Stop" : "Start") {
                ticker.isRunning ? ticker.stop() : ticker.start()
            }
        }
    }
}
```

Keep a ticker in `@State`, or each build makes another. A view that reads it
follows it:

| Member | What it is |
| --- | --- |
| `ticks` | how many ticks have come; read only |
| `isRunning`, `isFinished` | whether another tick is coming; whether the limit is reached |
| `interval`, `limit` | written while it runs, they hold from the next tick; `$interval` and `$limit` go to a control. An interval is a millisecond at least; no limit, `nil`, goes on until stopped |
| `start()` | begins, the first tick an interval away; a ticker at its limit counts from zero again; one running goes on as it is |
| `stop()`, `reset()` | stops and keeps the count; stops and forgets it |

A clock on the wall asks the time, `application.clock.now()`
([the host's clock](../concepts/dates-and-time.md#host-clock-and-time-zones)), and
does not count ticks.

### Work on each tick

`onTick` is run by every tick. It may await, and ticks never overlap: the next
waits for this one's work. It cannot throw, so catch an error inside it and
write it to a state. A ticker of `limit: 1` that starts itself again is a poll:

```swift
struct ServiceStatus: View {
    @State private var status = "Waiting"
    @State private var checks = 0
    @State private var poll = Ticker(every: .seconds(30), limit: 1)

    var body: some View {
        Text("\(status), checked \(checks) times")
            .onCreated {
                poll.onTick = {
                    checks += 1
                    status = "Ready"
                    poll.start()
                }
                poll.start()
            }
            .onDestroying {
                poll.stop()
                poll.onTick = nil
            }
    }
}
```

A ticker ends when nobody holds it, so one that only counts stops with its view.
One whose `onTick` reaches the view's states holds those states, and among them
itself: stop it and take the closure away in `.onDestroying`, as here. Without
that each visit to the page leaves one behind.

## See that it works

In a [test window](testing.md), `perform(_:)` waits until a handler and all it
started are done. To see what a second click does, send two without waiting:
[Retry a failed request once](../authoring/retry-page.md) does it with a reply
that comes late.
