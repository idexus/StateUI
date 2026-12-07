<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

# TextAndIconElement

What an element showing words and a picture has - a button, a bar's item: which of them show.

```swift
@State var shown = TextAndIconShown.iconOnly
@State var deleted = false

Button("Delete") { deleted = true }
    .icon("trash.png")
    .shows($shown)
```

Worn by: [Button](../Button.md) · [Toggle](../Toggle.md) · [ToolbarButton](../ToolbarButton.md) · [ToolbarToggle](../ToolbarToggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/TextAndIconElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `shows` | property | `TextAndIconShown` | adaptive |
