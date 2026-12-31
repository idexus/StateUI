<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ClickElement

What a control the user chooses reports: a button, a link, a menu's entry, a toolbar's button.

```swift
@State var saved = false

Button(saved ? "Saved" : "Save") { saved = true }
```

## Choosing it

A [Button](../Button.md) takes what choosing it does in its initializer, on a page, in a menu and on a bar alike. It
is chosen by a click, a tap, its [keys](ShortcutElement.md) or a screen reader, and the one action hears them all:

```swift
@State var saved = false

Button(saved ? "Saved" : "Save") { saved = true }
```

`.onClicked` is a [Link](../Link.md)'s, whose choosing opens its address. It hears what else the click means, once
the address has been handed to the system:

```swift
@State var read = false

VStack {
    Link("Terms of use", address: "https://example.com/terms")
        .onClicked { read = true }
    Text(read ? "Opened" : "Not read yet")
}
```

A button has no `.onClicked`: write the action first, `Button("Save") { … }`. An action that awaits says what
another click does meanwhile, `Button("Save", policy: .ignoreWhileRunning)` ([when the event comes
again](../../interface/concurrency.md#when-the-event-comes-again)).

## Its members

Worn by: [Button](../Button.md) · [MenuItem](../MenuItem.md) · [ToolbarButton](../ToolbarButton.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/ClickElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `clicked` | `Button(_:action:)`, `Button(action:label:)`; `.onClicked(_:)` on a `Link` |  | The user chose it: a click, a tap, the keyboard. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
