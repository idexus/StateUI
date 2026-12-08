<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

# IconPlacementElement

Where an element's picture stands beside its words, and how large: the side, the gap and the square it stands in.

```swift
@State var surprised = false

Button("Surprise me") { surprised = true }
    .icon("nav_surprise.png")
    .iconSide(.top)
    .iconSpacing(6)
    .iconSize(24)
```

Worn by: [Button](../Button.md) · [Toggle](../Toggle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/IconPlacementElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `iconSide` | property | `IconSide` | adaptive |
| `iconSpacing` | property | `Double` | adaptive |
| `iconSize` | property | `Double` | adaptive |
