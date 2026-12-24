<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# PointsShape

What a shape drawn through a list of points has: the points, and which parts of a self-crossing outline count as inside it - a polygon's, joined last back to first, and a polyline's, left open.

```swift
Polygon([Point(x: 20, y: 0), Point(x: 40, y: 40), Point(x: 0, y: 15), Point(x: 40, y: 15), Point(x: 0, y: 40)])
    .fillRule(.evenOdd)
    .fill(.gold)
```

## An outline that crosses itself

The points go into the initializer. Where the lines between them cross, `.fillRule` says what is inside:

```swift
let star = [
    Point(x: 40, y: 0), Point(x: 64, y: 76), Point(x: 0, y: 28), Point(x: 80, y: 28), Point(x: 16, y: 76),
]

HStack {
    Polygon(star).fill(.gold)
    Polygon(star).fill(.gold).fillRule(.nonzero)
}
.spacing(16)
```

`.evenOdd`, unless said, leaves the middle of the star empty; `.nonzero` fills it. The outline is the same either
way, and an outline that crosses nothing looks the same under both.

A [Polygon](../Polygon.md) joins its last point to the first. A [Polyline](../Polyline.md) stays open, and a fill in
it is painted as if it were joined.

## Its members

Worn by: [Polygon](../Polygon.md) · [Polyline](../Polyline.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/PointsShapeContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `points` | in the initializer | `[Point]` | The points, in order. |
| `fillRule` | `.fillRule(_:)` | `FillRule`: `.evenOdd`, `.nonzero` | Which parts of a self-crossing outline count as inside it. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
