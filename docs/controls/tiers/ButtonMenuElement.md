<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ButtonMenuElement

What a button that holds a menu has - a button's, a toolbar button's: how its menu opens, and whether the arrow saying so shows.

```swift
@State var sorted = "By name"

Text(sorted)
    .toolbar {
        Button {
            sorted = sorted == "By name" ? "By date" : "By name"
        } label: {
            Label("Sort", icon: "sort.png")
        }
            .menu {
                Button("By name") { sorted = "By name" }
                Button("By date") { sorted = "By date" }
            }
    }
```

## More commands beside one

`.menu` splits a [Button](../Button.md): a press on it is its own action, and an arrow beside it opens the rest. Use
it where one of the commands is what the user nearly always wants:

```swift
@State var said = "Not sent"

VStack {
    Button("Send") { said = "Sent" }
        .menu {
            Button("Send tomorrow") { said = "Waits for tomorrow" }
            Button("Save as a draft") { said = "A draft" }
        }
    Text(said)
}
.spacing(8)
```

A button whose press only opens the entries is a [Menu](../ButtonMenu.md), and `.showsMenuArrow(false)` takes its
arrow away where a picture says it already. Entries opened by a long press or the other mouse button are a [context
menu](../ContextMenu.md). In a menu, a button with a `.menu` becomes a submenu whose first entry is its action.

## Where platforms differ

- On a bar Android puts the menu of a split button behind the overflow, and an iPhone and an iPad open it by a held
  press with no arrow.

## Its members

Worn by: [Button](../Button.md) · [ToolbarButton](../ToolbarButton.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/ButtonMenuElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `menuOpening` | `.menu(_:)` | `MenuOpening` | How the menu opens - an arrow of its own when unsaid, a held press for a bar's button's context menu, or the click, which a `Menu` says; a button is made anew when it changes. |
| `showsMenuArrow` | `.showsMenuArrow(_:)` | `Bool` | Whether a button whose click opens its menu shows the arrow saying so; a button is made anew when it changes. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
