<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# TextDecorationsElement

The lines drawn through or under text.

```swift
Text("Was 20, now 15")
    .textDecorations(.strikethrough)
```

## A line under or through

`.underline`, `.strikethrough`, or both in a list; `[]` is none:

```swift
@State var done = false

VStack {
    Text("Water the plants").textDecorations(done ? .strikethrough : [])
    Text {
        TextSpan("Was 20 €").textDecorations([.strikethrough, .underline])
        TextSpan(", now 15 €")
    }
    Toggle("Done", isOn: $done)
}
.spacing(8)
```

An underline reads as a link. Words that open an address are a [Link](../Link.md), which the platform draws, and a
screen reader names, as one.

## Its members

Worn by: [Text](../Text.md) · [TextSpan](../TextSpan.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/TextDecorationsElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `textDecorations` | `.textDecorations(_:)` | `TextDecorations` | Whether the text is underlined, struck through, or both. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
