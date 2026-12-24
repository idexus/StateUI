<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# LineHeightElement

How far apart the lines of text are.

```swift
Text("A paragraph long enough to wrap onto several lines, read more easily with room between them.")
    .lineHeight(1.4)
```

## Room between lines

The number is a multiple of the font's own line, not points: `1.4` suits a page of reading, and `.lineHeight(20)`
sets each line twenty lines apart. Unsaid, the font's own height is used.

```swift
@State var height = 1.4

VStack {
    Text("A paragraph long enough to wrap onto several lines, easier to read with a little room between them.")
        .lineHeight($height)
        .width(240)
    Slider($height).minimum(1).maximum(2)
}
.spacing(12)
```

It is a whole text's: a [run](../TextSpan.md) has no line height of its own.

## Its members

Worn by: [Text](../Text.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/LineHeightElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `lineHeight` | `.lineHeight(_:)` | `Double` | The height of one line, as a multiple of the font's own. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
