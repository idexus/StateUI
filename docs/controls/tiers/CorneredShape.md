<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# CorneredShape

A shape whose outline turns corners - a rectangle, a polygon, a polyline, a path; neither a line nor an ellipse.

```swift
Polygon([Point(x: 0, y: 40), Point(x: 20, y: 0), Point(x: 40, y: 40)])
    .stroke(.black)
    .lineWidth(6)
    .lineJoin(.round)
```

Wears: [Shape](Shape.md)

Worn by: [Path](../Path.md) · [Polygon](../Polygon.md) · [Polyline](../Polyline.md) · [Rectangle](../Rectangle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Tiers/CorneredShapeContract.swift`.

How each of them realizes these members is on its own page.

| Member | Kind | Value | Layer |
| --- | --- | --- | --- |
| `lineJoin` | property | `LineJoin` | stateUI |
| `miterLimit` | property | `Double` | stateUI |
