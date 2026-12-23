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

Worn by: [Button](../Button.md) · [ToolbarButton](../ToolbarButton.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/ButtonMenuElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `menuOpening` | property | `MenuOpening` | adaptive |
| `showsMenuArrow` | property | `Bool` | native |
