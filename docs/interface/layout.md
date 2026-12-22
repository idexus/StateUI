# Layout

Start with the relationship between the children. StateUI applies the same
layout rules across platforms, using the native size of each control.

| I want to… | Start with | Typical use |
| --- | --- | --- |
| Arrange views horizontally | [`HStack`](#stacks) | A row of actions. Add `.wraps(true)` to continue on another line. |
| Arrange views vertically | [`VStack`](#stacks) | A form or a title above a list. |
| Layer views | [`ZStack`](#layers) | A badge over a picture or a preview over a panel. |
| Align views across rows and columns | [`Grid`](#grid) | A set of labels and fields sharing column widths. |
| Let the user resize adjacent panels | [`SplitView`](#split-views) | An editor beside its preview. |
| Decide where each child goes | [`Layout`](#custom-layout) | A custom arrangement based on the available space, measured children, or a gesture. |

Combine these views as needed. If only the axis changes, use one
[`Stack`](#stacks) with a changing orientation. To move a live view between
different parents, see [Identity across layouts](#identity-across-layouts).
For content larger than the available space, choose [scrolling](#scrolling)
or a [collection](#repeated-content-and-collections). Check the
[platform contract](../platform-contract.md) for each view and the
specific features you need.

## Size, margin, padding, and alignment

Every eligible view can state requested, minimum, and maximum dimensions:

```swift
Text("Summary")
    .width(240)
    .minimumHeight(44)
    .alignment(horizontal: .center, vertical: .top)
    .margin(horizontal: 16, vertical: 8)
```

A request is input to measurement, not a promise that the platform has that
much room. Minimum and maximum values bound the request. The enclosing layout
still decides the final rectangle. On the Web a view stands no shorter than its
padding and border, as CSS keeps every box - a padded text as much as a field
or a button its style pads: a `.height(0)` there leaves it that tall, and the
layout makes room for what it stands.

`margin` is outside a view. `padding` is inside controls and containers that
own content padding. `Insets` can be supplied as one value, horizontal and
vertical values, or four edges. `.alignment(horizontal:vertical:)` places a
view in the slot its parent assigns: across it at the start, center or end,
which follow the writing direction, down it at the top, center or bottom, or
filling it. Each label takes a value or a state, and an axis left out keeps
where it sits.

An explicit size wins over `.fill`: a view with a `width` keeps that width,
held within its own minimum and maximum and the room its slot has, even in a
slot that would stretch it. A filling view that stops short of its slot,
because of an explicit size or a maximum, stands in the middle of the slot.
Without either, `.fill` takes the whole slot.

Down a row, `.firstBaseline` rests a view's first line of words on one line
with the row's other views aligned so - a label and a value of other sizes
read as one line; a view with no words rests its foot there, and a stack its
first child's line. Anywhere else - in a column - it is the top, as `.top`.
`.firstBaseline` is a vertical value only:

```swift
HStack {
    Text("Total")
        .font(.size(13))
        .alignment(vertical: .firstBaseline)
    Text("€120")
        .font(.size(34))
        .alignment(vertical: .firstBaseline)
}
.spacing(8)
```

`layoutDirection` lays a view and everything under it out right to left or
left to right: a row fills from the right, a view aligned to `.start` stands
at the right, a grid's first column is the rightmost, a `CarouselView`'s cards
stand in the mirror, and padding and margins swap sides. A view left at
`.inherited`, the default, takes its parent's direction, and the top of the
tree the direction the user's language is written in. Transforms and drawings
keep their original shape. A [custom `Layout`](#custom-layout) mirrors its
placements only when you set `.mirrorsRightToLeft(true)`.
`zIndex` orders the overlapping children of a `Grid` or a
`ZStack` without changing their places: a higher one is drawn over a lower
one, and children of the same `zIndex` in the order they are written.

## Visual transforms

`ViewTransform` is one ordered value for planar movement, turning, and sizing.
It is applied about the view's pivot - its center unless `pivotX`/`pivotY`
say otherwise - after layout has assigned the view's rectangle, so it changes
the drawing without changing measurement or arrangement:

```swift
Rectangle()
    .fill(.cornflowerBlue)
    .width(80)
    .height(80)
    .transform(.rotate(15).scale(1.1).translate(20, 0))
```

Read a chain from left to right. Every operation acts after everything written
before it. Consequently, `.rotate(45).translate(100, 0)` turns the view and
then moves it right in parent coordinates, while
`.translate(100, 0).rotate(45)` also rotates the earlier displacement.

| Operation | Meaning |
| --- | --- |
| `translate(x, y)` | moves in device-independent units |
| `rotate(degrees)` | turns clockwise in the screen plane |
| `scale(factor)` | scales both axes about the center |
| `scaleX(factor)`, `scaleY(factor)` | scales one axis |
| `turn(degrees)`, `tilt(degrees)` | draws a deterministic flat view of a vertical or horizontal turn - not `.rotationY`/`.rotationX`, the platform's own three-dimensional turn |
| `skew(x, y)` | adds an ordered shear to the transform matrix |

The core composes the matrix before it reaches a host. A native view surface is
represented by translation, planar rotation, and two scales. That preserves
all such chains, but an ordered chain that genuinely contains shear—such as a
one-axis scale after an earlier rotation—keeps its move, rotation, and sizes
while omitting the slant. `turn` and `tilt` are flat projections rather than
platform camera transforms, and stop shrinking at a right angle.

Shapes accept the same value through `geometryTransform`. A shape is redrawn
from the full matrix in its own coordinate system, so `skew` is preserved
there. This is distinct from `transform`, which moves the already drawn view
about its center.

Transforms are visual, not layout. They move no layout frame: a reading of
where the layout puts the view - `.onFrameChanged`, `\.layoutFrame` - stays
where it was, while one at `stage: .presentation`, where the view is drawn,
follows a translation. Changing a layout property such as `width` reports at
both stages, because it changes the settled rectangle. Host support for transform member groups remains explicit
in the [platform matrix](../platform-contract.md#shared-view-members).

## Stacks

`Stack(.horizontal)` places its children in reading order. `Stack(.vertical)`
places them top to bottom. `HStack { … }` and `VStack { … }` are short forms
of those initializers and return the same `Stack`. An axis supplied by state
changes the placement of the existing children.

```swift
struct RevisionActions: View {
    @State private var vertical = false

    var body: some View {
        VStack {
            Stack(vertical ? .vertical : .horizontal) {
                Button("Previous change") {}
                Button("Next change") {}
            }
            .spacing(8)

            Toggle("Vertical", isOn: $vertical)
        }
    }
}
```

Stacks can nest:

```swift
VStack {
    Text("Account")

    HStack {
        Button("Cancel") {}
        Button("Save") {}
    }
    .spacing(8)
}
.spacing(16)
.padding(24)
```

A row with less room than its children need takes it from its words: a
button, a toggle or a picture keeps its width, and the labels share what the
others leave in proportion to their natural widths - wrapping to it, or
ending where the room does when kept to `.maximumLines(1)`. A label that
states its own width keeps it.

A stack with `.wraps(true)` starts a new line when the next child and its
gap would exceed the available length. A horizontal stack wraps into rows
at a finite width. A vertical stack wraps into columns at a finite height;
a vertical scroller offering unbounded height leaves it in one column.
Children still measure text at its physical width.

`.spacing(8)` leaves eight units between children and between wrapped lines.
`.lineSpacing(16)` overrides the second distance. Use `.lineSpacing(0)` for
touching lines with spaced children. Modifier order does not change these
two distances. `.lineAlignment(.center)` centers each shorter line along
the stack's axis.

The [migration notes](../../CHANGELOG.md) cover existing wrapped
rows whose lines touch and styles that target one orientation.

Start with a wrapping stack for a row of commands. Each button keeps its
own action as the available width changes.

```swift
struct WrappingActions: View {
    @State private var choice = ""
    var body: some View {
        HStack {
            Button("Review") { choice = "Review" }
            Button("Approve") { choice = "Approve" }
            Button("Return for changes") { choice = "Return" }
            Text(choice)
        }
        .wraps(true)
        .spacing(8)
    }
}
```

```swift
struct Tags: View {
    let names = ["Swift", "Layout", "State", "Motion", "Channel", "Native"]

    var body: some View {
        Stack(.vertical) {
            ForEach(names) { name in Text(name) }
        }
        .height(80)
        .wraps(true)
        .spacing(8)
        .lineSpacing(16)
    }
}
```

Each line allocates its own remaining space to a spacer. In a horizontal
line, children aligned to `.firstBaseline` rest on that line's baseline.

In a style sheet, `Style<Stack>(orientation: .horizontal)` selects rows
and `Style<Stack>(orientation: .vertical)` selects columns. Changing a
stack's axis selects its matching style. Both short forms accept
`StyleKey<Stack>`.

The content closure is retained and described when the differ asks for the
container's children. A state read inside that closure belongs to the
container's description scope, which can keep invalidation narrower than a
read in an outer composed view.

### Spacer, Surface and Separator

A `Spacer` pushes: it takes the room its stack's other children leave along
the stack's axis, shared alike when there are several. A `Separator` is the
platform's own separator line, drawn across its stack:

```swift
VStack {
    HStack {
        Text("Draft")
        Spacer()
        Button("Send") {}
    }

    Separator()

    Text("Sent a minute ago")
}
.spacing(8)
.padding(16)
```

A spacer asks for no room of its own, so a stack only as long as its children
leaves it none. One that asks a length along the axis - `.preferredWidth` in
an `HStack`, `.preferredHeight` in a `VStack` - is a gap of that length in a
stack only as long as its children, and keeps it while there is room:

```swift
HStack {
    Text("Draft")
    Spacer().preferredWidth(24)
    Button("Send") {}
}
.alignment(horizontal: .start)
```

In more room every spacer grows from the length it asks by the same amount;
in less the spacers give it back in proportion to it, each down to its
`.minimumWidth`, before the row's words yield any of theirs. A row that wraps
breaks its lines at the length a spacer asks. A spacer given a length along
the axis - `.width(12)` in an `HStack` - is a gap of exactly that length, and
`.minimumWidth` or `.maximumWidth` bound one that grows. Among a menu's entries a `Separator` is
the menu's own line
([menus](navigation-and-presentation.md#menu-bars-and-context-menus)).

A `Surface` takes the room it is offered: in a `ZStack`, a grid's cell or a page
the whole room, across a stack its breadth - and along a stack only the length
it states. It is made of what its initializer gives it - a color, a gradient,
a blur or glass (*Materials*, in *Styles and drawing*) - in its box's shape,
outlined where it says so. A spacer is room too, and is drawn alike:

```swift
VStack {
    Text("Inbox")
    Surface(.gray)
        .height(1)
    Spacer()
        .background(.cornflowerBlue)
    Text("Archive")
}
.height(200)

ZStack {
    Text("Behind the glass")
    Surface(.glass(.clear))
        .shape(.capsule)
        .stroke(.white)
    Text("Over it")
}
.height(120)
```

`Surface(.gray).height(1)` is a rule; a surface stating no length along a stack
stands none long there, while the blue spacer takes the rest. What a surface is
made of is its background, so a later `.background` replaces a color or a
material it was made of; one made of a state, `Surface($tint)`, shows the state
while it is carried. `Surface()` is
clear and still takes the user's touch, a region for a gesture. A figure - its
line dashed or joined, its corners rounded one by one - is a shape: a
`Rectangle`, a `Capsule`, a `Path`.

### How children come onto their places

A stack, a grid and a `ZStack` bring a child onto a new place under their
`.motionLaw(_:)` when the tree changes them - a row added, a size said anew -
and stand it there at once when the room itself moves. `.layoutBodies(_:)`
says otherwise for every child of a layout, and `.layoutBody(_:)` for one
child, which wins:

```swift
struct Rows: View {
    @State private var rows = ["Inbox", "Drafts", "Sent"]

    var body: some View {
        VStack {
            ForEach(rows) { row in
                Text(row)
            }
            Button("Add") { rows.insert("New", at: 0) }
                .layoutBody(.none)
        }
        .layoutBodies(.onChange(response: .milliseconds(320), damping: 0.7))
    }
}
```

A `LayoutBody` is one of three. `.onChange(response:damping:)` brings the
child onto a new place on a spring when the tree changes the layout, whatever
the layout's own motion; `.followsLayout(response:damping:)` does so whenever
the place moves - on a
frame too, as a neighbor grows under a state the host animates - so the
child lags behind its place and settles onto it; `.none` stands the child at
its place at once. A body takes a spring and no other motion: following a
place that keeps moving is what a spring does, and an eased length has no
way to say when it began. Under less motion every child stands at its
place. The same two modifiers apply to children of a
[custom `Layout`](#custom-layout).

## Split views

[Review desk](#review-desk) shows an editor with its own tools beside a preview.
To move the editor between panels, see
[Identity across layouts](#identity-across-layouts).

[Split view API](split-view-api.md) covers panel lengths, dividers and editing
saved sizes. [Studio](../../apps/Studio) builds a tabbed document workspace
with these primitives.

`SplitView(.horizontal)` places panels side by side in reading order, with a
vertical divider between neighbors. `SplitView(.vertical)` places panels one
above the next. The split keeps its children's identities when its axis changes.
Drag a divider to give room to one neighbor and take the same amount from the
other; the keyboard stays where it was, so typing goes on where it went.
A divider the keyboard reaches takes the arrow keys along the split's axis.
Home and End move it to its limits. Escape cancels a drag.
On a scrolling page, drag an adjustable divider to resize its panels. A swipe
on the surrounding content still scrolls the page.

```swift
struct RevisionComparison: View {
    @State private var vertical = false
    @State private var draft = "let value = 2"

    var body: some View {
        VStack {
            SplitView(vertical ? .vertical : .horizontal) {
                Text("let value = 1").splitLength(.fill)
                TextEditor($draft).splitLength(.proportional(2))
            }
            .height(180)

            Toggle("Place working copy below", isOn: $vertical)
        }
    }
}
```

A panel's `.splitLength` defaults to `.fill`. `.proportional(2)` takes two
shares of the available space, `.automatic` asks the panel for its natural
size, and `.fixed(120)` reserves exactly 120 units. A panel's minimum and
maximum sizes limit the divider's travel on the relevant axis. With fewer
than two visible panels there is no divider to move. Each axis keeps its own
adjustments. An explicit child `.id` associates those adjustments with the
same panel across insertion and reordering.

The sizes the user gives are a value, `SplitViewLayout`, which a state keeps
when the split is lent it: `SplitView(.horizontal, layout: $split) { … }` shows the
sizes the state holds and writes into it each one the user gives, along either
axis, the other axis's kept for when the split turns. Kept under
`@State(sceneKey:)` the sizes come back with the window, under
`@State(persistentKey:)` with the application, written down as text. A panel is
named in it by its `.id` - text, a whole number, or a case spelled by one - and
else by its place among the panels, and each size keeps the length the panel
declared: a panel declared otherwise, or gone, stands at its declared length,
and the size stays in the layout until the user next sizes that axis. Text that
is no layout leaves the one declared, and `SplitViewLayout()` - every panel at
its declared length - puts the sizes back.

```swift
extension SceneKey where Value == SplitViewLayout {
    static var reviewSplit: Self { Self("reviewSplit") }
}

struct Review: View {
    @State(sceneKey: .reviewSplit) private var split = SplitViewLayout()

    var body: some View {
        SplitView(.horizontal, layout: $split) {
            Text("Source").id("source")
            Text("Preview").id("preview")
        }
        .toolbar { Button("Reset sizes") { split = SplitViewLayout() } }
    }
}
```

A fixed slot keeps its declared length even when its child needs more room.
The child scrolls within that slot. When the sum of the panels' minima and
the dividers exceeds the available room, the split itself scrolls. Inside a
scroller that offers an unbounded length, the split measures at the panels'
natural sizes.

`DividedElement` supplies `.dividerThickness` to a split view and its style.
The standard divider takes 6 points. A binding can change its thickness
without rebuilding the panels. The
host provides the standard line and a larger target for the pointer, touch
and accessibility.

`.dividerStyle(_:)` chooses a standard look, a `SplitDividerStyle`, for every divider, from the same
tier, so a style sets it too. `.line` keeps the platform's line and draws it in
the accent under the pointer, while the user drags it; a divider the keyboard reaches lights nothing by its focus alone. `.capsule` and `.dots` show a short
capsule or three small dots on every divider while the pointer moves over the
element and fade after it, each in the accent when lit; on a touch screen they
stand while a divider is adjusted. The dots take a narrower divider, 4 points
where no thickness is written; on a phone or a
tablet, where a finger adjusts it, the dots and their divider - 6 points - and
the capsule stand half as large again. Without a look the platform's line
stands.

```swift
SplitView(.horizontal) {
    Text("Source")
    Text("Preview")
}
.dividerStyle(.dots)
```

Use `.divider { … }` to draw the appearance inside that space yourself; it
stands over any look. The context's `orientation` describes the line itself.

```swift
SplitView(.horizontal) {
    Text("Source")
    Text("Preview")
}
.dividerThickness(10)
.divider { divider in
    let resting: Color = divider.isHovered ? .lightGray : .gray
    Capsule()
        .fill(divider.isResizing ? Color(hex: 0x90EE90) : resting)
        .width(3)
        .height(24)
        .opacity(divider.isRevealed ? 1 : 0)
}
```

This grip is light green during the drag. Lifting a finger restores gray even
while the divider retains keyboard focus. A mouse hovering over it sees light gray.
A clear `Surface()` in the closure leaves an empty, adjustable gap.
`isRevealed` lets a custom grip appear when the pointer moves in the split;
focus and dragging keep the grip visible. With touch input, each split keeps
all its available grips visible while you adjust a divider in the same or another split.
A custom drawing can read `isAdjustable` to distinguish a fixed boundary.
The divider owns input and accessibility for its decoration. Try both layouts
under **Layout → SplitView** in the Gallery. `SidebarView` presents an adaptive sidebar and detail
at the root of a window or sheet. [Sidebar view](navigation-and-presentation.md#sidebar-view)

A panel can follow the keyboard as it moves through an editor or any of its
controls. `.onFocusWithinChanged { inside in … }` reports entering or leaving
the layout once. Moving between two controls within the same panel keeps it
active. On a device with a docked on-screen keyboard, a view can read
`isOnScreenKeyboardVisible` from its window session before changing the layout
in response to a shorter viewport.

## Identity across layouts

An `.id` normally identifies a view among the children of one parent.
To move a view to a different parent and keep its local `@State`, give both
locations the same ID and reserve it once with `.identityScope(keeping:)`
on a common ancestor that stays in the tree. Keep that ancestor inside
one page. For example, put the scope on a `SplitView` containing both
panels, inside the [navigation stack](application-and-sessions.md#what-a-view-says-of-its-page).

Press the counter a few times, then move it between the stack and the grid.
The count belongs to `Counter` itself. The parent only decides where it goes.

```swift
import StateUI

struct Counter: View {
    @State private var count = 0

    var body: some View {
        Button("Count \(count)") { count += 1 }
    }
}

struct MovingCounter: View {
    @State private var onRight = false

    var body: some View {
        VStack {
            Toggle("Move to grid", isOn: $onRight)
            HStack {
                VStack {
                    if !onRight { Counter().id("counter") }
                }
                Grid {
                    if onRight { Counter().id("counter") }
                }
            }
            .identityScope(keeping: ["counter"])
        }
    }
}
```

Keep the view type and ID stable. Show the ID in at most one place at a
time. A second visible occurrence in the same scope reports a diagnostic.
The nearest scope controls lookup. Giving the stack and the grid separate
scopes would give each its own counter, even with the same ID.

### Moving an editor between panels

Use the same rule for nested splits. The outer split owns the scope, so
the editor can move even if its old panel disappears in the same update.

```swift
import StateUI

struct MovingEditor: View {
    @State private var show = true
    @State private var draft = "First draft"

    var body: some View {
        let view = TextEditor($draft)

        VStack {
            Toggle("Editor on the left", isOn: $show)
            SplitView(.horizontal) {
                SplitView(.vertical) {
                    if show {
                        view.id("1")
                    }
                }
                SplitView(.vertical) {
                    if !show {
                        view.id("1")
                    }
                }
            }
            .identityScope(keeping: ["1"])
        }
    }
}
```

For tabs, pass the IDs of **all open tabs** to `keeping:`. A tab first
creates its editor when shown. While its ID remains reserved, a hidden
editor stays alive with input disabled. Close the tab by removing both
the editor and its ID from the scope. Each window can reuse the same IDs
in its own scope. See [State follows identity](composition-and-identity.md#state-follows-identity)
for the lifetime of a view outside a scope.

## Grid

A grid owns row and column definitions; each child states its cell and spans:

```swift
@State var name = ""

Grid {
    Text("Name")

    TextField($name)
        .gridColumn(1)

    Button("Save") {}
        .gridRow(1)
        .gridColumnSpan(2)
}
.rows(.automatic, .fill)
.columns(.automatic, .fill)
.rowSpacing(8)
.columnSpacing(12)
```

`GridLength` has four useful spellings:

| Value | Meaning |
| --- | --- |
| `.fixed(100)` | 100 device-independent units |
| `.automatic` | enough room for measured content |
| `.fill` | one share of remaining room |
| `.proportional(2)` | two shares of remaining room |

Rows or columns alike are written once, with their count:
`.rows(.fill, .automatic(count: 2), .fill(count: 5), .fixed(80))` is nine rows, and
`.columns(.fill(count: 4))` four equal columns. Each spelling takes `count:`,
and each is a `GridTracks`: a run of tracks as long as one `GridLength` says.

Tracks worked out as the program runs - a column for each field a record
shows - come as a list: `.columns(fields.map { .fixed($0.width) })`. Any
collection of `GridTracks` is taken; an empty one says what `.columns()` says.

A grid's own width, where its room does not decide it, is the least at which
every child fits its cell - a child spanning several tracks asks its room of
all of them - with each proportional track at its share: shares stand as
written, and words that fit in their cell stand on one line.

An omitted row or column is zero. An omitted span is one. Several children may
occupy the same cell; they overlap and `zIndex` decides drawing order.

Grid definitions are data. Changing a definition keeps child identities and
rearranges the existing controls, and each child rectangle travels to its new
place under the grid's layout motion rather than being described frame by
frame - see [Motion and channels](../concepts/motion-and-channels.md).

## Layers

`ZStack` lays its children one over another. Each child stands in its area -
the whole room within the stack's padding, or the rectangle it names with
`.area` - by its own alignments, as in any layout:

```swift
ZStack {
    Rectangle()
        .fill(.cornflowerBlue)

    Text("Bottom right")
        .alignment(horizontal: .end, vertical: .bottom)

    Rectangle()
        .fill(.orange)
        .area(.proportional(Rect(x: 0.5, y: 0, width: 0.5, height: 1)))
}
.height(240)
```

`.absolute(_:)` names an area by a `Rect` in device-independent units
from the top left of the room inside the stack's padding;
`.proportional(_:)` names one by a `Rect` in fractions of that room, so
`.proportional(Rect(x: 0.5, y: 0, width: 0.5, height: 1))` is its right half whatever the stack's size
(left to right; a right-to-left stack mirrors the area, so there it is the
left half). A child fills its area unless its size or alignment says otherwise. A later
child is drawn over an earlier one, and `zIndex` reorders them without moving
anything. The stack needs the room its neediest child needs at its natural
size.

Layers are for overlays, badges and externally calculated positions. They are
not a reason to reproduce ordinary stack or grid behavior in application code.
A badge over a view is a ZStack of the view and the badge aligned to a
corner; a picture behind words is a ZStack with the picture first. Either
counts towards the stack's room, so a badge or a picture larger than the view
makes the stack larger - give it a size, or keep it smaller. What stays over
every page of a window is declared with `.overlays { }` on the window's page
([Over every page](navigation-and-presentation.md#over-every-page)).

## Scrolling

`ScrollView` owns one viewport and describes all descendants it contains:

```swift
@State var offset = Point.zero

ScrollView {
    VStack {
        ForEach(1...100) { row in
            Text("Row \(row)")
        }
    }
}
.scrollOffset($offset)
.scrollIndicator(vertical: .automatic)
```

The `Point` binding is two-way. A program write moves the viewport; native
scrolling reports the standing offset into the same state. `offset` is where
the viewport is going, and `.samples(\.scrollOffset) { … }` reads where it
stands as each frame is shown.

`.scrollIndicator(horizontal:vertical:)` says whether each bar is drawn -
`.automatic`, `.visible` or `.never` - the bar along the bottom by
`horizontal`, the bar down the side by `vertical`. Each label takes a value or
a state, and a label left out leaves its bar as it stands.

Where a scroller comes to rest is the platform's, with the platform's own
deceleration. `onScrollStopped` runs once a movement has ended, and a write to
the offset from there carries the viewport on to a resting place of the
author's own:

```swift
@State private var offset = Point(x: 0, y: 0)
@State private var stands = Point(x: 0, y: 0)
let cards = Text("Cards")

ScrollView { cards }
    .orientations(.horizontal)
    .scrollOffset($offset)
    // The last reading is taken before the scroller says it stopped.
    .samples(\.scrollOffset, into: $stands)
    .onScrollStopped {
        let card = (stands.x / 320).rounded()
        offset = Point(x: card * 320, y: 0)
    }
```

The write is a destination, so the host carries the viewport there from where
it stands.

A scroller must own a bounded viewport. Putting it in a parent that measures
it to the full content length leaves nothing to scroll. Avoid nesting two
scrollers in the same direction unless the inner viewport independently owns
that gesture and size.

Orthogonal nesting has one deterministic gesture rule: a one-axis scroller
handles movement along its enabled axis and passes a dominant movement on its
disabled axis to the nearest enclosing scroller. A horizontally overflowing
code listing inside a vertical page therefore keeps horizontal input while the
page continues moving under vertical input.

`ScrollView` is eager. It is not a virtualized data collection.

For a gesture that moves cards along a path, use a
[custom `Layout`](#custom-layout) with `.interaction(_:)` and
`.translation(_:unit:)`. Each gesture changes the layout's parameters.

## Repeated content and collections

`ForEach` expands application data into identified children:

```swift
struct Item: Identifiable {
    let id: Int
    let title: String
}

struct Row: View {
    let item: Item
    var body: some View { Text(item.title) }
}

let items = [Item(id: 1, title: "One"), Item(id: 2, title: "Two")]

ForEach(items, id: \.id) { item in
    Row(item: item)
}
```

Use it for finite content in stacks, grids and other view builders; a menu
takes an array of items, and a `Canvas` drawing repeats with a plain `for`. A
plain `for` is intentionally not accepted by `ViewBuilder`, because the
builder must know stable identity rather than receiving only positions.

Many items - more than a screen holds - belong in an `ItemsView`, which
builds only the items the platform's own collection shows
([Controls and input](controls-and-input.md#collections)).

## Frame readings

Frame observation is opt-in. A view without a frame modifier creates no frame
subscription. Any view can report its rectangle when that rectangle changes:

```swift
@State private var rect = Rect.zero
@State private var windowRect = Rect.zero
@State private var safeRect = Rect.zero

Text("Measured")
    .onFrameChanged { rect = $0 }
    .onFrameChanged(in: .global) { windowRect = $0 }
    .onFrameChanged(in: .safeArea) { safeRect = $0 }
```

There are three readings of the same native measurement:

| Surface | Use |
| --- | --- |
| `.samples(\.layoutFrame, into: $room)` | the parent-space rectangle read by its key into a state, once the frame showing it is shown |
| `.onFrameChanged(in:)` | a handler run after layout for one selected coordinate space |
| `GeometryReader` | local content rebuilt from its last measured rectangle |

A view has two rectangles. A reading by key names the rectangle itself, and
a handler names the one it wants with `stage:`, a `ViewFrameStage`:

| The rectangle | Its key | A handler's stage |
| --- | --- | --- |
| where the view's layout puts it | `\.layoutFrame` | `.layout`, unless said |
| the rectangle around the view as it is drawn | `\.presentationFrame` | `.presentation` |

```swift
@State private var placed = Rect.zero
@State private var drawn = Rect.zero
@State private var lifted = false

Text("Card")
    .scale(lifted ? 1.2 : 1)
    .samples(\.layoutFrame, into: $placed)
    .samples(\.presentationFrame, into: $drawn)
```

At rest, under no transform, the two are one rectangle. They part in two
cases:

- A transform - `.translationX`, `.rotation`, `.scale` - moves what is drawn
  and not the layout: `placed` stands still while `drawn` grows with the
  card.
- A view on its way to a new place - a row its stack moves, a
  [body](#how-children-come-onto-their-places) coming onto its place - is,
  for the layout, already where it is going: `placed` changes once, as the
  layout decides, while `drawn` says every step of the way.

The presentation's rectangle is the view's own: a transform on a layout
above it is not in it, nor a tilt (`.rotationX`, `.rotationY`). Reading a
frame, at either stage, changes nothing about how anything moves.

A view can also be asked once, through its handle, how it stands now:

```swift
struct Card: View {
    @State private var card = Control<Rectangle>()
    @State private var lifted = false
    @State private var said = ""

    var body: some View {
        VStack {
            Rectangle()
                .width(120)
                .height(80)
                .scale(lifted ? 1.2 : 1)
                .control(card)
            Button("Lift") { lifted.toggle() }
            Button("Where is it?", policy: .ignoreWhileRunning) {
                let sample = try await card.presentationSample()
                said = "drawn \(Int(sample.presentationFrame.width)) wide, at \(sample.scaleX) times its size"
            }
            Text(said)
        }
    }
}
```

`presentationSample()` answers a `PresentationSample`: `layoutFrame` and
`presentationFrame`, the two rectangles above in what holds the view, and
`translation`, `scaleX`, `scaleY`, `rotation` and `opacity` as the view is
drawn at that moment - pressed while the card grows, it says the size the
movement has reached. It is one reading: what must follow a view as it
moves reads its frame or the state that moves it. A view not yet laid out,
or no longer shown, throws as any handle on a view not shown does.

A frame read into a state is useful when an engine or authored layout needs
the native rectangle without making a body read it:

```swift
@State private var room = Rect.zero
@State private var columns = 1.0
let tiles = Text("Tiles")

Grid { tiles }
    .samples(\.layoutFrame, into: $room)
    .engine(following: $room) { _ in columns = max((room.width / 240).rounded(.down), 1) }
```

Naming `$room` is not a state read and therefore causes no body rebuild by
itself. The state is handed the standing parent-space rectangle as the reading
begins and again as the rectangle changes - once the frame showing it is
shown, or as the platform's layout pass ends; a write of the application's
own to it sets no native frame. A body that separately reads `room` still
follows ordinary state invalidation, and an engine listing the state in
`following:` wakes as the reading lands.

One number of a frame is a key of its own - `x`, `y`, `width`, `height` -
delivered as that number changes: a view moved aside, as wide as it was, says
no width.

```swift
@State private var columns = 1
let tiles = Text("Tiles")

Grid { tiles }
    .samples(\.layoutFrame.width) { width in
        let next = max(1, Int((width / 240).rounded(.down)))
        if columns != next { columns = next }
    }
```

A frame's reading is a reading like any other: it takes a cadence, begins
with where the view stands, and ends with its view
([the channel and sampled readings](../concepts/state-and-reactivity.md#the-channel-and-sampled-readings)).
A handler, `.onFrameChanged`, hears the frame in the layout's own pass, in
any coordinate space.

The coordinate spaces are:

| Space | Origin |
| --- | --- |
| `.parent` | the enclosing layout's content area |
| `.global` | the current window |
| `.safeArea` | window coordinates measured from the origin where this branch can safely place content |

One host report carries the parent rectangle plus the same origin converted to
global and safe-area coordinates. At the layout's stage every space reads
where the layout placed the view: a transform - a move, a turn, a size, on
the view or a layout above it - moves what is drawn, never that frame, in
any space. Each modifier selects
its own space and deduplicates independently. Thus an ancestor scroll can notify a `.global`
listener while a `.parent` listener on the same view remains quiet.

A subscribed view reports after its first layout and whenever any fact needed
for the selected answer changes:

- its own measured or arranged rectangle;
- an ancestor's position;
- an ancestor scroll that moves it relative to the window or safe area.

The host coalesces a settled layout update, and StateUI suppresses an equal
rectangle for each handler. A handler recreated by a body rebuild starts with
no remembered rectangle and can therefore receive the standing value once
again. A malformed frame payload is rejected rather than delivered as a
partial rectangle.

The handler runs as an ordinary StateUI event after layout. It may write state;
such a write requests a later description. A handler that awaits names what a
newer rectangle does while it runs: `.onFrameChanged(policy: .cancelPrevious) { frame
in … }`. The
report never changes layout by itself, nor any motion. At the layout's stage
a visual transform never reports, because it does not alter the layout
rectangle; an animated layout property - a width on its way - reports the
rectangles that the host actually settles.

`GeometryReader` hands its content a `ViewGeometry`: the reader's `size`, its
`frame` in its parent, and `frame(in:)` in a `CoordinateSpace` - `.parent`,
`.global` or `.safeArea`, as `.onFrameChanged(in:)` takes it too. The reader
owns each fact as a state of its own: of its measurements, only the facts its
content reads build that content again, so content reading the size stands
still as a scroll moves the reader in the window. The geometry stays tied to
the reader - a rectangle taken from it is that moment's, the geometry kept in
an action answers with the latest. Its closure runs once the
first native frame report supplies the measurement; until then the reader
holds nothing:

```swift
GeometryReader { geometry in
    Text("\(Int(geometry.size.width)) x \(Int(geometry.size.height))")
}
```

Use a reader when layout-derived content belongs locally. Use
`onFrameChanged` when another owner genuinely needs the measurement. Avoid
feedback where a measurement directly changes the dimension being measured
without a stable stopping condition. A size derived from measurement says
`.motionLaw(.none)` - nothing says it for the author: a measured size left to
travel crawls after every change of the measurement, and can feed
intermediate measurements back into the same calculation.

## A layout's own box

A stack, a grid or a ZStack paints its own box: its background, filled to the
shape it names, and an outline on that shape. There is no separate view to
wrap content in for a card - the layout holding the content is the card.

```swift
VStack {
    Text("Cheese")
    Text("Aged twelve months")
}
.padding(14)
.background(Color(hex: 0xF4F4F4))
.shape(.roundedRectangle(8))
.stroke(Color(hex: 0xD0D0D0))
.lineWidth(1)
.clipsContent(true)
```

`shape` is `.rectangle`, `.roundedRectangle(radius)`, `.capsule` or `.ellipse`.
A corner rounds no more than half the shorter side, so a radius larger than
that rounds a wide box's ends whole; `.capsule` asks for exactly that at any
size - a pill-shaped button or tag keeps round ends as its words grow. The
outline is drawn inside the layout's bounds and never pushes its children in; that is
the padding's work. `clipsContent(true)` cuts what the layout holds to the
shape, so a picture in a rounded card has rounded corners; without it the shape
is drawn and nothing is cut. A dashed outline belongs to a shape: lay a
`Rectangle` with a dash pattern over the layout in a `ZStack`.

## Safe areas and clipping

Every room a page stands in - a window, a sheet, a popover - has a safe area:
the part of it clear of what stands over the page there. That is a phone's
status bar, notch and home indicator, the keyboard, a popover's arrow, and the
page's own bars - a stack's, the tabs', a sidebar view column's part of the bar,
its bar at its foot.
A page's own content - a layout, a `ScrollView`, an `ItemsView` - stands clear of all of it by default; `ignoresSafeArea`
names the edges it runs under instead - `.all` edge to edge, `.top`,
`[.start, .top]` - so its background colors the status bar's strip and its
rows scroll under a translucent bar, the first and the last stopping clear
of it. The start and the end are the layout's own: right to left, the start
is the right edge.

```swift
import StateUI

struct Header: View {
    var body: some View {
        VStack {
            Text("StateUI")
        }
        .padding(start: 20, top: 60, end: 20, bottom: 20)
        .background(.steelBlue)
        .ignoresSafeArea(.all)
    }
}
```

Words under the bars are hidden by them, so a layout that runs under them
pads its words clear. A bar a platform stands beside the page rather than
over it has nothing to run under, and a desktop window with nothing over its
content has its whole room safe. A header or a footer of a page's content, or of a panel, is an
[inset](#insets-and-scroll-edges).
`clipsContent` controls whether descendants may draw
outside the assigned rectangle, cut to the layout's shape where it names one.
The [platform contract](../platform-contract.md) says where each is realized.

## Insets and scroll edges

`.safeAreaInset(edge:)` stands a view along an edge of another, which keeps clear of it - a header of a panel, a rail
beside a document, a field at the foot of a page:

```swift
import StateUI

struct NotesPanel: View {
    var body: some View {
        ScrollView {
            VStack { ForEach(1..<41) { Text("Line \($0)") } }
                .spacing(10)
        }
        .ignoresSafeArea(.top)
        .safeAreaInset(edge: .start) { Text("Outline").width(120) }
        .safeAreaInset(edge: .top) { Text("Note").padding(12) }
    }
}
```

The last inset written is the outermost: here the heading runs across the whole panel and the rail stands under it,
beside the document. Each stands in what the ones outside it leave, and touches what it leaves; `spacing: 8` leaves a
gap, and `spacing: -8` lets the content reach eight points under it. `edge` is `.top`, `.bottom`, `.start` or `.end`, the
last two the content's own: right to left, the start is the right edge.

Where an inset stands follows from what it is written on. On a page's content it stands within the page's bars - under
the one at the top, over the keyboard at the foot. On a view inside a page it stands along that view's own edge.

Content stands clear of its insets until it says otherwise. A `ScrollView` or an `ItemsView` ignoring the edge an inset
stands along scrolls its rows under it, the first and the last stopping clear; a picture ignoring it lies under it.

How rows show as they pass under a bar or an inset is a word of the views around them, `.scrollEdge(_:at:)`:

```swift
@State private var path: [Int] = []
let messages = Text("Messages")

NavigationStack($path) {
    ScrollView { messages }
        .ignoresSafeArea(.all)
        .safeAreaInset(edge: .bottom) { Text("12 unread") }
} destination: { _ in Text("") }
.scrollEdge(.hard, at: .top)
```

`.automatic`, what it is unsaid, is the platform's own edge - a soft one, or the page's color and a line where its bars
stand beside a page; `.hard` cuts the rows off, a line along the edge; `.none` shows them as they are, but where the
platform's own bar keeps its shadow. The nearest view naming an edge says it, by the last word it was given: a word on a
stack is every page's, one on a page's content its own. A bar and an inset touching it stand on one ground, with one line at the inner edge. Nothing is
drawn while nothing passes under, so a header needs no background of its own. `.scrollEdge($edge)` takes the edge from a
state: the host shows each new one as it is written and builds nothing again, so a field in an inset keeps the keyboard.

## StateUI-authored layouts

Use `CarouselView` for a swipeable collection with one current card.
It uses [`Layout`](#custom-layout) to implement four arrangements,
so you can pick a shape without writing placement code. See the
[platform contract](../platform-contract.md) for support for `Layout`
and the frame reporting that `CarouselView` uses.

```swift
struct Album {
    let title: String
}

struct AlbumsPage: View {
    @State private var shown = 0
    @State private var opened = "Tap the card in front"

    let albums: [Album]

    var body: some View {
        Grid {
            CarouselView(albums, id: \.title) { album in
                Text(album.title)
            }
            .layout(.fan)
            .position($shown)
            .onItemActivated { title in opened = title }
            .gridRow(0)

            Text("\(opened) · card \(shown + 1) of \(albums.count)")
                .gridRow(1)
        }
        .rows(.fill, .automatic)
    }
}
```

Each item supplies one card. Pass `id:` when the item itself does not
provide a stable, unique ID. Pass a `CarouselLayout` to `.layout(_:)`.
Choose `.wheel` (the default), `.fan`, `.row`, or `.deck`. Changing the shape animates the
existing cards. In a deck, swiping the top card puts it under the next.

`.position($shown)` binds the index of the current card, counting from
zero. A swipe updates the index and writing it brings another card into
view. The run stops at the first and the last card; it does not wrap
around from one end to the other. `.onPositionChanged` reports a change of position.
`.onItemActivated` reports the identity of the card the user activates: a
tap on a phone, a click on a desktop - once for a quick run of clicks, a
double-click.
Cards follow reading order in right-to-left layouts.

Give the carousel a bounded height or a `.fill` row in a `Grid`.
`.itemSize(width:height:)` controls card size. Use `.emptyView` for an
empty collection, `.shade` and `.fade` for depth, and `.isSwipeEnabled`
to control swiping. `.release(_:)` sets how the carousel settles after a
gesture, as in a [custom layout](#drive-placement-with-state).
`.layoutBodies(.followsLayout(response: .milliseconds(300), damping: 0.8))`
lets cards follow their places on a spring. The carousel can move the cards
without rebuilding their views.

## Custom layout

Use `Layout` when your application needs its own rule for placing children.
For example, to wrap actions onto a second line, start with
[`HStack` and `.wraps(true)`](#stacks). To switch an entire form from
equal columns to full-width rows based on the widest field, use one
[`Layout` that measures its children](#a-layout-that-measures).

| Name | Role | When to use it |
| --- | --- | --- |
| `Layout` | A composed view that places the views you build for a collection. | Start here for a custom arrangement. |
| `Placement` | One child's rectangle, optionally with a transform, opacity, shade, or `zIndex`. | Return one for every item, in item order. |
| `LayoutContext` | The proposal and child views available during both measurement and placement. | Share one calculation between `.measure` and `placements:`. |
| `LayoutProposal` | The width and height offered to the layout. | Read `context.proposal` when deciding what fits. Either dimension can be `nil` during measurement. |
| `LayoutParameters` | Numeric axes that drive the arrangement. | Pass `parameters:` when state or a gesture moves the children. A `Double` provides one axis. |
| `LayoutElement` | A protocol for elements such as `Stack`, `Grid`, `ZStack`, `SplitView`, and `Layout`. | Constrain a [helper for several containers](extending.md#properties-a-style-wears-too) to `some LayoutElement`. |

Create a `Layout` directly in `body`; you do not conform a type to it. The
Swift view you create is a composed `View` that is also a `LayoutElement`:
it takes what every layout takes - `clipsContent`, `letsInputThrough`,
`ignoresSafeArea`, `onFocusWithinChanged` - and a style of its own, but no
padding: it stands its views from its own top left, so leave the room in
`placements:` instead. A helper constrained to `some LayoutElement` accepts
both a custom `Layout` and a `Grid`. The [element it builds](../controls/Layout.md)
lists what each platform does with these.

### Measure alternative controls

Use `Placement.measureOnly` for each child you still need to measure
but cannot show in the current room. Only the selected variant receives
input. Use the same rule for sizing and placement. If the width is
unspecified, measure the full variant first.

```swift
struct AdaptiveAction: View {
    @State private var count = 0

    private func choose(_ context: some LayoutContext<Int>) -> Int {
        let width = context.subviews[0].sizeThatFits().width
        return (context.proposal.width ?? width) >= width ? 0 : 1
    }

    var body: some View {
        Layout([0, 1]) { index in
            Button(index == 0 ? "Add another item" : "Add") { count += 1 }
        } placements: { context in
            let active = choose(context)
            return context.subviews.indices.map { $0 == active ? Placement(context.bounds) : .measureOnly }
        }
        .measure { context in context.subviews[choose(context)].sizeThatFits() }
    }
}
```

### Place the children

1. Give `Layout` the items in display order. Distinct, stable `Hashable`
   values can serve as their own IDs. Otherwise, pass `id:` with a stable
   key path such as `\.id`.
2. Build the view for one item in the first closure.
3. In `placements:`, use `context.bounds` to place every child relative to
   the layout's top left. The first `Placement` corresponds to the first
   item, independent of where it appears on screen.

This podium puts the winner in the center. The parent supplies the width
and the example sets a height, so the layout has all the space it needs
without a measurement closure.

```swift
import StateUI

struct Podium: View {
    var body: some View {
        Layout(["Gold", "Silver", "Bronze"]) { medal in
            Text(medal)
        } placements: { context in
            let width = context.bounds.width / 3
            let step = context.bounds.height / 3
            return [
                Placement(Rect(x: width, y: 0, width: width, height: step)),
                Placement(Rect(x: 0, y: step, width: width, height: step)),
                Placement(Rect(x: 2 * width, y: 2 * step, width: width, height: step))
            ]
        }
        .height(120)
    }
}
```

Without `.measure`, `Layout` uses the space its parent assigns. Give it
a bounded area, for example a `.fill` row in a `Grid`. If the parent
needs to know the layout's natural size, add `.measure`. If a gesture
should drive placement, add [parameters](#drive-placement-with-state).

### A layout that measures

Keep the form on one line while each field still gets the least width it
takes, then measure each field at the width it gets. A field's natural
width is its platform's own - on a phone two never fit side by side - so
the rule compares the least widths and their gap with the proposed width.
When they no longer fit, give each field the full width and place the
second below the first.

The parent can ask for a size before assigning a rectangle. Both
closures use the same `plan` function so that the requested height and
the final field positions follow the same rule.

```swift
import StateUI

struct Fields: View {
    @State private var name = "Ada"
    @State private var city = "London"

    /// The narrowest a field stands.
    static let leastWidth = 140.0

    var body: some View {
        Layout([0, 1]) { index in
            TextField(index == 0 ? $name : $city)
                .minimumWidth(Self.leastWidth)
        } placements: { context in
            Self.plan(context).placements
        }
        .measure { context in
            Self.plan(context).size
        }
    }

    @MainActor
    static func plan(_ context: some LayoutContext<Int>) -> (size: Size, placements: [Placement]) {
        let fields = context.subviews
        let gap = 12.0
        let rowWidth = 2 * leastWidth + gap
        let width = context.proposal.width ?? rowWidth
        let sideBySide = rowWidth <= width
        let fieldWidth = sideBySide ? (width - gap) / 2 : width

        var placements: [Placement] = []
        var x = 0.0
        var y = 0.0
        var height = 0.0
        for field in fields {
            let fieldHeight = field.sizeThatFits(width: fieldWidth).height
            let rect = Rect(x: x, y: y, width: fieldWidth, height: fieldHeight)
            placements.append(Placement(rect))
            height = max(height, y + fieldHeight)
            if sideBySide {
                x += fieldWidth + gap
            } else {
                y += fieldHeight + gap
            }
        }
        return (Size(width: width, height: height), placements)
    }
}
```

Try **Custom Layout → Adaptive fields** in the Gallery. Type in a field,
then narrow the available width. Both fields keep their identities as
they move, so the active field keeps its text and focus. The same parent
still owns both fields. You only need an [identity scope](#identity-across-layouts)
to move a view across parents or keep it alive while hidden.

### Read the available space

Both contexts conform to `LayoutContext<ID>` and expose `subviews` in
item order. Here `ID` is `Int` because the items are `[0, 1]`.

| Closure | Context | Input and result |
| --- | --- | --- |
| `.measure` | `LayoutMeasurementContext<ID>` | Read `proposal` and return the `Size` your layout needs. |
| `placements:` | `LayoutPlacementContext<ID>` | Read the assigned `bounds` and return `[Placement]`. Both dimensions of `proposal` now match those bounds. |

A missing dimension means the layout can choose its natural size along
that axis. A proposed width of zero is a known width. In the example,
`context.proposal.width ?? rowWidth` chooses the two-column width only
when no width was proposed. The final rectangle may differ from the
requested size, so compute the plan for each call.

| Dimension | When the measurement proposal includes it | When it can be `nil` |
| --- | --- | --- |
| `proposal.width` | The platform offers a width. On Web, the browser has laid out the view. | A row asks for the natural width. On Web, the first measurement precedes page layout. |
| `proposal.height` | The layout sets a height, or fills a `ZStack` of known height, less its own margin and capped by `maximumHeight`. | The height depends on a column's share, a row's line, a scrolling axis, the page, a `ZStack` area, or placement by another custom layout. |

Use `min(48, context.proposal.height ?? 48)` to request at most 48 points
when the parent may offer less. An explicit width or height on the layout
still constrains the result of `.measure`.

Each entry in `LayoutSubviews` is a `LayoutSubview`. Read a child by
position or by ID, for example `context.subviews[id: 1]`.
`sizeThatFits()` returns its natural size. `sizeThatFits(width: 200)` asks
how large it would be at that width, including any text wrapping.
`firstBaseline(width:height:)` gives its first baseline. Native child
measurement uses the offered width and ignores the offered height. The
child's final rectangle comes from its `Placement`.

Keep the calculation free of state writes. A previous frame can be stale.
The layout reuses a measurement for the same child and proposal during
one calculation and measures again when the available space or a child's
size changes. In a [test window](testing.md) without a native toolkit,
children measure as zero.

### Drive placement with state

Omit `parameters:` when the available space and children determine the
arrangement. Swift infers `NoLayoutParameters`, with no axis to animate
and no `\.parameters` to sample. You can still ask the layout to
recalculate when another state changes with `.following(_:)`.

For one moving axis, pass a binding to a `Double` with `parameters:`.
The placement closure receives the current value after the context. If
you supply `.measure`, it receives the parameter too. Writing the state
sets its destination. The host can recalculate placements on each frame
without rebuilding the views. Use [multiple axes](#move-several-axes)
when a gesture or the program must change several values independently.

Add `.interaction(_:)` to let a drag, wheel, or trackpad move the same
state. Choose the gesture and its units, then set any limits and resting
positions.

| Method | What it controls |
| --- | --- |
| `.range(_:)` | Limits on the value. The default is unbounded. |
| `.snaps(_:)` | Resting positions such as `.every(1)`, `[1, 2]`, or `.endpoints`. By default the value can rest anywhere. |
| `.periodic(_:)` | Whether the range repeats after each turn. |
| `.reversed(_:)` | Which direction increases the value. |
| `.release(_:)` | Behavior on release. Choose `.projected(_:)`, `.nearest(_:)`, or `.stay`. |
| `.programWrites(_:)` | How a program write affects a gesture in progress. The default is `.interrupt`. Use `.deferLatest` to wait for release. |

A value grows as the hand moves right or down. Here dragging left brings
the next card to the center, so the example uses `.reversed(true)`.

```swift
import StateUI

struct Carousel: View {
    @State private var turn = 0.0

    let names = ["Mural", "Nebula", "Ridge", "Bloom"]

    var body: some View {
        VStack {
            Layout(names, parameters: $turn) { name in
                Text(name)
            } placements: { context, turn in
                names.indices.map { index in
                    let step = Double(index) - turn

                    return Placement(
                        Rect(x: context.bounds.width / 2 - 60 + step * 140, y: 0, width: 120, height: context.bounds.height),
                        transform: .scale(1 - min(abs(step), 1) * 0.2),
                        zIndex: -Int(abs(step) * 10))
                }
            }
            .interaction(
                .value($turn, gesture: .translation(.horizontal, unit: .frontItem))
                    .reversed(true).range(0...Double(names.count - 1)).snaps(.every(1)))
            .height(200)

            Button("Next") { turn = min(turn + 1, Double(names.count - 1)) }
        }
        .motionLaw(.spring(response: .milliseconds(240)), for: $turn)
    }
}
```

The arithmetic is handed the parameters as they stand each frame, and each
placement lands as written: what moves smoothly are the parameters, so every view
keeps to the path the arithmetic draws - an arc, a fan opening - rather than
cutting across it. `turn` is the snap the run rests on: written by the
program, the run travels there under the law declared for it, `.motionLaw(_:for:)` -
with a hand or none - and `try await $turn.motionChannel?.move(to: 2).result()` waits until it has; under
the hand it is the snap the run passes and the one it comes to rest on, and
a hand taking the run on its way stops the movement. A tap activates the view
drawn on top, and `.onItemActivated` is handed its item's identity, as a
list's and a carousel's activation is - a click on a desktop opens it, once
for a quick run of clicks; `.shade(_:)` darkens a far view by
the `shade` its placement answers.

By default, `Layout` keeps the same coordinates in right-to-left languages.
a dial, a clock or a table of photos reads alike in every language. A layout
in reading order says `.mirrorsRightToLeft(true)`: each view's place turns
about the middle of the room, with its move along and its turn, and the hand
over it turns with it, so the arithmetic stays written left to right - the
carousel above, so marked, brings the next name in from the left in Arabic.

An axis's range is how far the hand moves it: past an end, less and less,
and let go there, it comes back onto the end. Its snaps are where it may rest
beside the range's ends, which it always may - its `AxisValues`: `[1, 2]` lists them,
`.every(1)` puts one every unit from the lower end, `.at(stops)` takes a list
worked out, and `.endpoints` leaves the ends alone - a drawer is open or closed,
nothing between. A value given no range has no end: `.every(1)` is then every
whole number, and a list stands as written. Given no snaps, the axis rests
wherever the hand leaves it or its throw ends, inside the range, and is going
where the hand holds it meanwhile, as a slider's value follows its thumb:

```swift
struct Drawer: View {
    @State private var open = 0.0

    var body: some View {
        Layout(["Notes"], parameters: $open) { name in
            Text(name)
        } placements: { context, open in
            [Placement(Rect(x: 0, y: context.bounds.height - 60 - open * 200, width: context.bounds.width, height: 260))]
        }
        // Pulled up, it opens; let go, it is open or closed.
        .interaction(
            .value($open, gesture: .translation(.vertical, unit: .points(200)))
                .reversed(true).range(0...1).snaps(.endpoints))
        .height(300)
    }
}
```

An `InteractionGesture` says what of the hand moves the value -
`.translation(_:unit:)`, `.swipe(_:unit:)`, `.magnification`,
`.rotation(degreesPerUnit:)` - the way a hand moves it an `Orientation`,
`.horizontal` or `.vertical`, and its `unit:` how far the hand travels for
one unit of the value, an `InteractionUnit`. `.frontItem` carries the view in front: the hand
travels as far as the front view of those the parameters move goes for one
unit, so a carousel that grows with its window turns as far under the finger
as on a phone. `.points(_:)` gives the distance instead - a point unless
said - for a run whose front view hardly moves, a pile of cards fanned out by
another axis; `.containerLength` is the room's length, a page.

A hand let go with speed throws the run: it goes on to the snap nearest
where the throw would end, and `turn` names that snap at once. How it goes
on is the interaction's `.release(_:)`, an `InteractionRelease` - said of
several values at once, they go on by one law. `.projected(_:)` throws it
on: eased, its length says how far it
carries, a shorter length stopping it sooner, and it slows onto the snap from
the hand's speed; a spring carries it as far as its response and settles as
springs do. A throw sets out at the hand's speed, and goes on as the parameters'
channel does: `.engine(sampling: $turn)` is handed where the run is and how
fast it goes while it does, as for any channel. The landing on the next snap is never slower
than the parameters' motion moves a unit: a hand let go still, thrown back, or too slow
to get there sooner, brings the run onto it under that motion over as much of
its length as the way left is of a unit - the last tenth of a card takes a
tenth of the motion. A mouse's wheel turned notch by notch steps
the run a snap a notch, under the parameters' motion, however far apart the snaps
stand - an axis with none, a hundred points' worth of the hand.

While the hand holds a value, the value stands under the hand: the state
itself is the snap it is bound for, and an engine sampling it is handed where
the hand has it. A write of the program meets the hand as the interaction's
`.programWrites(_:)` says, an `InteractionProgramWrites`. `.interrupt`, unless
said, takes the value from the hand: it travels where the program sent it
from under the hand, the gesture moves it no more until it ends, and every
other value of that gesture stays under the hand. `.deferLatest` lets the
hand keep it - a carousel turning by itself does not pull a card from under a
finger: the state is going where the program sent it at once, and the value
travels there once the hand lets go. Either way a write of another number of
the same parameters leaves the hand its own:

```swift
struct TurningCards: View {
    @State private var turn = 0.0
    @State private var turning = Ticker(every: .seconds(3))

    let names = ["Mural", "Nebula", "Ridge", "Bloom"]

    var body: some View {
        Layout(names, parameters: $turn) { name in
            Text(name)
        } placements: { context, turn in
            names.indices.map { index in
                Placement(Rect(x: context.bounds.width / 2 - 60 + (Double(index) - turn) * 140, y: 0, width: 120, height: 160))
            }
        }
        .interaction(
            .value($turn, gesture: .translation(.horizontal, unit: .frontItem))
                .reversed(true).range(0...Double(names.count - 1)).snaps(.every(1))
                // The next card comes by itself, and waits for a hand that holds the cards.
                .programWrites(.deferLatest))
        .height(160)
        .onCreated {
            turning.onTick = { turn = turn < Double(names.count - 1) ? turn + 1 : 0 }
            turning.start()
        }
        .onDestroying { turning.stop() }
        .motionLaw(.spring(response: .milliseconds(360)), for: $turn)
    }
}
```

### Animate changes to the children

A change of the layout where its parameters stand travels too. A view
joining fades in where the arithmetic puts it; one leaving goes at once and
the others close up; a new order slides; and a value read in the body - a
switch between a fan and a pile - takes every view from where it was to its
new place as a body, while the parameters go on as they
go. `.layoutBodies(_:)` says how, a `LayoutBody` for every view:
`.onChange(response:damping:)` brings each view onto its place on a spring - 300
milliseconds and never past the place, unless said - and `.none` stands the
views at their places at once - the parameters still travel; their state's
motion is the parameters' law alone, moving between the views' rests, and `.layoutBodies`
the views reaching their new places:

```swift
struct Hand: View {
    @State private var names = ["Mural", "Nebula", "Ridge"]
    @State private var added = 0
    @State private var fanned = true
    @State private var turn = 0.0

    var body: some View {
        let gap = fanned ? 140.0 : 12.0

        VStack {
            Layout(names, parameters: $turn) { name in
                Text(name)
            } placements: { context, _ in
                names.indices.map { index in
                    Placement(Rect(x: context.bounds.width / 2 - 60 + Double(index) * gap, y: 0, width: 120, height: context.bounds.height))
                }
            }
            .layoutBodies(.onChange(response: .milliseconds(300), damping: 0.8))
            .height(160)

            Button("Add") {
                added += 1
                names.append("Bloom \(added)")
            }
            Button("Fan") { fanned.toggle() }
        }
    }
}
```

Removing the card at the front brings the one behind it there, as the
others close up. Where the front card was the last, the parameters themselves have to
go: `try $turn.motionChannel?.move(to:)` in the same handler sends the run to
the card before it, under the law declared for it.

A view can say its own body, which wins over its layout's: `.layoutBody(.none)`
stands it at its place at once, `.layoutBody(.onChange(response:damping:))` gives
it a spring of its own, and `.layoutBody(.followsLayout(response:damping:))` makes
it follow its place too -
carried by the run, it lags behind its place while the run turns, swings past
where a throw stops and settles back onto it. Bodies are worked out at a fixed
step, so every host and frame rate shows the same motion; under less motion
every view stands at its place. `.onSettled { parameters in … }` is told once the run comes to
rest - no hand holding it, the parameters at its destination and every view at its
place - with the parameters it rests at, whatever moved it: the one place to save
where the user left a run:

```swift
struct Swaying: View {
    @State private var turn = 0.0

    var body: some View {
        Layout(["Mural", "Nebula", "Ridge", "Bloom"], parameters: $turn) { name in
            Text(name)
                .layoutBody(.followsLayout(response: .milliseconds(420), damping: 0.55))
        } placements: { context, turn in
            (0..<4).map { index in
                Placement(Rect(x: context.bounds.width / 2 - 60 + (Double(index) - turn) * 140, y: 0, width: 120, height: context.bounds.height))
            }
        }
        .interaction(
            .value($turn, gesture: .translation(.horizontal, unit: .frontItem))
                .reversed(true).range(0...3).snaps(.every(1)))
        .onSettled { turn in print("at rest on \(turn)") }
        .height(160)
    }
}
```

The arithmetic can also be handed where the run's motion set out: the parameters
it stood at when the hand, a throw or a movement took it away, then each
snap the run passes. The parameters' side of it is the way the run goes, so a pile can
send the card that stood in front out that way - left as the hand moves the
run on, right as it takes it back - and under the others, while the next
comes up from beneath:

```swift
import StateUIFoundation
import StateUI

struct Pile: View {
    @State private var turn = 0.0

    let names = ["Mural", "Nebula", "Ridge", "Bloom"]

    var body: some View {
        Layout(names, parameters: $turn) { name in
            Text(name)
        } placements: { context, turn, segmentStart in
            names.indices.map { index in
                let step = Double(index) - turn
                let leaving = Double(index) == segmentStart && abs(step) < 1
                // Out the way the run goes and back, under the others past halfway.
                let out = leaving ? sin(abs(step) * .pi) * (step < 0 ? -1 : 1) : 0
                let behind = leaving ? 0 : abs(step)

                return Placement(
                    Rect(x: context.bounds.width / 2 - 70 + out * 160, y: 10 + behind * 6, width: 140, height: 180),
                    transform: .rotate(out * 12).scale(1 - min(behind, 3) * 0.04),
                    zIndex: leaving && abs(step) > 0.5 ? -100 : -Int(behind * 10))
            }
        }
        .axis(range: 0...Double(names.count - 1), segments: .every(1))
        .interaction(
            .value($turn, gesture: .swipe(.horizontal, unit: .frontItem))
                .reversed(true).range(0...Double(names.count - 1)).snaps(.every(1)))
        .height(220)
    }
}
```

`.swipe(_:unit:)` moves the run one card a hand, however far the hand goes - a
trackpad's flick speeds up to well past a card - and a throw goes on to the
next card that way, no farther - so its value needs snaps; its unit is
measured as the hand takes the run, so the card in front moves under it.
The arithmetic taking a third argument is handed where the motion set out
from - the start of the segment the value last passed, which the axis's
`segments:` say: here a segment a card. At the parameters it set out from,
every view stands where it stood, so a hand taking the run back past it
changes nothing drawn - the same card goes out
the other way. A hand catching the card on its way goes on with it; a long
hand or a throw across several cards sends each out in turn.

A swipe whose unit is `.containerLength` goes a room's length a unit: boards side by side a room
apart are turned a board a hand, and a wider window or a turned phone keeps a
board a screen. A row of dots can wear the same `$board` under them - one
state, so they go with the hand and with every throw:

```swift
struct Boards: View {
    @State private var board = 0.0

    let names = ["Mail", "Clock", "Notes", "Music", "Maps", "Books"]

    var body: some View {
        VStack {
            Layout(names, parameters: $board) { name in
                Text(name)
            } placements: { context, board in
                names.indices.map { index in
                    // Three a board, the boards a room's width apart.
                    let (page, slot) = index.quotientAndRemainder(dividingBy: 3)
                    let width = context.bounds.width / 3

                    return Placement(
                        Rect(x: (Double(page) - board) * context.bounds.width + Double(slot) * width, y: 0, width: width, height: context.bounds.height))
                }
            }
            .interaction(
                .value($board, gesture: .swipe(.horizontal, unit: .containerLength))
                    .reversed(true).range(0...1).snaps(.every(1)))
            .height(80)

            Layout([0, 1], parameters: $board) { _ in
                Rectangle()
                    .fill(.gray)
                    .cornerRadius(4)
            } placements: { context, board in
                [0, 1].map { page in
                    Placement(
                        Rect(x: context.bounds.width / 2 - 12 + Double(page) * 16, y: 4, width: 8, height: 8),
                        opacity: 0.3 + 0.7 * max(1 - abs(board - Double(page)), 0))
                }
            }
            .height(16)
        }
    }
}
```

### Drag one child

The hand can also take one view by itself, where the view says so:
`.interaction(.drag(.all, begins: .longPress))` on a view gives it to a
press that stands still on it a long press's time - an icon lifted off a
board - and `.interaction(.drag(.vertical, begins: .directional))` to a
press whose first move goes up or down - a card pulled up out of a deck
that scrolls sideways; a hand that begins any other way moves the run as
before ([The hand taking a view](interaction-and-actions.md#the-hand-on-a-view-itself)).
The held view follows the hand over the others, and
`.onItemDragUpdated` is told, as an `ItemDragUpdate`, whether the hand takes it, moves it or lets it go,
the identity of its item (`drag.id`), where the hand is in the layout's bounds
(`drag.at`, `drag.bounds`), how long
it has stood still, how fast the hand goes (`drag.velocity`), and the
identity of the item whose view it is over (`drag.over`) - each
time the hand moves it, and again each long press it stands. Lift the
view as the hand takes it - `.scale(lifted == item ? 1.18 : 1)` with a
`.motionLaw(_:_:)` of its own on `.transform` - so the hand knows it has it. Changing the order there makes room: the others travel to
their new places while the held view stays under the hand. Let go, it
settles into its place as a body of the layout's world:

```swift
struct Board: View {
    @State private var names = ["Mail", "Clock", "Notes", "Music"]
    @State private var turn = 0.0

    var body: some View {
        Layout(names, parameters: $turn) { name in
            Text(name).interaction(.drag(.all, begins: .longPress))
        } placements: { context, _ in
            names.indices.map { index in
                Placement(Rect(x: Double(index) * context.bounds.width / 4, y: 0, width: context.bounds.width / 4, height: context.bounds.height))
            }
        }
        .onItemDragUpdated { drag in
            // Over another name, the held one takes its place, the others make room.
            guard let over = drag.over, let from = names.firstIndex(of: drag.id),
                  let to = names.firstIndex(of: over) else { return }
            names.remove(at: from)
            names.insert(drag.id, at: to)
        }
        .height(80)
    }
}
```

A view thrown away says so itself too - its drag's
`.dismissal(directions: .up, threshold: 120)`
([the hand on a view itself](interaction-and-actions.md#the-hand-on-a-view-itself)) -
and `.onItemDismissed { id in … }` hears it for the layout: once the view
has left the room the handler runs with its item's identity, where the
application removes the item, and the others close the gap. A view whose
item no handler removed comes back to its place. A handler that awaits takes
a policy, as an event's does -
`.onItemDismissed(policy: .ignoreWhileRunning) { id in try await archive(id) }` -
the view staying out of sight until it has ended; what it runs ends with
the layout. Written more than once, each runs, in the order written.

### Repeat a range

A run with no ends comes round: `periodic: true` makes one turn of the range
bring the layout back where it was - its upper end is its lower one a turn
on, its snaps repeated each turn - so the hand and the program both move it
on forever. The arithmetic folds the parameters themselves:

```swift
struct Ring: View {
    @State private var turn = 0.0

    let names = ["Mural", "Nebula", "Ridge", "Bloom", "Dune"]

    var body: some View {
        Layout(names, parameters: $turn) { name in
            Text(name)
        } placements: { context, turn in
            names.indices.map { index in
                let step = (Double(index) - turn).remainder(dividingBy: Double(names.count))

                return Placement(
                    Rect(x: context.bounds.width / 2 - 60 + step * 140, y: 0, width: 120, height: context.bounds.height),
                    opacity: 1 - min(abs(step) / 3, 1))
            }
        }
        .interaction(
            .value($turn, gesture: .translation(.horizontal, unit: .frontItem))
                .reversed(true).range(0...Double(names.count)).periodic(true).snaps(.every(1))
                .release(.projected(.spring(response: .milliseconds(400), damping: 0.8))))
        .height(200)
    }
}
```

### Move several axes

For multiple axes, define a `LayoutParameters` value and list all its stored
`Double` properties in `axes`. Use computed properties for derived values.
Each axis can move independently under the motion law for the state.
For example, a gesture can turn the planets while the program changes
their zoom. The underlying `LayoutAxes` protocol also covers the case of
zero axes, `NoLayoutParameters`.

```swift
import StateUI

struct Orbit: LayoutParameters {
    var turn = 0.0
    var zoom = 1.0

    static var axes: [WritableKeyPath<Orbit, Double>] { [\.turn, \.zoom] }
}

struct Planets: View {
    @State private var orbit = Orbit()

    let names = ["Mercury", "Venus", "Earth", "Mars"]

    var body: some View {
        VStack {
            Layout(names, parameters: $orbit) { name in
                Text(name)
            } placements: { context, orbit in
                names.indices.map { index in
                    let size = 60 * orbit.zoom
                    let step = Double(index) - orbit.turn

                    return Placement(Rect(x: context.bounds.width / 2 - size / 2 + step * size * 1.5, y: 0, width: size, height: size))
                }
            }
            .interaction(
                .value($orbit.turn, gesture: .translation(.horizontal, unit: .frontItem))
                    .reversed(true).range(0...Double(names.count - 1)).snaps(.every(1)))
            .height(160)

            Button("Nearer") { orbit.zoom = orbit.zoom == 1 ? 2 : 1 }
        }
        .motionLaw(.spring(response: .milliseconds(240)), for: $orbit)
    }
}
```

`Interaction.value(_:gesture:)` takes one axis of the parameters as its
field, `$orbit.turn`, and the hand moves that one alone, resting it on its
own snaps whatever the others do. Several moved at once are `Interaction.simultaneous(_:)`: one gesture may
move several axes, each by its own unit and range, resting its own way - a
hand that turns the cards and, slower, the sky behind them - but no two move
the same axis. One `.interaction(_:)` says the whole of it: said again, it
takes the other's place, and an axis it names none goes on as the program
sends it. `Double` parameters are one axis, which `.axis(range:)` and
`.value(_:gesture:)` name by themselves.

A control on a field is that axis too. `Slider($orbit.zoom)` beside the
layout shows the zoom on every frame of its way - under *Nearer*, under a
hand on it - and a drag of the thumb moves the zoom alone, the turn going on
as it was. A movement sent through the field's channel,
`try $orbit.zoom.motionChannel?.move(to: 2)`, is the zoom's, under the law
declared with `.motionLaw(_:for: $orbit.zoom)`, and
`try $orbit.zoom.motionChannel?.stop()` stops the zoom and nothing else.

Two fingers are gestures of their own: `.magnification` multiplies an axis
by how far they spread - on a touch screen, or a trackpad's pinch - and
`.rotation(degreesPerUnit:)` moves one a unit every so many degrees they
turn, clockwise on. Both move their axes at once; let go with speed, each
goes on to where it would end - onto the snap nearest it, where it has
snaps. A hand along the layout may move a third axis - and it goes on with
the fingers' middle while they spread and turn:

```swift
import StateUIFoundation
import StateUI

struct Dial: LayoutParameters {
    var turn = 0.0
    var size = 1.0

    static var axes: [WritableKeyPath<Dial, Double>] { [\.turn, \.size] }
}

struct Compass: View {
    @State private var dial = Dial()

    let names = ["North", "East", "South", "West"]

    var body: some View {
        Layout(names, parameters: $dial) { name in
            Text(name)
        } placements: { context, dial in
            names.indices.map { index in
                let angle = (Double(index) + dial.turn) / 4 * 2 * .pi - .pi / 2
                let radius = 80 * dial.size

                return Placement(Rect(
                    x: context.bounds.width / 2 + cos(angle) * radius - 30,
                    y: context.bounds.height / 2 + sin(angle) * radius - 12,
                    width: 60,
                    height: 24))
            }
        }
        .interaction(.simultaneous([
            .value($dial.turn, gesture: .rotation(degreesPerUnit: 90))
                .range(0...4).periodic(true).snaps(.every(1)),
            .value($dial.size, gesture: .magnification)
                .range(0.5...2).snaps([1]),
        ]))
        .height(240)
    }
}
```

A magnification's range stands above nought, and its axis is nearest a
snap by the logarithm - 1.5 is nearer 2 than 1 - so pinching in acts as
spreading does. With a mouse, a press dragged with ⌥/Alt is two fingers -
the press and its mirror about the layout's middle - which turn round the
middle and spread toward and away from it; Control and the wheel spread too.
Chrome and Firefox tell no trackpad's rotation; there ⌥/Alt and a drag turn
a layout, as fingers do on a touch screen.

Two axes scrolled, one across and one down, are a pan: the hand moves both
whichever way it goes, the across axis with the hand across and the down
axis with it down, and let go, they rest together. One finger or two carry
it; two fingers carry it by their middle while they spread and turn, so a
pan, a magnification and a rotation move at once - here the zoom resting
anywhere between half and whole:

```swift
struct Sheet: LayoutParameters {
    var x = 0.0
    var y = 0.0
    var zoom = 1.0

    static var axes: [WritableKeyPath<Sheet, Double>] { [\.x, \.y, \.zoom] }
}

struct Contacts: View {
    @State private var sheet = Sheet()

    let names = ["Ada", "Ben", "Cy", "Di"]

    var body: some View {
        Layout(names, parameters: $sheet) { name in
            Text(name)
        } placements: { context, sheet in
            names.indices.map { index in
                let (row, column) = index.quotientAndRemainder(dividingBy: 2)
                let size = 120 * sheet.zoom

                return Placement(Rect(
                    x: context.bounds.width / 2 + (Double(column) - sheet.x) * size - size / 2,
                    y: context.bounds.height / 2 + (Double(row) - sheet.y) * size - size / 2,
                    width: size,
                    height: size))
            }
        }
        .interaction(.simultaneous([
            .value($sheet.x, gesture: .translation(.horizontal, unit: .frontItem))
                .reversed(true).range(0...1).snaps(.every(1)),
            .value($sheet.y, gesture: .translation(.vertical, unit: .frontItem))
                .reversed(true).range(0...1).snaps(.every(1)),
            .value($sheet.zoom, gesture: .magnification)
                .range(0.5...1),
        ]))
        .height(300)
    }
}
```

### Interpolate between keyframes

Given keyframes, an axis has its arithmetic asked only there - at them and at
its range's ends - and every view goes from its pose at one
keyframe to its pose at the next along `.interpolation(_:)`, a
`LayoutInterpolation` - the library's are each a `LayoutCurve`: straight
unless said, `.catmullRom` a smooth curve through them, `.monotone` one that
never swings past them. So quite different layouts, one at each keyframe, are one
the hand moves through - here a row, a column and a pile:

```swift
struct Arrangements: View {
    @State private var arrangement = 0.0

    let names = ["Ada", "Ben", "Cy", "Di", "Eve"]

    var body: some View {
        Layout(names, parameters: $arrangement) { name in
            Text(name)
        } placements: { context, arrangement in
            // Asked at 0, 1 and 2 alone: a row, a column, a pile.
            [row(in: context.bounds), column(in: context.bounds), pile(in: context.bounds)][Int(arrangement)]
        }
        .axis(range: 0...2, keyframes: .every(1))
        .interaction(
            .value($arrangement, gesture: .translation(.horizontal, unit: .frontItem))
                .reversed(true).range(0...2).snaps(.every(1)))
        .interpolation(.catmullRom)
        .height(300)
    }

    private func row(in room: Rect) -> [Placement] {
        names.indices.map { Placement(Rect(x: Double($0) * 64, y: room.height / 2 - 20, width: 60, height: 40)) }
    }

    private func column(in room: Rect) -> [Placement] {
        names.indices.map { Placement(Rect(x: room.width / 2 - 30, y: Double($0) * 48, width: 60, height: 40)) }
    }

    private func pile(in room: Rect) -> [Placement] {
        names.indices.map { index in
            Placement(
                Rect(x: room.width / 2 - 30 + Double(index) * 4, y: room.height / 2 - 20 - Double(index) * 4, width: 60, height: 40),
                transform: .rotate(Double(index) * 6 - 12),
                zIndex: index)
        }
    }
}
```

`.axis(_:range:keyframes:segments:periodic:)` says how the layout maps an
axis and nothing of the hand: with no interaction the hand passes it by and
the program moves it - the arithmetic is still asked at the keyframes alone
and the poses between them blended. An interaction of the same axis is all it
takes for the hand to move it too, and its range is the hand's own:

```swift
struct Rearranged: View {
    @State private var arrangement = 0.0

    let names = ["Ada", "Ben", "Cy", "Di", "Eve"]

    var body: some View {
        VStack {
            Layout(names, parameters: $arrangement) { name in
                Text(name)
            } placements: { context, arrangement in
                names.indices.map { index in
                    Int(arrangement) == 0
                        ? Placement(Rect(x: Double(index) * 64, y: context.bounds.height / 2 - 20, width: 60, height: 40))
                        : Placement(Rect(x: context.bounds.width / 2 - 30, y: Double(index) * 48, width: 60, height: 40))
                }
            }
            .axis(range: 0...1, keyframes: .every(1))
            .height(300)

            HStack {
                Button("Row") { arrangement = 0 }
                Button("Column") { arrangement = 1 }
            }
        }
        .motionLaw(.eased(.milliseconds(700), curve: .cubicInOut), for: $arrangement)
    }
}
```

Every view keeps its identity from layout to layout, and at an end of the
range or a keyframe it shows the arithmetic's own answer, never a blend. A snap
is the interaction's, declared apart: a layout that should rest on the
arithmetic's own answer names its snaps among its keyframes too. Each keyframe's answer is asked once and kept
until the room, the description or a state named in `.following(_:)`
changes, so a layout costly to work out is worked out a few times rather
than every frame. Several axes with keyframes blend together, each between
its own. Between two keyframes a view goes the curve's way rather than the
arithmetic's: an arc becomes a chord unless keyframes stand close, and
arithmetic that jumps between two keyframes - a card coming round from the
far end - is drawn sweeping across; blend a scale rather than a size, which
lays the view's content out every frame. On one axis the layouts are a
sequence: from the row to the pile, the run passes the column.

A value read in the body is a change of the description: the layout is built
again and its arithmetic with it. A state the arithmetic reads that moves on
the host's frames - a drag of your own - is named in `.following(_:)` instead:
`.following($drag)` runs the arithmetic at a write of where the state is
going. What the arithmetic needs of a state on its way - where it stands, how
fast it goes - an engine works out first: `.engine(sampling: $tilt)` is
handed the frame's sample and writes a state of its own, which the layout
follows, and the arithmetic runs with it on that same frame
([an engine that samples](../concepts/motion-and-channels.md#an-engine-that-samples)).
On an axis nothing bounds - inside a scroller - keep the answer bounded:
placements that grow with the room grow the room, and the layout never
settles.

## Review desk

Save copies the draft into the preview. Lock makes the editor read-only. Drag
the divider to resize the panels, then choose Reset sizes on the page toolbar
to restore the editor’s two shares and the preview’s one.

```swift
import StateUI

struct ReviewDesk: View {
    @State private var sizes = SplitViewLayout()
    @State private var draft = "First draft"
    @State private var saved = ""
    @State private var locked = false

    var body: some View {
        SplitView(.horizontal, layout: $sizes) {
            VStack {
                Toolbar {
                    Button("Save") { saved = draft }
                    Toggle("Lock", isOn: $locked)
                }
                TextEditor($draft).isReadOnly(locked)
            }
            .id("editor")
            .splitLength(.proportional(2))

            ScrollView { Text(saved) }.id("preview")
        }
        .toolbar {
            Button("Reset sizes") { sizes = SplitViewLayout() }
        }
    }
}
```
