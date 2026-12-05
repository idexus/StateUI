<!-- Rendered by ControlDictionaryTests from the contracts and the verdicts each host's runs of its tests wrote under lib/StateUI/exports/marks: STATEUI_UPDATE_DOCS=1 swift test --filter ControlDictionaryTests writes it again. -->

# ContentModeElement

How what an element draws fills the room it was given: a picture, a shape.

```swift
@State var deleted = false

Button("Delete") { deleted = true }
    .icon("trash.png")
    .showsText(false)
    .contentMode(.fit)
```

Worn by: [Button](../Button.md) · [Capsule](../Capsule.md) · [Ellipse](../Ellipse.md) · [Image](../Image.md) · [Line](../Line.md) · [Path](../Path.md) · [Polygon](../Polygon.md) · [Polyline](../Polyline.md) · [Rectangle](../Rectangle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/ContentModeElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `contentMode` | property | `ContentMode` | native |
