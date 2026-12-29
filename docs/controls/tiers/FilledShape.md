<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# FilledShape

A shape enclosing an area its fill paints - every shape but a line.

```swift
Ellipse()
    .fill(.gold)
    .stroke(.black)
    .width(40)
    .height(40)
```

## What is inside

`.fill` paints the inside with a color, a gradient, a blur of what lies behind, or glass. A shape with neither a
`.fill` nor a `.stroke` shows nothing:

```swift
@State var color = Color.steelBlue

VStack {
    Ellipse()
        .fill(.radialGradient([GradientStop(.gold, 0), GradientStop(.tomato, 1)]))
        .width(80)
        .height(80)
    Rectangle()
        .fill($color)
        .cornerRadius(8)
        .height(40)
    Button("Warmer") { color = .tomato }
}
.spacing(12)
```

From a state of a `Color`, as here, the fill animates to each new one. `.background` is not the same: it paints the
rectangle the shape stands in, around the figure.

## Where platforms differ

- Windows fills the figure with in-app acrylic for a blur, using the material's fallback color when
  acrylic is unavailable. Windows and the Web use the fallback blur thickness for glass.
- Android and GNOME show the theme's color at the blur's opacity.

## Its members

Wears: [Shape](Shape.md)

Worn by: [Capsule](../Capsule.md) · [Ellipse](../Ellipse.md) · [Path](../Path.md) · [Polygon](../Polygon.md) · [Polyline](../Polyline.md) · [Rectangle](../Rectangle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Tiers/FilledShapeContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `fill` | `.fill(_:)` | `Material` | What the inside of the shape is made of: a color, a gradient, a blur of what lies behind it, or the platform's glass. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
