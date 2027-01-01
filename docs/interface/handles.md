# A handle on a control

Use a binding for a value that should stay in sync. Use a handle for a
one-time request to a specific control.

| You want | Write |
| --- | --- |
| edit a name | `TextField($name)` |
| find out whether the field has focus | [`.isFocused(into: $editing)`](../controls/tiers/FocusElement.md) |
| put the cursor in that field | `try await editor.focus()` |
| move a list to a specific item | [`try await list.scroll(to: id)`](#going-to-an-item-of-a-list) |

Keep a `Control<Target>` in `@State` so the same handle survives a rebuild.
Attach it to one control with `.control(editor)`. Pass the handle itself,
just as you do when calling `editor.focus()`.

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

Press **Edit**. If the field accepts focus, the message changes to
**Ready to type**. Remove `.control(editor)` and the request throws
`StateUIError.controlOnNoView` because the handle has no target.

To let a child issue the request, pass the handle as a plain property.
Attach it only to the field, even when the button is in another view.

```swift
struct EditButton: View {
    let field: Control<TextField>

    var body: some View {
        Button("Edit", policy: .ignoreWhileRunning) { _ = try await field.focus() }
    }
}
```

## What each handle offers

The target type determines which methods are available. For example,
`Control<TextField>` has `focus()` and `Control<Text>` doesn't. A control
can decline focus and return `false`, even when the call is valid. See
[platform differences](../controls/tiers/FocusElement.md#where-platforms-differ)
for which controls take focus and whether the window comes to the front.

| A handle on | Offers |
|---|---|
| a control that takes the keyboard | `focus()`, `unfocus()` |
| any view | `presentationSample()`, where it is drawn now; `presentationChange { … }`, which makes your writes and answers what to await until the movement they start has ended ([a change and what it started](../concepts/motion-and-channels.md#a-change-and-what-it-started)) |
| a list, `Control<ItemsView<ID>>` | `scroll(to:alignment:)` |
| a map, `Control<Map>` | `show(_:)` |
| a web view, `Control<WebView>` | `goBack()`, `goForward()`, `reload()`, `evaluateJavaScript(_:)` |
| a control of the application's own | what the application writes over `call(_:_:)` |

## Going to an item of a list

Pass the item's ID, even when the row is offscreen. The list below uses
the numbers themselves as IDs. Press **Row 500** to bring it to the top.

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

The list must contain exactly one matching row across all sections. A
missing ID throws `StateUIError.noItem`. A duplicate throws
`StateUIError.ambiguousItem` before the list moves.

When `scroll(to:)` returns, the row exists and you can request focus on a
field in it. A new scroll, a user gesture or removal of the row or list can
interrupt the request with `CancellationError`.

## Which control answers

Use one handle per target.

| The handle is pinned on | A call |
|---|---|
| no view - `.control(_:)` not written, the view not shown yet, gone, or given another handle | throws `StateUIError.controlOnNoView`; nothing is sent |
| one view | is performed on that control |
| several views | throws `StateUIError.controlOnSeveralViews`. The log reports the duplicate when the views appear. |

Two fields can edit the same `$name` and still need separate handles.
Replacing a field's handle detaches the old one. Use `.id(_:)` to preserve
the field's identity and `.control(_:)` to direct calls to it. You can use
either independently. For a custom control, `call(_:_:)` throws
`StateUIError.notAnAct` if the target doesn't support the requested action.

## The keyboard, with no handle

Use `try await window.hideOnScreenKeyboard()` to dismiss the on-screen
keyboard without identifying the active field. It returns `true` when an
input gave up the keyboard.
