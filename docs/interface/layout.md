# Layout

Choose the container by how its views relate to one another. Its page has its
forms and examples; this chapter has what containers share: how a view gets
its size, what happens when the room runs out, and how one arrangement follows
a room that changes.

| You want | Write |
| --- | --- |
| views side by side, or one under another | [`HStack`, `VStack`](../controls/Stack.md) |
| a row that goes on in the next line | `.wraps(true)` on the [stack](../controls/Stack.md#onto-the-next-line), and `.layoutBodies(.followsLayout())` for its cards to spring to their new lines as the window is resized |
| labels and fields that line up; a bar, content and a footer | [`Grid`](../controls/Grid.md) |
| a view over another: a badge, a shade | [`ZStack`](../controls/ZStack.md) |
| content longer than the screen | [`ScrollView`](../controls/ScrollView.md); [`ItemsView`](../controls/ItemsView.md) for rows of data |
| cards swiped one by one | [`CarouselView`](../controls/CarouselView.md) |
| panels the user resizes | [`SplitView`](../controls/SplitView.md), and [Panels](split-views.md) for a whole window of them |
| a list of places beside the page they open | [`SidebarView`](../controls/SidebarView.md) |
| a header or a field that stays while the content scrolls | [`.safeAreaInset`](#insets-and-scroll-edges) |
| room between views; a line; a ground of color or blur | [`Spacer`](../controls/Spacer.md); [`Separator`](../controls/Separator.md); [`Surface`](../controls/Surface.md) |
| two columns in a wide window and one in a narrow one | [the same views, placed anew](#as-the-room-changes) |
| a rule none of these has | [`Layout`](custom-layout.md) |

## How a view gets its size

A container gives each of its views a slot: a stack its whole breadth, a grid
the cell, a `ZStack` all of its room. **A view fills its slot unless it says
otherwise.** So a button in a `VStack` is as wide as the column. Aligned, it
takes its own size and goes where you say:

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

| Modifier | Says | Unless said |
| --- | --- | --- |
| `.alignment(horizontal:)` | across the slot: `.start`, `.center`, `.end`, at the view's own width, or `.fill` | `.fill`; a `Link` is at its words, at the start |
| `.alignment(vertical:)` | down the slot: `.top`, `.center`, `.bottom`, `.firstBaseline` in a row, or `.fill` | `.fill` |
| `.width`, `.height` | exactly that much, within the bounds below and the slot | what the content needs, or the slot |
| `.minimumWidth`, `.maximumWidth`, `.minimumHeight`, `.maximumHeight` | the bounds; where they contradict, the least wins | none |
| `.margin` | room outside the view, between it and its neighbors | 0 |
| `.padding` | room inside the view's box, around what it holds: a container, a button, a text | 0; a button's is the platform's |
| `.spacing` on a stack, `.rowSpacing` and `.columnSpacing` on a grid | room between children | 0 |

Three rules decide what the table leaves open:

- **A stated size beats filling.** A view with a `.width` keeps it in a wider
  slot and is in the middle, unless it says `.alignment(horizontal:)` too.
- **Along a stack nothing fills but a `Spacer`.** Each child has the length it
  needs. A row or a column that should take what is left goes in a `.fill`
  row or column of a [`Grid`](../controls/Grid.md).
- **Margin or padding.** Padding is inside the background and takes the user's
  tap; margin is outside both.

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

To see the slots, give the container and its children a `.background` of
different colors. In a test, [`frame()`](testing.md#test-a-measured-page)
answers where a view is in a stack, a `ZStack` or a `Layout`; of a grid's
child ask the cell, `try field.expect(ViewContract.gridRow, 1)`.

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

A window is resized, a phone is turned, a sidebar opens. When the same
children need different places, describe the options once on a grid.
The cells and tracks all use its inner width. The threshold is inclusive.

```swift
struct NameForm: View {
    @State private var first = ""
    @State private var last = ""

    var body: some View {
        let row = ByWidth(false).from(480, true)
        Grid {
            TextField($first).placeholder("First name")
            TextField($last).placeholder("Last name")
                .gridRow(row.map { $0 ? 0 : 1 })
                .gridColumn(row.map { $0 ? 1 : 0 })
        }
        .rows(row.map { [.automatic(count: $0 ? 1 : 2)] })
        .columns(row.map { [.fill(count: $0 ? 2 : 1)] })
        .rowSpacing(8)
        .columnSpacing(8)
    }
}
```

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

When the content itself changes, use `Adaptive` in a container whose
width comes from its parent. The first positive layout width selects the
content. Resizing within a range does not by itself rebuild the content.
A switch between different branches inside the builder still gives each
branch its own identity.

Use a width rule for the forecast heading. For the packing summary, choose
from both dimensions and give the container a bounded height too. The first
closure selects a variant and `content:` builds the view for it.

```swift
struct ForecastHeading: View {
    var body: some View {
        let hours = ByWidth(6).from(640, 8).from(1100, 12)
        Adaptive(by: hours) { count in
            Text("Forecast for the next \(count) hours")
        }
        .height(32)
    }
}

struct PackingSummary: View {
    private enum Layout: Sendable {
        case phone, regular, wide, compactLandscape
        static let widths = ByWidth(Self.phone).from(540, .regular).from(768, .wide)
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

Resize the forecast panel and watch the heading change. Give the packing
summary a width of 600 and change its height from 480 to 460. The short count
appears. Keep the selector free of side effects and return a small, equatable
value. Use `GeometryReader` where every change in size matters.

Use a grid rule for a change that must take effect during measurement.
A tablet's window can be as narrow as a phone's.
Read it from a view whose width does not depend on the answer, or the two
arrangements take turns. [Frame readings](frame-readings.md) says the rest.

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

A view keeps its state, its caret and the keyboard while it stays in one
parent. To move it to another - an editor from one panel to the next - reserve
its ID on an ancestor of both with `.identityScope(keeping:)`:
[Identity across layouts](composition-and-identity.md#identity-across-layouts).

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
