<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# Shape

What every drawn shape has: the line along it, how it fits its room, and a transform of its own drawing.

```swift
Line(from: Point(x: 0, y: 0), to: Point(x: 120, y: 0))
    .stroke(.black)
    .lineWidth(2)
    .dash([4, 2])
    .lineCap(.round)
```

## The line along it

A shape's outline takes what it is painted with, its width, its dashes and its ends. Without a `.stroke` there is no
outline, whatever its width:

```swift
VStack {
    Line(from: Point(x: 0, y: 0), to: Point(x: 200, y: 0))
        .stroke(.gray)
        .lineWidth(2)
        .dash([4, 2])
    Rectangle()
        .stroke(.accent)
        .lineWidth(6)
        .lineCap(.round)
        .dash([3, 2])
        .width(200)
        .height(80)
}
.spacing(16)
```

Dashes and gaps count in widths of the line: `.dash([4, 2])` on a line 2 points wide is a dash of 8 and a gap of 4.
`.dashPhase($phase)` moves the pattern along, animated by its state: a selection's marching line.

| `.lineCap` | An open end is |
| --- | --- |
| `.flat`, unless said | cut off at the point |
| `.round` | rounded beyond it |
| `.square` | squared off beyond it |

## Turned, or drawn turned

`.geometryTransform(.skew(20, 0))` changes the drawing before it is painted, and its line with it. `.rotation` and
`.transform` turn what is already painted ([several steps in one](VisualElement.md#several-steps-in-one)). Neither
moves the neighbors.

A shape draws in the room it is given. A stack gives a child the height it asks for, and a rectangle, a capsule and
an ellipse ask for none: say their `.height` there.

## Its members

Wears: [View](View.md) · [ContentModeElement](ContentModeElement.md)

Worn by: [Capsule](../Capsule.md) · [Ellipse](../Ellipse.md) · [Line](../Line.md) · [Path](../Path.md) · [Polygon](../Polygon.md) · [Polyline](../Polyline.md) · [Rectangle](../Rectangle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Tiers/ShapeContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `geometryTransform` | `.geometryTransform(_:)` | `ViewTransform` | A transform of the shape's drawing, which moves nothing around it. |
| `stroke` | `.stroke(_:)` | `Brush` | What the outline is painted with. |
| `dashPhase` | `.dashPhase(_:)` | `Double` | How far into the dash pattern the outline starts. |
| `dash` | `.dash(_:)` | `[Double]` | The outline's dashes and gaps, in turn, in stroke widths. |
| `lineCap` | `.lineCap(_:)` | `LineCap`: `.flat`, `.round`, `.square` | How the ends of an open outline are drawn. |
| `lineWidth` | `.lineWidth(_:)` | `Double` | How thick the outline is. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
