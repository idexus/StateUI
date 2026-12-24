<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# TextAlignmentElement

Where text sits across the space its own element was given.

```swift
@State var amount = ""

TextField($amount)
    .textAlignment(horizontal: .end)
```

## Inside its own room

`.textAlignment(horizontal:)` places the words within the element: `.start`, `.center` or `.end`, which follow the
writing direction. `.alignment(horizontal:)` places the whole element within its layout:

```swift
@State var amount = "120"

VStack {
    Text("Two short lines\nin the middle").textAlignment(horizontal: .center)
    TextField($amount).textAlignment(horizontal: .end)
    Text("At the end of the column").alignment(horizontal: .end)
}
.width(240)
.spacing(8)
```

It shows where the element is wider than its words, as in a column. In a row a text is only as wide as its words, so
nothing moves: give it a `.width`, or use a [Grid](../Grid.md) with a `.fill` column.

A [Text](../Text.md) places its lines down its height too, `.textAlignment(vertical: .center)`, or both at once.
Either may come from a state, `.textAlignment(horizontal: $side)`.

## Where platforms differ

- GNOME's and a browser's picker keep their words where the platform puts them.
- In Windows' search field the typed words move and the placeholder stays at the start.

## Its members

Wears: [VisualElement](VisualElement.md)

Worn by: [Picker](../Picker.md) · [SearchField](../SearchField.md) · [Text](../Text.md) · [TextEditor](../TextEditor.md) · [TextField](../TextField.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/TextAlignmentElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `horizontalTextAlignment` | `.textAlignment(horizontal:)` `.textAlignment(horizontal:vertical:)` | `TextAlignment`: `.center`, `.end`, `.start` | Where the text sits across its element. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
