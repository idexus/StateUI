<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ContentModeElement

How what an element draws fills the room it was given: a picture, a shape.

```swift
@State var deleted = false

Button { deleted = true } label: { Label("Delete", icon: "trash.png") }
    .shows(.iconOnly)
    .contentMode(.fit)
```

Worn by: [Button](../Button.md) · [Capsule](../Capsule.md) · [Ellipse](../Ellipse.md) · [Image](../Image.md) · [Line](../Line.md) · [Path](../Path.md) · [Polygon](../Polygon.md) · [Polyline](../Polyline.md) · [Rectangle](../Rectangle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/ContentModeElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `contentMode` | property | `ContentMode` | native |
