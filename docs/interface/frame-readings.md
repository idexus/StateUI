# Frame readings

Read a view's size or position when you need the actual measurement.
For a choice between layouts at a known width, start with
[grid rules or `Adaptive`](layout.md#as-the-room-changes).

| You want | Write |
| --- | --- |
| run code when a view's width changes | `.samples(\.layoutFrame.width) { width in … }` |
| another view as wide as this one | `.samples(\.layoutFrame.width, into: $width)`, and `.width($width)` there |
| content worked out from the room it is in | [`GeometryReader`](#content-built-from-its-own-size) |
| where a view is in the window | `.samples(\.layoutFrame[in: .global], into: $place)` |
| where a view is drawn on its way | `.samples(\.presentationFrame, into: $drawn)` |
| where a card in the hand is in the window now | `.samples(\.presentationFrame[in: .global], into: $card)` |
| where several views are, in one system of coordinates | [`.frameKey(_:)` and `.onFramesChanged`](#several-views-together) |
| one view's position once, in an action | [`presentationSample()`](#once-in-an-action) on its handle |
| to load something for a new size | read it, then `.onChanged(width, policy: .cancelPrevious) { … }` |
| rows of data in as many columns as fit | nothing to read: `.layout(.grid(minimumItemWidth: 160))` on an [`ItemsView`](../controls/ItemsView.md#down-across-in-columns) |

## Following the width

The closure receives the first measured width and runs again when the width
changes. This grid adds a column for each 160 points of width. Only a change
in the number of columns needs to rebuild the grid.

```swift
struct Tiles: View {
    @State private var columns = 2

    var body: some View {
        Grid {
            ForEach(0..<12) { index in
                Text("Tile \(index)")
                    .gridRow(index / columns)
                    .gridColumn(index % columns)
            }
        }
        .columns(.fill(count: columns))
        .rows(.automatic(count: (11 + columns) / columns))
        .rowSpacing(8)
        .columnSpacing(8)
        .samples(\.layoutFrame.width) { width in
            let next = max(1, Int(width / 160))
            if columns != next { columns = next }
        }
    }
}
```

`x`, `y`, `width` and `height` are each a key of their own: a view moved
aside, as wide as before, tells no width. More of what changes an arrangement
is in [As the room changes](layout.md#as-the-room-changes).

To match another view's width, write the measurement into a state and pass
its binding to the second view. In this example the stack reads `title` when
it builds. Passing `$width` to the underline adds no read of `width`.

```swift
struct Underlined: View {
    @State private var width = 0.0
    @State private var title = "Report"

    var body: some View {
        VStack {
            Text(title)
                .font(.title)
                .alignment(horizontal: .start)
                .samples(\.layoutFrame.width, into: $width)
            Rectangle()
                .fill(.accent)
                .width($width)
                .height(2)
                .alignment(horizontal: .start)
            TextField($title)
        }
        .spacing(6)
    }
}
```

Edit the title. The line follows the measured text width because the title
uses `.alignment(horizontal: .start)`. Remove that line and the title fills
the column, so the underline spans the column too. To limit how often a
reading arrives, set a [cadence](../concepts/state-and-reactivity.md#the-channel-and-sampled-readings)
such as `.every(.milliseconds(100))`.

## Content built from its own size

`GeometryReader` fills the room it is offered and hands its content a
`ViewGeometry`:

```swift
struct Share: View {
    @State private var done = 0.4

    var body: some View {
        VStack {
            GeometryReader { geometry in
                Rectangle()
                    .fill(.teal)
                    .width(geometry.size.width * done)
                    .alignment(horizontal: .start)
                    .motionLaw(.none)
            }
            .height(12)
            Slider($done)
        }
        .spacing(12)
    }
}
```

| `ViewGeometry` | What it is |
| --- | --- |
| `size` | the reader's width and height |
| `frame` | its rectangle in its parent |
| `frame(in:)` | its rectangle in a [space](#which-rectangle-and-where-it-is-counted-from): `.parent`, `.global`, `.safeArea` |

- Its content is built again when a fact it reads changes: content that reads
  the size stays still while a scroll moves the reader.
- It holds nothing until its first layout, so a test or an animation that
  looks at the very first frame finds it empty.
- In a column it is as tall as its content, so give it a `.height`.
- Several views in it are over one another, as in a `Grid` with no cells.

Choose it where the content alone needs the size. Where the answer changes the
view around it, or a view beside it, read the frame.

## Which rectangle, and where it is counted from

| Key | The rectangle |
| --- | --- |
| `\.layoutFrame` | where the layout puts the view, which is where it is going |
| `\.presentationFrame` | the rectangle around what is drawn of it now |

The two agree for an untransformed view at rest. A scale, rotation or
translation can keep them different even after the animation finishes.

```swift
struct Lifted: View {
    @State private var placed = Rect.zero
    @State private var drawn = Rect.zero
    @State private var lifted = false

    var body: some View {
        VStack {
            Rectangle()
                .fill(.steelBlue)
                .width(120)
                .height(80)
                .scale(lifted ? 1.2 : 1)
                .samples(\.layoutFrame, into: $placed)
                .samples(\.presentationFrame, into: $drawn)
            Text($placed.convert { "Placed \(Int($0.width)) wide" })
            Text($drawn.convert { "Drawn \(Int($0.width)) wide" })
            Button("Lift") { lifted.toggle() }
        }
        .spacing(16)
    }
}
```

Press **Lift**. *Placed* stays at 120, and *Drawn* reaches 144 and stays
there until you press again. A
row its stack moves tells its new `\.layoutFrame` once and every step of the
way by `\.presentationFrame`. The drawn rectangle has the view's own transform
in it, not one written on a layout above it, and no tilt, `.rotationX` or
`.rotationY`.

| `CoordinateSpace` | Counted from |
| --- | --- |
| `\.layoutFrame`, the same as `[in: .parent]` | the top left of what holds the view |
| `\.layoutFrame[in: .global]` | the top left of the window |
| `\.layoutFrame[in: .safeArea]` | where content may safely begin in the window |

A scroll moves a view in the window and not in its parent, so a reading in
`.global` is told and one in the parent is not.

## Once, in an action

A handle answers where its view is at that moment, a movement on its way
included:

```swift
struct Card: View {
    @State private var card = Control<Rectangle>()
    @State private var lifted = false
    @State private var said = ""

    var body: some View {
        VStack {
            Rectangle()
                .fill(.steelBlue)
                .width(120)
                .height(80)
                .scale(lifted ? 1.2 : 1)
                .control(card)
            Button("Lift") { lifted.toggle() }
            Button("Where is it?", policy: .ignoreWhileRunning, action: ask)
            Text(said)
        }
        .spacing(12)
    }

    private func ask() async throws {
        let sample = try await card.presentationSample()
        said = "drawn \(Int(sample.presentationFrame.width)) wide, at \(sample.scaleX) times its size"
    }
}
```

A `PresentationSample` has `layoutFrame` and `presentationFrame`, and
`translation`, `scaleX`, `scaleY`, `rotation` and `opacity` as the view is
drawn. It is one answer. What must follow a view as it moves reads its frame,
or the state that moves it. A view that is not on the page
[throws](handles.md), as any call through a handle does.

## Several views together

Give each view a key, and a view around them hands you all their places at once,
in its own coordinates:

```swift
struct Words: View {
    @State private var frames: FrameSet<Int>? = nil
    @State private var said = "Press a word"
    private let words = ["one", "two", "three"]

    var body: some View {
        VStack {
            HStack {
                ForEach(0..<3) { index in
                    Text(words[index]).padding(12).frameKey(index)
                }
            }
            Text(said)
        }
        .onFramesChanged(for: Int.self) { frames = $0 }
        .onPointerPressed { at in
            let hit = words.indices.first { frames?.contains(at, in: $0) == true }
            said = hit.map { words[$0] } ?? "Between the words"
        }
    }
}
```

| A `FrameSet` answers | With |
| --- | --- |
| `frames[key]` | the view's rectangle; nil for a key no view has |
| `frames.visible(key)` | the part of it in sight, after what clips it |
| `frames.contains(point, in: key)` | whether the point falls in that part |
| `frames.revision` | a number that grows with each change, to compare |

- The nearest `.onFramesChanged(for:)` of the key's type takes the frames, so a
  type of your own keeps two sets apart.
- A key on two views is left out: neither would be the answer.
- A key is no identity. Two views may keep their `.id` and swap keys.

[A value dragged within the
application](gestures.md#a-value-dragged-within-the-application) finds its target
so.

## Scroll to a keyed view

Collect the frames on the `ScrollView`. Use its latest snapshot to calculate a
destination on the same offset binding that reports hand scrolling.

```swift
struct StopsPage: View {
    @State private var offset = Point.zero
    @State private var stops: FrameSet<Int>?

    var body: some View {
        VStack {
            Button("Stop 9") {
                if let target = stops?.scrollOffset(for: 9, alignment: .start, inset: 8) {
                    offset = target
                }
            }
            ScrollView {
                VStack {
                    ForEach(1...40) { index in
                        Text("Stop \(index)").height(44).frameKey(index)
                    }
                }
            }
            .scrollOffset($offset)
            .onFramesChanged(for: Int.self) { stops = $0 }
            .height(240)
        }
    }
}
```

Scroll by hand and press the button again. The same row starts eight units
inside the viewport. On a horizontal axis, `.start` follows the scroll
view's reading direction. It aligns the left edge in a left-to-right layout
and the right edge in a right-to-left layout. `.end` aligns the opposite edge.
Vertical alignment always runs from top to bottom. For the least movement
use the default `.nearest`.
A missing or repeated key gives `nil`. Collecting on the stack gives `nil` too.
Use the binding's motion channel for a timed move. A destination is a point
in the current layout. Resolve it again if a resize changes the target.

## A measurement that feeds itself

The one mistake to look for is a view whose size depends on its own
measurement:

```swift
struct Shrinking: View {
    @State private var width = 200.0

    var body: some View {
        // Each reading halves the width, which is read again.
        Text("Half of me")
            .width(width / 2)
            .samples(\.layoutFrame.width) { width = $0 }
    }
}
```

Read what holds the view, or use a `GeometryReader` around it. A size you
work out of a measurement and write as a value also says `.motionLaw(.none)`:
left to travel, it is measured on the way, and creeps after every change.
Read `into:` a state and handed on as `$width`, it lands by itself.

## In a test

Give a [test window](testing.md#test-a-measured-page) a `TestLayout` and
provide measurements for views whose natural size matters. Resize the window
across a threshold and compare `frame()` in window coordinates. In a grid,
`ViewContract.gridColumn` describes the rule. The child's frame tells you
where that rule placed it at the new width.
