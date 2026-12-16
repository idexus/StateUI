<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ActionElement

What an item that acts has - a menu's entry, a toolbar's button: what choosing it does, and how the platform marks it.

```swift
@State var deleted = false

Text(deleted ? "Deleted" : "Report.pdf")
    .contextMenu {
        Button("Delete") { deleted = true }
            .role(.destructive)
    }
```

Wears: [AutomationElement](AutomationElement.md) · [ClickElement](ClickElement.md)

Worn by: [MenuItem](../MenuItem.md) · [ToolbarButton](../ToolbarButton.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/ActionElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `role` | property | `ActionRole` | adaptive |
