<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# TextAndIconElement

What an element showing words and a picture has - a button, a bar's item: which of them show.

```swift
@State var shown = TextAndIconShown.iconOnly
@State var deleted = false

Button {
    deleted = true
} label: {
    Label("Delete", icon: "trash.png")
}
.shows($shown)
```

Worn by: [Button](../Button.md) · [Picker](../Picker.md) · [Toggle](../Toggle.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarToggle](../ToolbarToggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/TextAndIconElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `shows` | property | `TextAndIconShown` | adaptive |
