<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# ContentModeElement

How what an element draws fills the room it was given: a picture, a shape.

```swift
@State var deleted = false

Button {
    deleted = true
} label: {
    Label("Delete", icon: "trash.png")
}
.shows(.iconOnly)
.contentMode(.fit)
```

## A drawing and its room

When a picture and the room it is given have different shapes, something gives way:

| Mode | What it does |
| --- | --- |
| `.fit`, unless said | shows all of it, with room left on two sides |
| `.fill` | covers the room and is cut where it is too long |
| `.stretch` | covers the room and changes its proportions |
| `.center` | sits in the middle at its own size |

```swift
@State var mode = ContentMode.fit

VStack {
    Image("landscape.jpg")
        .contentMode($mode)
        .width(120)
        .height(120)
        .background(.lightGray)
    HStack {
        Button("Fit") { mode = .fit }
        Button("Fill") { mode = .fill }
    }
    .spacing(8)
}
.spacing(12)
```

It shows once the room is bounded both ways, by a `.width` and a `.height` or by the layout. It works the same on a
shape drawn to its own numbers, a [Path](../Path.md) or a [Polygon](../Polygon.md), and on a [Button](../Button.md)
for the picture it shows.

## Where platforms differ

- A Mac's button has no `.fill`: it fits its picture.

## Its members

Worn by: [Button](../Button.md) · [Capsule](../Capsule.md) · [Ellipse](../Ellipse.md) · [Image](../Image.md) · [Line](../Line.md) · [Path](../Path.md) · [Polygon](../Polygon.md) · [Polyline](../Polyline.md) · [Rectangle](../Rectangle.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/ContentModeElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `contentMode` | `.contentMode(_:)` | `ContentMode`: `.center`, `.fill`, `.fit`, `.stretch` | How the drawing fills its room when the two are not the same shape. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
