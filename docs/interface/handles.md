# A handle on a control

What a control shows is a state. What it can only do once - take the keyboard, scroll to an item, load a page again - is
a call through its handle. Try the state first: a value, a selection, an offset and an open list each have one.

A `Control<Target>` is a handle a view keeps for one of its controls. It is kept in a state and pinned on the control
with `.control(_:)`:

```swift
struct NameForm: View {
    @State private var name = ""
    @State private var editor = Control<TextField>()
    @State private var said = ""

    var body: some View {
        VStack {
            TextField($name).control(editor)
            Button("Edit", policy: .ignoreWhileRunning) {
                said = try await editor.focus() ? "Ready to type" : "Focus declined"
            }
            Text(said)
        }
    }
}
```

The state keeps the handle while the view is on the page, so every build pins the same one. A child is handed it as a plain
property and calls through it; a model may keep one beside its state:

```swift
struct EditButton: View {
    let field: Control<TextField>

    var body: some View {
        Button("Edit", policy: .ignoreWhileRunning) { _ = try await field.focus() }
    }
}
```

## What each handle offers

The type parameter is the control's, so a handle offers only what that control can do: `focus()` exists on the
handle of a control that takes the keyboard - a field, a button, a list - never on a text or a stack. It answers
`true` when the control took the focus and `false` when it refused; a refusal is an answer, not an error. The focus
is put in the control's own window; whether a window standing behind comes to the front with it is the platform's -
Windows brings it forward, macOS, iPadOS and GNOME leave it where it is, its field holding the keyboard for when
the user turns to it.

| A handle on | Offers |
|---|---|
| a control that takes the keyboard | `focus()`, `unfocus()` |
| any view | `presentationSample()`, where it is drawn now; `presentationChange { … }`, which makes your writes and answers what to await until the movement they start has ended ([a change and what it started](../concepts/motion-and-channels.md#a-change-and-what-it-started)) |
| a list, `Control<ItemsView<ID>>` | `scroll(to:alignment:)` |
| a map, `Control<Map>` | `show(_:)` |
| a web view, `Control<WebView>` | `goBack()`, `goForward()`, `reload()`, `evaluateJavaScript(_:)` |
| a control of the application's own | what the application writes over `call(_:_:)` |

## Going to an item of a list

A list's handle names an item as the list's own items are named, in view or not:

```swift
struct NumberList: View {
    @State private var list = Control<ItemsView<Int>>()

    var body: some View {
        VStack {
            Button("Row 500", policy: .cancelPrevious) {
                try await list.scroll(to: 500, alignment: .start)
            }
            ItemsView(0..<1_000) { Text("Row \($0)") }.control(list).height(260)
        }
    }
}
```

The current list must contain exactly one matching row. A missing item throws
`StateUIError.noItem`. A repeated ID throws `StateUIError.ambiguousItem` before the list moves. The call
returns once the item is where it was asked, its row built, so the handler's next line finds it - a field in it
takes `focus()` at once. A later scroll, the user moving the list, or the item or the list leaving ends it first, and
the call throws `CancellationError`, which ends the handler quietly. Every one of
these goes through `call(_:_:)`, which takes an act of the control's contract and its arguments and answers as the
act declares; an act the pinned control does not take throws `StateUIError.notAnAct`, and nothing is sent.

## Which control answers

A handle is for one control, and a call says plainly when it has none to reach:

| The handle is pinned on | A call |
|---|---|
| no view - `.control(_:)` not written, the view not shown yet, gone, or given another handle | throws `StateUIError.controlOnNoView`; nothing is sent |
| one view | is performed on that control |
| several views | throws `StateUIError.controlOnSeveralViews`; nothing is sent. The views stay as they are, and the slip is said once as they are shown |

Giving a standing control another handle moves the answer to the new one: the first is on no view from that render
on. Two fields may show one text, each with a handle of its own - the text is shared, the handles are not. `.id(...)`
and `.control(...)` are used together, because they answer different questions: identity says which element
continues, the handle says where a call goes.

## The keyboard, with no handle

`window.hideOnScreenKeyboard()` dismisses whichever text input in the window
owns the on-screen keyboard when the application does not hold that control's
handle.
