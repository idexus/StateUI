<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# CorneredShape

A shape whose outline turns corners - a rectangle, a polygon, a polyline, a path; neither a line nor an ellipse.

```swift
Polygon([Point(x: 0, y: 40), Point(x: 20, y: 0), Point(x: 40, y: 40)])
    .stroke(.black)
    .lineWidth(6)
    .lineJoin(.round)
```

## Where two lines meet

| `.lineJoin` | The corner |
| --- | --- |
| `.miter`, unless said | comes to a point |
| `.round` | is rounded |
| `.bevel` | is cut off flat |

```swift
let peak = [Point(x: 6, y: 60), Point(x: 40, y: 8), Point(x: 74, y: 60)]

HStack {
    Polyline(peak).stroke(.steelBlue).lineWidth(10)
    Polyline(peak).stroke(.steelBlue).lineWidth(10).lineJoin(.round)
    Polyline(peak).stroke(.steelBlue).lineWidth(10).lineJoin(.bevel)
}
.spacing(16)
```

It shows on a thick line. A sharp corner drawn to a point reaches far out of the shape: `.miterLimit(2)` cuts it off
past two widths of the line. A round corner of a filled box is a [Rectangle](../Rectangle.md)'s `.cornerRadius`.

## Its members

Wears: [Shape](Shape.md)

Worn by: [Path](../Path.md) · [Polygon](../Polygon.md) · [Polyline](../Polyline.md) · [Rectangle](../Rectangle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Tiers/CorneredShapeContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `lineJoin` | `.lineJoin(_:)` | `LineJoin`: `.bevel`, `.miter`, `.round` | How two segments of the outline meet. |
| `miterLimit` | `.miterLimit(_:)` | `Double` | How far out a sharp corner may reach before it is cut off. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
