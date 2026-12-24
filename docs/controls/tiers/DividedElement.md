<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# DividedElement

What divides its room into panels the user resizes: the room each divider takes between neighboring panels.

```swift
SplitView(.horizontal) {
    Text("Source")
    Text("Preview")
}
.dividerThickness(10)
```

## The line between panels

A [SplitView](../SplitView.md) puts a divider between its panels, which the user drags. `.dividerStyle(_:)` says how
it looks, and `.dividerThickness(_:)` how much room it takes and how wide it is to grab:

| Style | Drawn |
| --- | --- |
| `.line`, unless said | the platform's line, always |
| `.capsule` | a short bar in the middle, while the pointer is over the split |
| `.dots` | three dots in the middle, while the pointer is over the split |

```swift
@State var style = SplitDividerStyle.dots

VStack {
    Picker(SplitDividerStyle.allCases, selection: $style).kind(.segmented)
    SplitView(.horizontal) {
        Text("Folders").minimumWidth(80)
        Text("Messages")
    }
    .dividerStyle(style)
    .dividerThickness(10)
    .height(120)
}
.spacing(12)
```

Each lights in the accent under the pointer and while it is dragged. Dots and a capsule show only then, so where the
split is not plain to see keep the line. A finger needs more than a mouse: 10 or more on a phone or a tablet.

A drawing of your own is `.divider { … }` ([SplitDivider](../SplitDivider.md)), and it wins over the style.

## Its members

Worn by: [SplitView](../SplitView.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/DividedElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `dividerThickness` | `.dividerThickness(_:)` | `Double` | The room each divider takes between neighboring panels, in logical units; the element's own default unless set. |
| `dividerStyle` | `.dividerStyle(_:)` | `SplitDividerStyle`: `.capsule`, `.dots`, `.line` | The standard look drawn inside each divider where the element gives no drawing of its own; the platform's line unless set. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
