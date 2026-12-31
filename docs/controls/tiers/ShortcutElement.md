<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ShortcutElement

The keys that choose an element from the keyboard while its window is in front: a button, a menu's or a toolbar's item.

```swift
Button("Save") { print("saved") }
    .keyboardShortcut("s")
```

## Keys for a command

`.keyboardShortcut("s")` presses the button from the keyboard while its window is in front: Command and S on Apple's
platforms, Control and S elsewhere. Say more keys with `modifiers:`, and none for a bare key:

```swift
struct Editor: View {
    @State private var text = ""
    @State private var saves = 0
    @State private var preview = false

    var body: some View {
        VStack {
            TextEditor($text).height(120)
            Text(preview ? "Preview, saved \(saves) times" : "Saved \(saves) times")
        }
        .toolbar {
            Button("Save") { saves += 1 }
                .keyboardShortcut("s")
            Toggle("Preview", isOn: $preview)
                .keyboardShortcut("p", modifiers: [.primary, .shift])
            Button("Refresh") { text = "" }
                .keyboardShortcut(.f5, modifiers: [])
        }
    }
}
```

`.primary` is Command or Control, whichever the platform uses, and is held unless you say otherwise; `.shift` and
`.alt` add to it. A shortcut works in sight of the user: a disabled button and one on a page beneath another take
none.

## Two alike, and keys already taken

- Two controls may state the same keys: the one nearest the field in use takes them, so each of two panels can have
  its own Save. Where neither is nearer, the log says so and you cannot tell which acts.
- An entry of a context menu shows its keys and does not answer them. Put the command in the menu bar or on a bar
  too.
- A bare key is a field's while the user types in it.
- Return and Escape come by a [button's role](../../interface/keyboard.md#a-buttons-role), `.primary` and `.cancel`.

[A shortcut](../../interface/keyboard.md#a-shortcut) has the whole of it. Keys heard while typing are a field's own
([KeyboardElement](KeyboardElement.md)).

## Where platforms differ

- On iPhone and iPad the system handles menu bar shortcuts. The iPhone also lists the commands in More.

## Its members

Worn by: [Button](../Button.md) · [MenuItem](../MenuItem.md) · [MenuToggle](../MenuToggle.md) · [Toggle](../Toggle.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarToggle](../ToolbarToggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/ShortcutElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `keyboardShortcut` | `.keyboardShortcut(_:modifiers:)` | `KeyboardShortcut` | The keys that choose the element from the keyboard while its window is in front. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
