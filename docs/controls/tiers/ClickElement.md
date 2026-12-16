<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ClickElement

What a control the user chooses reports: a button, a link, a menu's entry, a toolbar's button.

```swift
@State var saved = false

Button(saved ? "Saved" : "Save") { saved = true }
```

Worn by: [Button](../Button.md) · [MenuItem](../MenuItem.md) · [ToolbarButton](../ToolbarButton.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/ClickElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `onClicked` (`clicked`) | event |  | native |
