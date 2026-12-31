<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# StackElement

Placement along a stack's axis and across its wrapped lines.

```swift
@State var answer = ""

Stack(.horizontal) {
    Button("Cancel") { answer = "cancel" }
    Button("Save") { answer = "save" }
}
.spacing(8)
```

## Gaps, and lines

A [stack](../Stack.md) sets its children one after another with a `.spacing` between them. With `.wraps(true)` those
that do not fit go on to another line, as tags do:

```swift
@State var gap = 8.0
let tags = ["Travel", "Work", "Family", "Recipes", "Books", "Music"]

VStack {
    HStack {
        ForEach(tags) { tag in
            ZStack { Text(tag) }
                .padding(horizontal: 12, vertical: 4)
                .background(.lightGray)
                .shape(.capsule)
        }
    }
    .spacing($gap)
    .wraps(true)
    .lineSpacing(6)
    .lineAlignment(.center)
    .width(220)
    Slider($gap).maximum(24)
}
.spacing(16)
```

| Modifier | Unless said |
| --- | --- |
| `.spacing` | the gap between children, and between lines too |
| `.lineSpacing` | the lines take `.spacing` |
| `.lineAlignment` | each line begins at the start |

A stack wraps where it is told how long a line may be. In a scroller that scrolls the same way there is no end to
wrap at, so everything stays on one line.

`.spacing` is even. A gap that takes all that is left is a [Spacer](../Spacer.md), and one child kept further away
says a `.margin`. Columns that line up from row to row are a [Grid](../Grid.md).

## Its members

Wears: [LayoutElement](LayoutElement.md)

Worn by: [Stack](../Stack.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Tiers/StackElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `lineAlignment` | `.lineAlignment(_:)` | `TextAlignment`: `.center`, `.end`, `.start` | The alignment of each wrapped line along the stack's axis. |
| `lineSpacing` | `.lineSpacing(_:)` | `Double` | The gap between wrapped lines when supplied explicitly. |
| `spacing` | `.spacing(_:)` | `Double` | The space between adjacent children, also used between lines unless overridden. |
| `wraps` | `.wraps(_:)` | `Bool` | Whether children continue on another line when the offered length runs out. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
