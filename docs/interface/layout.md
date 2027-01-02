# Layout

Choose a container by how its children fit together. Then decide which view
gets the remaining space and what should change when the window narrows.

| You want | Write |
| --- | --- |
| views side by side, or one under another | [`HStack`, `VStack`](../controls/Stack.md) |
| a row that goes on in the next line | `.wraps(true)` on the [stack](../controls/Stack.md#onto-the-next-line), and `.layoutBodies(.followsLayout())` for its cards to spring to their new lines as the window is resized |
| labels and fields that line up; a bar, content and a footer | [`Grid`](../controls/Grid.md) |
| a view over another: a badge, a shade | [`ZStack`](../controls/ZStack.md) |
| content longer than the screen | [`ScrollView`](../controls/ScrollView.md); [`ItemsView`](../controls/ItemsView.md) for rows of data |
| cards the hand turns, one in front | [`CarouselView`](../controls/CarouselView.md) |
| panels the user resizes | [`SplitView`](../controls/SplitView.md), and [Panels](split-views.md) for a whole window of them |
| a list of places beside the page they open | [`SidebarView`](../controls/SidebarView.md) |
| a header or a field that stays while the content scrolls | [`.safeAreaInset`](#insets-and-scroll-edges) |
| room between views; a line; a ground of color or blur | [`Spacer`](../controls/Spacer.md); [`Separator`](../controls/Separator.md); [`Surface`](../controls/Surface.md) |
| two columns in a wide window and one in a narrow one | [the same views, placed anew](#as-the-room-changes) |
| a rule none of these has | [`Layout`](custom-layout.md) |

## How a view gets its size

A container allocates a rectangle, or *slot*, to each child. In a `VStack`
each slot spans the column's width. In a `Grid` it's the child's cell, and in
a `ZStack` it's the whole stack by default. **A view normally fills its slot.**
Set alignment on the child to use its natural size along that axis.

```swift
@State var count = 0

VStack {
    Button("As wide as the column") { count += 1 }
    Button("As wide as its words") { count += 1 }
        .alignment(horizontal: .start)
    Button("Exactly 240 wide") { count += 1 }
        .width(240)
        .alignment(horizontal: .start)
    Text("Pressed \(count) times")
}
.spacing(8)
.padding(16)
```

| Modifier | Effect | Default |
| --- | --- | --- |
| `.alignment(horizontal:)` | across the slot: `.start`, `.center`, `.end`, at the view's own width, or `.fill` | `.fill`; a `Link` is at its words, at the start |
| `.alignment(vertical:)` | down the slot: `.top`, `.center`, `.bottom`, `.firstBaseline` in a row, or `.fill` | `.fill` |
| `.width`, `.height` | exactly that much, within the bounds below and the slot | what the content needs, or the slot |
| `.minimumWidth`, `.maximumWidth`, `.minimumHeight`, `.maximumHeight` | the bounds; where they contradict, the least wins | none |
| `.margin` | room outside the view, between it and its neighbors | 0 |
| `.padding` | room inside the view's box, around what it holds: a container, a button, a text | 0; a button's is the platform's |
| `.spacing` on a stack, `.rowSpacing` and `.columnSpacing` on a grid | room between children | 0 |

- **A fixed width takes precedence over filling.** Remove `.alignment(horizontal: .start)`
  from the third button. In a wider column the button stays 240 points wide
  and moves to the center.
- **Along the stack's axis, only a `Spacer` expands into unused space.**
  A `VStack` gives its children the height they need. To put a header above
  a list that fills the remaining height, use a [`Grid`](../controls/Grid.md)
  with `.rows(.automatic, .fill)` and put the list in `.gridRow(1)`.
- **Padding is inside the background and the tap target.** Margin is outside
  both. Tap the gray area beside the words below, then try the outer margin.

```swift
@State var opened = 0

VStack {
    Text("Report").font(.headline)
    Text("Opened \(opened) times")
}
.padding(16)          // inside the gray card, and part of what is tapped
.background(.lightGray)
.shape(.roundedRectangle(12))
.margin(16)           // between the card and its neighbors
.onTapped { opened += 1 }
```

On the Web a view is no shorter than its padding, so a padded view with
`.height(0)` still shows.

## When it does not look as you meant

| You see | Because | Write |
| --- | --- | --- |
| a button or a field as wide as the page | it fills its slot | `.alignment(horizontal: .start)`, or a `.width` |
| a `ScrollView` that does not scroll | in a `VStack` it is as tall as its content | a `.fill` row of a `Grid`, or a `.height` |
| a list that is not there, and `[EMPTY_VIEWPORT]` in the log | a list has no height of its own | the same |
| a `Rectangle` or a `Surface` that is not there | it has no length of its own along a stack | `.height` in a column, `.width` in a row |
| a `Spacer` that pushes nothing | its row is only as wide as its children, because the row is aligned | leave the row filling, or give it a `.width` |
| two children of a `Grid` one on the other | a child that names no cell goes in the first | `.gridRow`, `.gridColumn` |
| a `Grid` whose rows share its height | a row nobody defines is a `.fill` | `.rows(.automatic(count: 2))` |
| a view with a `.width` in the middle of its column | a stated size stops short of the slot, and is in its middle | `.alignment(horizontal: .start)` |
| a strip of another color above a header, behind the status bar | content is clear of what covers the page: [the safe area](#a-pages-safe-area) | `.pageBackground`, or `.ignoresSafeArea(.top)` |

Give the container and its children different background colors to see the
space each occupies. In a [measured test window](testing.md#test-a-measured-page),
`try field.frame()` returns the field's actual rectangle, including in a grid.
To check the rule you wrote instead, `.gridRow(1)` corresponds to
`try field.expect(ViewContract.gridRow, Thresholds(1))`. A width-dependent
rule stays the same when the field moves to a different cell.

## A row with too little room

A row gives up its room in one order, so you can tell what the user will see:

1. **Spacers** shrink first, each to its `.minimumWidth`.
2. **Texts** share what is left, in proportion to their widths, and wrap.
   `.maximumLines(1)` ends a text with an ellipsis instead. A text with a
   `.width` of its own gives nothing up.
3. **Buttons, pictures and fields** keep their width. If they alone are wider
   than the row, they run past its end.

```swift
@State var kept = false

HStack {
    Image(.star).width(24).height(24)
    Text("A long title that gives way to the button beside it").maximumLines(1)
    Spacer()
    Button(kept ? "Kept" : "Keep") { kept.toggle() }
}
.spacing(8)
.width(260)
```

A row that may end in the third case wraps, `.wraps(true)`, or turns into a
column ([as the room changes](#as-the-room-changes)). A column gives nothing
up: children taller than its room run past the bottom, so put it in a
[`ScrollView`](../controls/ScrollView.md).

## As the room changes

Choose the smallest part of the view that needs to change. Decide which
dimensions its parent can give it before the content exists.

| You want | Write | What must come from the parent |
| --- | --- | --- |
| Keep the same fields and move them between cells | `Grid` with `.columns(byWidth:)` and cell rules | The grid's inner width |
| Choose content by width, including in an automatic row | `Adaptive(byWidth: rule)` | Width only |
| Choose content by height, including in an automatic column | `Adaptive(byHeight: rule)` | Height only |
| Choose a variant from both dimensions | `Adaptive { size in … } content: { … }` | Width and height |
| Size a drawing or panel to an exact measurement, or read its position | [`GeometryReader`](frame-readings.md#content-built-from-its-own-size) | The space you read |
| Select a value in ordinary Swift code | `rule.value(at: input)` | No view required |

A local panel can be narrow in a wide window. Use the space given to the
view itself. Changing a sidebar or showing the keyboard may change that space
without any change in device orientation.

### Move the same views in a grid

The parent allocates space to the grid. The grid subtracts its own leading
and trailing padding. It supplies **that inner width** to each `byWidth:`
rule during layout. This includes `.rows(byWidth:)` and the cell modifiers.
You provide the rule. The grid supplies the number, so there is no need to
measure the window or keep a width in state.

You define both possible answers in `let sideBySide = Thresholds(false).from(480, true)`.
The constant holds the rule throughout the life of this layout. No event
ever assigns a Boolean to it.

The closure passed to `map` returns one `Int` each time it runs. It receives
the base value `false` first and returns 1. Then it receives `true` for the
threshold at 480 and returns 0. The whole `map` call returns a
`Thresholds<Int>` containing both answers.

```swift
let sideBySide: Thresholds<Bool> = Thresholds(false).from(480, true)
let secondRow: Thresholds<Int> = sideBySide.map { across in
    across ? 0 : 1
}
let sameRule: Thresholds<Int> = Thresholds(1).from(480, 0)
assert(secondRow == sameRule)
assert(secondRow.value(at: 479) == 1)
assert(secondRow.value(at: 480) == 0)
```

Each call to `value(at:)` returns a single `Int`. In a grid,
`.gridRow(byWidth: secondRow)` lets the grid perform that lookup at its
inner width. Resizing reuses the converted values.
The form below derives all four settings from one decision.

```swift
struct NameForm: View {
    @State private var first = ""
    @State private var last = ""

    var body: some View {
        let sideBySide = Thresholds(false).from(480, true)
        Grid {
            TextField($first).placeholder("First name")
            TextField($last).placeholder("Last name")
                .gridRow(byWidth: sideBySide.map { across in across ? 0 : 1 })
                .gridColumn(byWidth: sideBySide.map { across in across ? 1 : 0 })
        }
        .rows(byWidth: sideBySide.map { across in [.automatic(count: across ? 1 : 2)] })
        .columns(byWidth: sideBySide.map { across in [.fill(count: across ? 2 : 1)] })
        .rowSpacing(8)
        .columnSpacing(8)
        .padding(10)
    }
}
```

Try changing the space you give `NameForm()` from `.width(499)` to
`.width(500)`. The first field starts at row 0, column 0 in either case.

| Grid width | Inner width | `across` | Second field | Tracks |
| --- | --- | --- | --- | --- |
| 499 | 479 | `false` | row 1, column 0 | two rows, one column |
| 500 | 480 | `true` | row 0, column 1 | one row, two columns |

The 8-point gap separates tracks after the choice. It does not change
the 480-point threshold. Each form in Gallery's **Grid** example gets its
width from its own slider through `.width(width)`.

The two fields are the same views before and after, so the one being typed in
keeps its words, its caret and the keyboard. Two branches would make new ones:

```swift
struct Broken: View {
    let narrow: Bool
    @State private var name = ""

    var body: some View {
        // Turning the phone replaces the field, and the keyboard closes.
        if narrow {
            VStack { TextField($name) }
        } else {
            HStack { TextField($name) }
        }
    }
}
```

| What changes | Write |
| --- | --- |
| only the axis | one `Stack(narrow ? .vertical : .horizontal)` |
| the number of columns, a view's cell | a `Grid`, as above |
| how many buttons fit in a row | `.wraps(true)`: nothing to read |
| a long form or a short one of the same control | [a `Layout` that shows one of its children](custom-layout.md#show-one-of-several-forms) |
| a rule worked out from what the views measure | [a `Layout` that measures](custom-layout.md#a-layout-that-measures) |
| the parent a view is in | [an identity scope](#identity-across-layouts) |

### Choose a value with Thresholds

`Thresholds` pairs numeric lower bounds with values of one type. It works
independently of layout. The base applies below the first threshold.
The greatest bound less than or equal to the input wins. Bounds can be
negative. You can add them in any order. Repeating a bound replaces its
value. A nonfinite bound is ignored and a nonfinite input selects the base.

```swift
let conditions = Thresholds("Freezing")
    .from(-5, "Cold")
    .from(15, "Mild")
    .from(25, "Warm")

let label = conditions.value(at: -5)  // "Cold"
let lengths = conditions.map { $0.count }
```

`map` transforms the base and each result once, preserving the thresholds.
For a grid, an unbounded width proposal uses the base. Placement uses the
actual inner width.

### Choose content with Adaptive

Start with the dimension that decides. The width rule below can build a
heading before its row has a height. The height rule can build a caption
before its column has a width. The last example needs both dimensions.
Keep its selector pure. Return an equatable, sendable variant and build
the views in `content:`.

```swift
struct ForecastHeading: View {
    private static let hours = Thresholds(6).from(640, 8).from(1100, 12)

    var body: some View {
        Adaptive(byWidth: Self.hours) { count in
            Text("Forecast for the next \(count) hours")
        }
    }
}

struct PreviewCaption: View {
    private static let lines = Thresholds("One line").from(44, "Up to two lines")

    var body: some View {
        Adaptive(byHeight: Self.lines) { caption in
            Text(caption)
        }
    }
}

struct PackingSummary: View {
    private enum Layout: Sendable {
        case phone, medium, wide, compactLandscape
        static let widths = Thresholds(Self.phone).from(540, .medium).from(768, .wide)
    }

    var body: some View {
        Adaptive { size in
            if size.width >= 580 && size.height <= 470 {
                return Layout.compactLandscape
            }
            return Layout.widths.value(at: size.width)
        } content: { layout in
            Text(layout == .compactLandscape ? "4 of 7" : "4 of 7 items packed")
        }
    }
}
```

- At width 639 the heading says 6 hours. At 640 it says 8. At 800 the choice
  is still 8, so resizing alone does not rebuild the content.
- At height 43 the caption says “One line”. At 44 it says “Up to two lines”.
  Changing only the width leaves that choice alone.
- Give the summary a width of 600 and change its height from 480 to 460.
  The short count appears. The explicit test runs before the width rule.
  At exactly 580 × 470 the short count still wins.

### First measurement and state

The first choice waits for a finite, positive value on each required axis.
A width rule accepts a zero height. A height rule accepts a zero width.
The two-dimensional selector receives a `Size` only when both dimensions
are positive. Putting `if size.height > 0` inside it cannot start an empty
automatic row. After the first choice, the last variant stays while a
required dimension is unavailable.

If a dimension depends on the very content being selected, the container
can stay empty or alternate between two layouts. In a debug build,
`EMPTY_VIEWPORT` names a missing dimension when one side has room and the
first choice is still waiting. Give the missing side an independent size
or use the single-axis rule for the available side. A collapsed 0 × 0
container waits quietly. For a vertically scrolling form, choose by
width inside the scroller or put a two-dimensional choice around the
scroller, where the parent supplies its height.

Changing a rule rechecks the local measurement. A resize within the same
variant preserves the existing content. A different branch in the view
builder has its own identity. Keep editors on one builder path and change
their grid cells to retain text, focus and selection. Use `GeometryReader`
for an exact dimension such as the height of a panel that fills its
column. A threshold describes a range and cannot supply that measurement.

In Gallery, open **Grid**, type a city and resize each form independently.
The width controls the columns. The preview height controls the caption.
The city preview requires both. Shrink the preview and expand it again.
The field and the restored preview should still contain the same city.

## How children come onto their places

When you change what a stack, a grid or a `ZStack` holds - a row added, a size
written anew - its children travel to their new places under the container's
`.motionLaw(_:)`. When the room itself changes - a window resized - they are
in their new places at once, so nothing trails the user's hand.

`.layoutBodies(_:)` gives every child a spring of its own instead, and
`.layoutBody(_:)` gives one to a single child, which wins:

```swift
struct Rows: View {
    @State private var rows = ["Inbox", "Drafts", "Sent"]
    @State private var added = 0

    var body: some View {
        VStack {
            ForEach(rows) { row in
                Text(row)
            }
            Button("Add", action: add)
                .layoutBody(.none)
        }
        .layoutBodies(.onChange(response: .milliseconds(320), damping: 0.7))
    }

    private func add() {
        added += 1
        rows.insert("New \(added)", at: 0)
    }
}
```

| `LayoutBody` | The child |
| --- | --- |
| `.onChange(response:damping:)` | springs onto its new place when you change the layout |
| `.followsLayout(response:damping:)` | does that, and also lags behind a place that keeps moving, as a neighbor grows |
| `.none` | takes its new place at once |

Both springs take 300 milliseconds and never pass the place unless you say
otherwise; a `damping` under 1 passes it and comes back. Where the user asks
for less motion, every child takes its place at once. How a child fades in as it
joins, and out as it goes, is its
[transition](../concepts/motion-and-channels.md#a-view-that-comes-and-goes).

## Scrolling

| The content | Write |
| --- | --- |
| a page of text, a form, a few screens of anything | [`ScrollView`](../controls/ScrollView.md): it builds all of it at once |
| rows of data, any number | [`ItemsView`](../controls/ItemsView.md): it builds what is near the screen |
| cards, one in front | [`CarouselView`](../controls/CarouselView.md) |
| cards along a path of your own | a [`Layout`](custom-layout.md#let-the-hand-move-it) moved by the hand |

A scroller may go in another when they move different ways. The hand's first
direction decides: across, the inner row moves; down, the page does.

```swift
ScrollView {
    VStack {
        Text("New").font(.headline)
        ScrollView {
            HStack {
                ForEach(1...12) { Text("Cover \($0)").width(120).height(80) }
            }
            .spacing(12)
        }
        .orientations(.horizontal)

        Text("All").font(.headline)
        ForEach(1...40) { Text("Title \($0)") }
    }
    .spacing(8)
    .padding(16)
}
```

Two scrollers that move the same way fight for the hand. Give the inner one a
`.height` if it must be there, or make both one list with
[sections](../controls/ItemsView.md#sections-a-header-nothing-to-show).

## A page's safe area

A page has a safe area: the part no bar, notch, keyboard or home indicator
covers. A page's content is in it by itself. What the user sees runs from
the window's edge inward in this order:

```text
the platform's own: the status bar, a notch, the home indicator, the keyboard
  the page's bars: its title and actions, the tabs, the bar at its foot
    the insets, the one written last outermost
      the content
```

So most pages write nothing. One color behind all of it, bars included, is
`.pageBackground`. Rows that scroll under the bars, and what
`.ignoresSafeArea` takes and where it does nothing, are on
[SafeAreaElement](../controls/tiers/SafeAreaElement.md). A colored header up to
the top edge needs both halves: the page's outermost view goes under the
notch, and the header's padding brings its words down again.

```swift
struct Profile: View {
    var body: some View {
        Grid {
            VStack {
                Text("Ada Lovelace").font(.title).textColor(.white)
            }
            .padding(start: 20, top: 72, end: 20, bottom: 20)
            .background(.steelBlue)

            ScrollView {
                VStack { ForEach(1...30) { Text("Note \($0)") } }
                    .spacing(8)
                    .padding(20)
            }
            .gridRow(1)
        }
        .rows(.automatic, .fill)
        .ignoresSafeArea(.top)
    }
}
```

The list still stops clear of the home indicator: only the top was given up. A
desktop window with nothing over its content is safe to its edges, so there
`.ignoresSafeArea` changes nothing and only the padding shows.

## Insets and scroll edges

An inset puts a view along an edge of another, which keeps clear of it. The
field at a page's foot, over the keyboard, is on
[SafeAreaInset](../controls/SafeAreaInset.md), and how rows look as they pass
under a bar or an inset on [ScrollEdge](../controls/ScrollEdge.md). What they
add up to on one page:

```swift
struct Channel: View {
    @State private var path: [Int] = []
    @State private var draft = ""
    @State private var messages = (1...30).map { "Message \($0)" }

    var body: some View {
        NavigationStack($path) {
            ScrollView {
                VStack { ForEach(messages) { Text($0) } }
                    .spacing(8)
                    .padding(16)
            }
            .ignoresSafeArea(.all)          // rows run under the bar and both insets
            .safeAreaInset(edge: .top) {    // under the page's bar
                Text("3 people here").padding(8)
            }
            .safeAreaInset(edge: .bottom) { // on the keyboard while it shows
                HStack {
                    TextEditor($draft).growsWithText(true)
                    Button("Send", action: send)
                }
                .spacing(8)
                .padding(12)
            }
            .pageTitle("Channel")
        } destination: { _ in
            Text("")
        }
        .scrollEdge(.hard, at: .top)        // for every page of the stack
    }

    private func send() {
        messages.append("\(messages.count + 1): \(draft)")
        draft = ""
    }
}
```

| Choose | For |
| --- | --- |
| `.safeAreaInset` | any view of yours along an edge: a composer, a filter, a rail |
| [`.toolbar(.bottom)`](toolbars-and-menus.md#toolbars) | buttons at the foot of a page, drawn by the platform |
| a row of a `Grid` | a footer nothing scrolls under |
| an [`Overlay`](../controls/Overlay.md) | what stays over every page of the window |

Written on the page, an inset belongs to that page. Written on the
`NavigationStack` or the `TabView`, it goes around all of its pages and stays
as they change.

## Right to left

`start` and `end` follow the direction the user's language is written in, and
everything counted across turns with them: a row fills from the right, a grid's
first column is the rightmost, padding, margins and an area of a `ZStack` swap
sides, a carousel's next card comes from the left. You write nothing for it.

Look at any view the other way round without changing your language:

```swift
HStack {
    Image(.person).width(24).height(24)
    Text("Ada")
    Spacer()
    Text("Online")
}
.spacing(8)
.layoutDirection(.rightToLeft)
```

Transforms, drawings and a custom `Layout` keep their shape: a clock does not
turn round. A layout that runs in reading order says
[`.mirrorsRightToLeft(true)`](custom-layout.md#right-to-left).

## Identity across layouts

Moving the same field between cells of a grid preserves its identity.
Replacing it with a field in another `if` branch can lose its caret and focus
even when both fields edit the same binding. To move an editor between
parents, reserve its ID on a common ancestor with
[`.identityScope(keeping:)`](composition-and-identity.md#identity-across-layouts).

## Frame readings

`.samples(\.layoutFrame, into: $room)` writes where a view is into a state,
and `GeometryReader` builds its content from its own size.
[Frame readings](frame-readings.md) covers both.

## Custom layout

When no container has your rule - a day's events, a ring, cards the hand moves
along a curve - `Layout` hands you the room and the children to measure, and
you answer where each one goes. [Custom layout](custom-layout.md) starts with a
day's events and builds up to layouts that measure, travel, and move under the
hand.
