<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# LineBreakElement

What happens to words too long for their room: they wrap, or they are cut and say so - a text's, a button's caption.

```swift
Text("Words enough to take several lines of a narrow label")
    .lineBreak(.tailTruncation)
    .width(120)
```

## Words longer than their room

| `.lineBreak(_:)` | The words |
| --- | --- |
| `.wordWrap` | go on to the next line at a space; a text's, unless said |
| `.characterWrap` | go on to the next line inside a word: a long code, a key |
| `.tailTruncation` | keep one line and end in an ellipsis |
| `.headTruncation` | keep one line and begin with an ellipsis |
| `.middleTruncation` | keep one line and keep both ends: a file's path |
| `.noWrap` | keep one line, cut where the room ends |

```swift
VStack {
    Text("/Users/me/Documents/Projects/Report.pdf").lineBreak(.middleTruncation)
    Text("9f86d081884c7d659a2feaa0c55ad015a3bf4f1b").lineBreak(.characterWrap)
}
.width(200)
.spacing(8)
```

The ellipsis shows only where the width ends: in a row a text takes the width its words ask, so nothing is cut until
something bounds it. To keep two lines and cut the rest, a [Text](../Text.md) says `.maximumLines(2)` and wraps; a
truncation keeps one line whatever `.maximumLines` says.

## Its members

Worn by: [Button](../Button.md) · [Text](../Text.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/LineBreakElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `lineBreak` | `.lineBreak(_:)` | `LineBreak`: `.characterWrap`, `.headTruncation`, `.middleTruncation`, `.noWrap`, `.tailTruncation`, `.wordWrap` | What happens to text too long for the space: it wraps, or it is cut and says so. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
