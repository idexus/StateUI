# Composition and identity

When a parent builds again it can create a new Swift value for a child.
StateUI uses the child's **identity** to decide whether to keep its state.
For example, a row can keep an unfinished edit when it moves up a list.

| You want | Write |
| --- | --- |
| a part of a screen with a name | [a `struct` that is a `View`](#a-view-of-your-own) |
| to change its look from outside | [a modifier answering `Self`](#a-view-of-your-own) |
| a view that holds what the caller writes in its braces | [a `@ViewBuilder` closure](#a-view-of-your-own) |
| a view for each item | `ForEach(items, id: \.id) { … }` |
| a view that starts afresh for another record | [`.id(record.id)`, written where the view is used](#identity-which-view-goes-on) |
| a view moved to another place, its state kept | [`.identityScope(keeping:)`](#identity-across-layouts) |
| something done as a view comes, or leaves | [`.onCreated`, `.onDestroying`](#element-lifetime) |
| something done when a value changes, whoever changed it | [`.onChanged(value)`](#reacting-to-a-changed-value) |
| to know why a view was built, or what the library refused | [`debugInfo()`, the inspector, the log](#build-diagnostics) |

## A view of your own

A `View` says what it is made of in its `body`. What it is for goes into its
initializer; what may be left out is a modifier that answers a changed copy:

```swift
struct StatusBadge: View {
    let title: String
    private var color = Color.gray

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        HStack {
            Ellipse().fill(color).width(8).height(8)
            Text(title)
        }
        .spacing(8)
    }

    func color(_ value: Color) -> Self {
        var copy = self
        copy.color = value
        return copy
    }
}

VStack {
    StatusBadge("Draft")
    StatusBadge("Published").color(.green).margin(12)
}
```

Write its own modifiers before the ones every view has: `.margin(12)` answers a
view that is no longer a `StatusBadge`, so `.margin(12).color(.green)` does not
compile. A modifier of one control, such as a button's `.role`, belongs inside
the `body`, on that control.

What it needs from its owner it takes in one of three ways:

| It needs | Declare |
| --- | --- |
| to show a value | `let title: String` |
| to follow or edit the owner's value directly | [`@Binding var title: String`](../concepts/state-and-reactivity.md#borrowing-with-binding), given `$title` |
| to tell its owner something | `let onSave: () -> Void`, or an [`EventHandler`](concurrency.md#event-handlers) where the action may await |

Inside the child, `Text($title)` follows the binding, `TextField($title)`
also edits it, and `Text(title.uppercased())` reads it during the build.
The parent can pass the same binding to all three.

Use a builder for a view that wraps content supplied by its caller.

```swift
struct Card<Content: Views>: View {
    let title: String
    let content: () -> Content

    init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    var body: some View {
        VStack {
            Text(title).font(.weight(.bold))
            VStack(content: content)
        }
        .spacing(8)
        .padding(16)
    }
}

Card("Account") {
    Text("Ada Lovelace")
    Text("ada@example.com")
}
```

A view of your own adds nothing to the screen: only what its `body` holds
is there. So split a long `body` freely.

## What is built again

When a state changes, StateUI schedules the view bodies and content
closures that read its value during their last build. Where you read it
determines how much code runs again.

| Where the state is read | What is built again |
| --- | --- |
| in a view's `body`, before a container's content closure | that `body` |
| only inside a container's content closure, such as an `HStack`'s | that container's content |
| only passed to a property, as in `.opacity($fade)` | the property updates directly, with no build |
| only in a button's action | the read creates no build dependency |

When a `body` is built again, each view of yours inside it is built only if it
was given something new. Values are compared with `==`, objects by identity, a
`@Binding` by the state it lends. A closure cannot be compared, so a view given
one is built each time its owner is. A view is never left out by mistake: what
cannot be compared counts as new.

For a frequently changing value, [move the read](../concepts/state-and-reactivity.md#selecting-a-reactive-path)
into the smallest closure that needs it. A binding can skip the build
when the property accepts it directly. The host still lays out and draws
the result as needed.

## Identity: which view goes on

When a view keeps its identity, it can retain its `@State`, focus, caret
and scroll position. StateUI matches a view to the previous build using
the first applicable rule below.

1. the `.id(…)` written on it;
2. its item in a `ForEach` or an `ItemsView`;
3. where it is written: which statement, which branch of an `if`.

Write `.id` where the view is used. Another `id` is another view, which starts
afresh:

```swift
struct FileName: View {
    let path: String
    @State private var name = ""

    var body: some View {
        VStack {
            TextField($name).placeholder("A name for \(path)")
            Text(name.isEmpty ? "No name yet" : name)
        }
    }
}

struct FilePage: View {
    @State private var path = "notes.txt"

    var body: some View {
        VStack {
            Button("The other file") { path = path == "notes.txt" ? "plan.txt" : "notes.txt" }
            FileName(path: path).id(path)
        }
    }
}
```

Without `.id(path)` the same view goes on, and shows the name typed for the
first file under the second. Written on the `VStack` inside `FileName`, it
changes nothing: the view was already found by where its owner wrote it.

An id is any `Hashable` value, unique among the views beside it, and the same
for as long as the view means the same thing. Two alike are said in the log,
`[REPEATED_IDENTITY]`, and told apart by their place.

`.id` is not the name a test or automation finds the view by, which is
`.accessibilityIdentifier`, nor a way to call it, which is a
[handle](handles.md).

### Builders and conditional identity

A view keeps its place while an `if` before it comes and goes. The field here
keeps its words, its focus and its caret as the greeting appears:

```swift
@State var signedIn = false
@State var search = ""

VStack {
    if signedIn {
        Text("Welcome")
    }
    TextField($search)
    Toggle("Signed in", isOn: $signedIn)
}
```

An `if` and its `else` are two places, so passing from one to the other makes a
new view, even where both hold the same control. To keep one control, write it
once and change its value: `TextField($search).isEnabled(!locked)`, never one
field in each branch.

A plain `for` does not compile among views. `ForEach` gives each view the
identity of its item, so a list that loses or reorders items keeps the state of
the rest:

```swift
struct Track {
    let id: Int
    let title: String
}

struct Tracks: View {
    @State private var tracks = [Track(id: 1, title: "Dawn"), Track(id: 2, title: "Dusk")]

    var body: some View {
        VStack {
            ForEach(tracks, id: \.id) { track in
                Text(track.title)
            }
            Button("Turn over") { tracks.reverse() }
        }
    }
}
```

Items that are `Hashable` and never alike need no `id:`. An index as the
identity, `id: \.offset`, gives a row the state of whichever item is there
now.

`AnyView` holds a view of any type, for a program that chooses among several
kept together:

```swift
let samples: [String: AnyView] = [
    "Text": AnyView(Text("Hello")),
    "Spinner": AnyView(Spinner(true)),
]

VStack {
    samples["Spinner"] ?? AnyView(Text("None"))
}
```

Where an `if` or a `switch` can say it, write that: the compiler then knows what
is there.

### State follows identity

A view's `@State` lives while the view goes on: the same identity and the same
type. A row moved in its list keeps it. A row removed loses it, and one that
comes back later under the same `id` starts from the first value. Keep what must
survive in the owner's state, in a model, or
[until the next launch](../concepts/state-and-reactivity.md#persistent-state).

### Identity across layouts

An `.id` holds among the views of one container. To move a view from one
container to another with its state, give it the same `.id` in both places and
reserve that id on a view around them, with `.identityScope(keeping:)`:

```swift
struct Counter: View {
    @State private var count = 0

    var body: some View {
        Button("Count \(count)") { count += 1 }
    }
}

struct MovingCounter: View {
    @State private var onRight = false

    var body: some View {
        VStack {
            Toggle("On the right", isOn: $onRight)
            HStack {
                VStack {
                    if !onRight { Counter().id("counter") }
                }
                Grid {
                    if onRight { Counter().id("counter") }
                }
            }
            .identityScope(keeping: ["counter"])
        }
    }
}
```

Press the counter, then move it: the count goes with it, and so do focus and
selection. Without the scope it starts from zero on the other side.

- The scope is on one view that stays, around both places, and inside a
  page. On a `NavigationStack`, a `TabView` or a `SidebarView` it is left out,
  which the log says.
- Show an id in one place at a time. The second is left out, and the log says
  *an identity scope shows the identity "counter" in two places*.
- A scope on each side would give each side a counter of its own.
- On the Web a move can empty a field's undo, and a browser with no `moveBefore`
  loads a moved `WebView`'s document again. Keep what must not be lost in a
  state of yours, saved as the user writes.
- Write the view's sheet, popover, `.onCreated`, `.onDestroying`, `.onChanged` and
  `.onHostEvent` alike in both places. A list, or a view whose `body` chooses with an
  `if`, starts anew where one place has them and the other none.

**While an id stays in `keeping:`, a view shown once stays alive, shown or not.**
So tabs keep what was typed in them when the scope is given every open tab, and
closing one takes its id away:

```swift
struct TabNote: View {
    let title: String
    @State private var words = ""

    var body: some View {
        TextEditor($words).placeholder("Notes on \(title)")
    }
}

struct OpenTabs: View {
    @State private var open = ["Plan", "Ideas"]
    @State private var shown = "Plan"

    var body: some View {
        VStack {
            Picker(open, selection: $shown).kind(.segmented)
            VStack {
                if open.contains(shown) { TabNote(title: shown).id(shown) }
            }
            .identityScope(keeping: open)
            Button("Close \(shown)", action: close)
        }
    }

    private func close() {
        open.removeAll { $0 == shown }
        shown = open.first ?? ""
    }
}
```

A hidden view takes no input. An item of a toolbar is kept by no scope. Pages
the user switches between are a [`TabView`](../controls/TabView.md), which keeps
them by itself.

## Element lifetime

`.onCreated` runs once as the view first comes to the page, `.onDestroying`
once as it leaves for good:

```swift
@State var visible = true
@State var log: [String] = []

VStack {
    Button(visible ? "Hide" : "Show") { visible.toggle() }
    if visible {
        Text("Draft")
            .onCreated { log.append("created") }
            .onDestroying { log.append("destroying") }
    }
    Text(log.joined(separator: ", "))
}
```

- Press **Hide**, then **Show**. The log reads `created, destroying, created`.
  Rebuilding the view or hiding it with `.isVisible(false)` keeps its
  identity and triggers neither event.
- Both handlers can access state and environment. Use `.onDestroying` to
  save changes or stop work the view started.
- Both may await and take no policy. An `.onCreated` still waiting as its view
  leaves is cancelled; an `.onDestroying` runs to its end.
- A page covered by another has not left. For a page shown and covered, write
  [`.onAppearing` and `.onDisappearing`](navigation-and-presentation.md#coming-and-going).

## Reacting to a changed value

`.onChanged(step)` reads `step` during the build. Even if every control
uses `$step`, this read makes the enclosing closure run again when `step` changes.
When the value differs from the previous build, the handler runs.
It can take the old and new values or no arguments.

```swift
struct Steps: View {
    @State private var step = 0
    @State private var direction = "nowhere"

    var body: some View {
        VStack {
            Stepper($step.convert { Double($0) } back: { Int($0) })
            Text("Step \(step), \(direction)")
                .onChanged(step) { old, new in
                    direction = new > old ? "forward" : "back"
                }
        }
    }
}
```

| When to run | Write |
| --- | --- |
| the user alone | the control's own event, such as `.onTextChanged` |
| the user and the application alike | `.onChanged(value)` |
| when the user confirms an entry | [`.onSubmitted`](../controls/tiers/SubmitElement.md) on `TextField` or `SearchField` |

It does not run for the first value: write `.onCreated` for that. A handler that
awaits names a [policy](concurrency.md#when-the-event-comes-again),
`.onChanged(query, policy: .cancelPrevious)`. A handler that writes the value it
watches must stop somewhere, or it runs for ever.

### Waiting for a pause

Show local matches immediately. Delay an expensive lookup until changes stop.
A new edit restarts the delay. Removing the view cancels the pending work.
The gate policy controls the handler once the interval ends. With
`.cancelPrevious`, the next edit also cancels this watch's active work.

```swift
struct SearchAfterTyping: View {
    @State private var query = ""
    @State private var submitted = ""

    var body: some View {
        VStack {
            SearchField($query)
                .onChanged(query, debounce: .milliseconds(300), policy: .cancelPrevious) { _, text in
                    submitted = text
                }
            Text(submitted)
        }
    }
}
```

Type several letters together. Only the last text appears below the search field.

### What outlives a branch

What is written on a view inside an `if` lasts as long as that branch. To watch
across both branches, write it on a view around them. `ViewScope` is that view,
with no place on the screen of its own:

```swift
struct AccountPage: View {
    @State private var signedIn = false
    @State private var showsHelp = false
    @State private var changes = 0

    var body: some View {
        ViewScope {
            if signedIn {
                Button("Sign out, \(changes) changes") { signedIn = false }
            } else {
                Button("Sign in") { signedIn = true }
            }
        }
        .onChanged(signedIn) { changes += 1 }
        .sheet(isPresented: $showsHelp) { Text("Help") }
        .toolbar { Button("Help") { showsHelp = true } }
    }
}
```

On such a view, and on a view of your own whose `body` is an `if` with an
`else`, `.onChanged`, `.onCreated`, `.onDestroying`, `.onHostEvent`, `.sheet`
and `.popover` go on as the branch changes, so an open sheet stays open. A look,
such as a margin, is the shown branch's.

## Build diagnostics

| You want to know | Look at |
| --- | --- |
| why this view was built, and how often | `Text(debugInfo())` in its `body` |
| what each change built, and what it cost | the inspector |
| the same as text, from the first build, or on a device | `STATEUI_INSPECT=1` |
| whether a page that left was let go | `STATEUI_TALLY=1` |
| what the library was handed and could not use | [its complaints](#complaints) |

`debugInfo()` answers words such as *BuildProbe: 3 builds, for count*:

```swift
struct BuildProbe: View {
    @State private var count = 0

    var body: some View {
        VStack {
            Text(debugInfo())
            Button("Build again, \(count)") { count += 1 }
        }
    }
}
```

The inspector lists every pass: what was written, which views were built or left
as they were, how long Swift and the platform took, and the complaints. It opens
from a button of yours, and a scene can give it a window of its own:

```swift
struct EditorPage: View {
    @Environment(\.window) private var window
    @State private var text = ""

    var body: some View {
        TextEditor($text)
            .toolbar { Button("Inspect") { window.toggleDebugInspector() } }
    }
}

struct EditorScene: Scene {
    var body: some Scene {
        WindowGroup { EditorPage() }
        Window(.debugInspector) { DebugInspector() }
    }
}
```

`window.debugInspector` places it: `.bottom`, `.side`, or `.window`, the scene's
own window where the platform opens one, and nil hides it.

`stateui run` hands every `STATEUI_` variable of the shell to the application,
on a device too:

```bash
STATEUI_TALLY=1 stateui run --host appkit
```

The tally prints a line as each change is shown: controls made and kept, views
alive, handlers still running. Open a page and leave it twice; the count of
views alive comes back to the same number. A platform may let a page go a
moment after its transition, so read the line of the change after it.

### Complaints

What the library was handed and cannot use, it says once and goes on: a carousel's
fade of 1.4, two views with one identity, a write by a run no longer wanted. The
words are in the platform's log, or on the standard output, and in the
inspector. Read them while you build: the mistake that does nothing is said
there. A refused write leaves the original owner in control.

A complaint is its code in brackets, where it has one, and its words: the code
stays the same from version to version, and the words may be mended.

| Code | It says | Do |
| --- | --- | --- |
| `REPEATED_IDENTITY` | two views side by side have one identity | give each its own, with `id:` or `.id` |
| `EMPTY_VIEWPORT` | a list with rows has no room, or a debug build of `Adaptive` is waiting for a dimension | give the [list](../controls/ItemsView.md) room or [choose the available axis](layout.md#first-measurement-and-state) for `Adaptive` |
| `UNSUPPORTED_CONTEXT` | something is written where it cannot be shown: a context menu on a `Menu`, `.collapses(_:)` on a search field off a bar, a view no bar shows in a `.toolbar` | the words name what was left out, and where it belongs |
| `SUPERSEDED_RUN` | a write came from a [run no longer wanted](concurrency.md#a-run-no-longer-wanted) | give work that must outlive its view a task of its own |
| `ELEMENT_GONE` | `$rows[3]` names a row the list no longer has | hand on the row's own state, or find it by its identity ([editing a record](../concepts/state-and-reactivity.md#editing-a-record-three-ways)) |
| `UNSHARED_GATE` | a new gate copies another gate's rule and runs independently | pass `policy: .through(existing)` directly to the [handlers](concurrency.md#one-gate-for-several) |
| `UNDECLARED_MEMBER` | an element cannot receive this member or type | declare it on the contract the element wears and use the declared member |
| `CONFLICTING_STATE_KEY` | two value types claim one [key](../concepts/state-and-reactivity.md#persistent-state) in one store or scene | share the typed key or give each type its own name |
| `UNREADABLE_STATE` | an existing value cannot be decoded | check the saved format before writing a replacement |
| `STATE_WRITE_REFUSED` | code tried to change state in a read-only context | move the write to an event handler |
| `HANDLER_FAILED` | in a test, a handler threw and nobody caught it | [read the window's complaints](testing.md#what-the-page-says-by-itself) |

One mistake is said, and then stops the page from being built again:
`A view writes state while it is being built`. Look for an assignment in a `body`,
or in a function it calls, and move it to a handler. After several builds in a row
the error `StateUIError.writesWhileBuilding` is reported and the change dropped.

An application can send them to a log or a crash reporter of its own:

```swift
struct LoggingApp: Application {
    init() {
        Complaints.route { complaint in
            print("[StateUI] \(complaint)")
        }
    }

    var body: some Scene { WindowGroup { Text("Hello") } }
}
```

Each is a `Complaint` with a `message` and a `code`, called on the thread that
complained. Compare the code, `complaint.code == .repeatedIdentity`, and do not
`switch` over it: the library comes to name more. `Complaints.route(to: nil)`
sends them back to the platform's log.
