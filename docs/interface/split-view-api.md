# Split view API

A split view arranges ordinary views along one axis and lets the user adjust
the divider between neighbors. Each panel can contain another split view.
See [Split views](layout.md#split-views) for divider behavior,
[Review desk](layout.md#review-desk) for a complete editor and preview,
and [Identity across layouts](layout.md#identity-across-layouts) to move
an editor between panels. [Studio](../../apps/Studio) builds its own tab
groups and docking commands from these public elements.

## SplitView

| Member | What it does |
| --- | --- |
| `SplitView(_:)` | An empty split along an `Orientation`: `.horizontal` side by side in reading order, `.vertical` one above the next. |
| `SplitView(_:content:)` | A split of the views the builder describes, in their logical order; the sizes the user gives are its own. |
| `SplitView(_:layout:content:)` | A split that reads panel sizes from a `SplitViewLayout` binding and writes changes back as the user resizes the panels. |
| `.splitLength(_:)` | A panel's declared length - `.fill`, `.proportional(n)`, `.automatic`, `.fixed(points)` - or a state of one. A panel takes one share unless told otherwise. |
| `.dividerThickness(_:)` | The room each divider takes, or a state the host follows as it moves, describing no panel again. |
| `.dividerStyle(_:)` | A standard look of every divider, a `SplitDividerStyle`. |
| `.divider(_:)` | A drawing of the split's own inside each divider, handed a `SplitDividerContext`. |

```swift
@State var sizes = SplitViewLayout()
@State var editorLength = GridLength.proportional(2)
@State var thickness = 8.0

let empty = SplitView(.horizontal).dividerStyle(.line)
let comparison = SplitView(.vertical) {
    Text("Original").splitLength(.fixed(120))
    Text("Working copy").splitLength($editorLength)
    Text("Notes").splitLength(.fill)
}
.dividerThickness($thickness)
let kept = SplitView(.horizontal, layout: $sizes) {
    Text("Source").id("source")
    Text("Preview").id("preview").splitLength(.automatic)
}
.dividerStyle(.dots)
```

A divider takes 6 unless set - the dots' 4, 6 on a phone or a tablet.
`SplitDividerStyle` is `.line`, the platform's own line, always shown;
`.capsule`, a short capsule across the divider's middle; or `.dots`, three
small dots there - those two shown on every divider while the pointer moves over
the split. Each turns the accent under the pointer, while the user drags it. A `.divider { … }` drawing stands over any look,
centered and clipped to the divider's thickness, while the split keeps the
divider's input, focus and accessibility; it reads the divider's state from its
`SplitDividerContext`:

| Member | What it says |
| --- | --- |
| `orientation` | The direction the divider itself runs: a horizontal split has vertical dividers. |
| `isAdjustable` | Whether the panels beside it can trade any room. |
| `isHovered`, `isFocused` | The pointer stands over it; it has the keyboard's focus. |
| `isResizing` | The user is resizing the panels beside it. |
| `isRevealed` | The split is showing its divider hints. |

```swift
let drawn = SplitView(.horizontal) {
    Text("Files")
    Text("Editor")
}
.dividerThickness(10)
.divider { divider in
    Capsule()
        .fill(divider.isResizing ? Color.green : divider.isHovered || divider.isFocused ? .orange : .gray)
        .width(divider.orientation == .vertical ? 3 : 24)
        .height(divider.orientation == .vertical ? 24 : 3)
        .opacity(divider.isRevealed ? 1 : divider.isAdjustable ? 0.4 : 0)
}
```

`SplitViewLayout()` is the layout of nothing - every panel at its declared
length - and writing it puts the sizes back. A panel is named in it by its
`id(_:)` where that is text, a whole number or a case spelled by one, else by
its place; a size stands only while its panel still declares the length it was
given against. It is `Codable` and kept as text under a persistent key:

```swift
extension PersistentKey where Value == SplitViewLayout {
    static let reviewSplit = PersistentKey("com.example.reviewSplit")
}

struct Review: View {
    @State(persistentKey: .reviewSplit) private var split = SplitViewLayout()

    var body: some View {
        VStack {
            SplitView(.horizontal, layout: $split) {
                Text("Source").id("source")
                Text("Preview").id("preview")
            }
            Button("Reset sizes") { split = SplitViewLayout() }
        }
    }
}
```

### Editing a panel's size

`layout[panel: key, along: axis]` reads or replaces one `SplitPanelAdjustment`.
The key is the immediate child's string or integer ID (`.text` or `.number`), its
raw value for an enum, or its zero-based `.position` for a child without such an
ID. Each adjustment pairs the declared length with the effective length. An
automatic panel can acquire a fixed length or a proportional share. A
proportional panel can acquire a new share, including zero. Fixed panels keep
their declared lengths.

Assign an adjustment under a new key when a new panel inherits its slot.
Assigning `nil` restores the declared length. The other axis keeps its own
adjustments. `slackAlong:` gives the proportional share of space remaining
after the last panel.

```swift
func transferWidth(in sizes: inout SplitViewLayout, from old: Int, to new: Int) {
    guard old != new else { return }
    let oldKey = SplitPanelKey.number(old)
    sizes[panel: .number(new), along: .horizontal] = sizes[panel: oldKey, along: .horizontal]
    sizes[panel: oldKey, along: .horizontal] = nil
}
```
