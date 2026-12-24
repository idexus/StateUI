<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# SessionElement

What a scene and a window report of the user's attention: coming to the front, leaving it, going out of sight.

```swift
struct StatusPage: View {
    @Environment(\.window) private var window

    var body: some View {
        Text(window.phase == .active ? "In front" : "Behind")
    }
}
```

## In use, in sight, or neither

A window and a scene say how the user sees them as a phase, which a view reads from the environment. There is no
handler to write on the window: follow the state.

```swift
struct Clock: View {
    @Environment(\.window) private var window
    @State private var note = ""
    @State private var saved = ""

    var body: some View {
        VStack {
            TextField($note).placeholder("A note")
            Text(window.phase == .active ? "In use" : "Behind another window")
            Text("Kept: \(saved)")
        }
        .spacing(8)
        .onChanged(window.phase) { _, phase in
            if phase == .background { saved = note }
        }
    }
}
```

| Phase | The window is |
| --- | --- |
| `.active` | in use |
| `.inactive` | in sight, with another in front |
| `.background` | minimized, hidden, not made yet or going away |

Save as it goes to the background: nothing promises that it comes back. `\.scene` and `\.application` have a phase
each, and [phases](../../interface/application-and-sessions.md#phases) says how the three follow one another. A page
covered by another page is no phase: it hears `.onDisappearing` ([Page](../Page.md)).

## Where platforms differ

- On GNOME a minimized window is not told that it is, so its phase stays as it was.

## Its members

Worn by: [Scene](../Scene.md) · [Window](../Window.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/SessionElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `activated` |  |  | It came to the front. |
| `deactivated` |  |  | It is showing behind another. |
| `stopped` |  |  | It went out of sight. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
