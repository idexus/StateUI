# Layout

StateUI describes layout intent and keeps the resulting tree identities. A
native host measures and arranges native controls. Swift owns the semantic
rules that must stay identical across hosts; the host owns integration with its
toolkit's measurement and display cycle.

The declared primitive vocabulary is deliberately small: vertical and
horizontal stacks, `Grid`, `ZStack`, `ScrollView`, and ordinary view
sizing and alignment. More specialized arrangements are composed
from these or implemented once as StateUI-authored layout. A primitive is
usable on a platform only when its row and required members are checked in the
platform matrix.

## Size, margin, padding, and alignment

Every eligible view can state requested, minimum, and maximum dimensions:

```swift
Text("Summary")
    .width(240)
    .minimumHeight(44)
    .horizontalAlignment(.center)
    .verticalAlignment(.start)
    .margin(horizontal: 16, vertical: 8)
```

A request is input to measurement, not a promise that the platform has that
much room. Minimum and maximum values bound the request. The enclosing layout
still decides the final rectangle.

`margin` is outside a view. `padding` is inside controls and containers that
own content padding. `Insets` can be supplied as one value, horizontal and
vertical values, or four edges. `horizontalAlignment` and `verticalAlignment`
express start, center, end, or fill behavior in the slot assigned by the
parent.

An explicit size wins over `.fill`: a view with a `width` keeps that width,
held within its own minimum and maximum and the room its slot has, even in a
slot that would stretch it. A filling view that stops short of its slot,
because of an explicit size or a maximum, stands in the middle of the slot.
Without either, `.fill` takes the whole slot.

Down a row, `.firstBaseline` rests a view's first line of words on one line
with the row's other views aligned so - a label and a value of other sizes
read as one line; a view with no words rests its foot there, and a stack its
first child's line. Anywhere else - across a column, and as a
`horizontalAlignment` - it is the near edge, as `.start`:

```swift
HStack {
    Text("Total")
        .font(.size(13))
        .verticalAlignment(.firstBaseline)
    Text("€120")
        .font(.size(34))
        .verticalAlignment(.firstBaseline)
}
.spacing(8)
```

`layoutDirection` lays a view and everything under it out right to left or
left to right: a row fills from the right, a view aligned to `.start` stands
at the right, a grid's first column is the rightmost, a `GalleryView`'s cards
stand in the mirror, and padding and margins swap sides. A view left at
`.inherited`, the default, takes its parent's direction, and the top of the
tree the direction the user's language is written in. A transform, a drawing
and a `PlacementLayout` keep the shape they are written in, unless the layout
says `.mirrorsRightToLeft(true)` ([a placement layout](#a-placement-layout)). `zIndex` orders the overlapping children of a `Grid` or a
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
.horizontalAlignment(.start)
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
place. A [placement layout](#a-placement-layout)'s views are bodies by the same
two modifiers.

## Split views

[Review desk](#review-desk) shows an editor with its own tools beside a preview.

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

### Moving an editor between panels

Give the editor an ID and reserve that ID on the layout that contains both
panels. When `show` changes, the same editor appears in the other panel. Its
local state and its lifetime follow the ID across the two branches.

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

A key can appear in one branch at a time. In a tabbed editor, pass the IDs
of **all open tabs** to `keeping:`. A visited tab that has no visible branch
keeps its editor until it is shown again. Closing a tab removes its ID and
its view. Each window can give its own editor the same ID in its own scope.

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
        .horizontalAlignment(.end)
        .verticalAlignment(.end)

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
.verticalScrollIndicator(.automatic)
```

The `Point` binding is two-way. A program write moves the viewport; native
scrolling reports the standing offset into the same state. `offset` is where
the viewport is going, and `.samples(\.scrollOffset) { … }` reads where it
stands as each frame is shown.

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

A layout whose views the hand moves without moving its content - a run of
cards turned by a finger, a wheel or a trackpad, endless if need be - is a
[placement layout](#a-placement-layout) whose parameters the hand moves:
`.interaction(_:)` with `.translation(_:unit:)`.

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

`GeometryReader` owns the measured rectangle as its own state and rebuilds only
its content from that value. A `CoordinateSpace` says what the rectangle is
measured against - `.parent`, `.safeArea` or `.global` - as `.onFrameChanged(in:)`
takes it too. Its closure runs once the first native frame report
supplies the measured rectangle; until then the reader holds nothing:

```swift
GeometryReader { frame in
    Text("\(Int(frame.width)) x \(Int(frame.height))")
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
its bottom view.
A page's own layout stands clear of all of it by default; `ignoresSafeArea`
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
content has its whole room safe. A local header can reserve space with `.safeAreaInset(.top) { header }`.
When a layout ignores the top safe area, its rows can scroll under the header
and its first row stays clear at rest. `clipsContent` controls whether descendants may draw
outside the assigned rectangle, cut to the layout's shape where it names one.
The [platform contract](../platform-contract.md) says where each is realized.

## StateUI-authored layouts

`PlacementLayout` and `GalleryView` are StateUI's own layouts: the core
implements them once - a `GalleryView` is a `PlacementLayout` with the
arithmetic of four shapes written - and the Gallery exercises both on every
host.

`GalleryView` shows one card at a time, swiped through, in a shape one word
chooses:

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
            GalleryView(albums, id: \.title) { album in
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

The initializer builds a card's face, one card per item, identified by `id:`
or by the item itself where it is `Hashable`. Where a card stands and which
way it faces is its `GalleryLayout`, set by `.layout(_:)` - `.wheel`, the
one it stands in unless said otherwise, `.fan`, `.row` or
`.deck`, a pile swiped a card at a time, the card in front going out the way
the hand goes and under the next - and changing it animates every card to the
new shape. `.position($shown)` is
the card in the middle, counted from 0 and two-way: a swipe writes the card it
settled on, and a write moves the run. `.onItemActivated` hears the card in
front opened - a tap on it - with its identity, as a list's item is, and
`.onPositionChanged` another card coming to
the middle; a swipe carries the card in front with it, however big the room
draws the cards, and `.release(_:)` says how one let go goes on, as a
[placement layout's](#a-placement-layout) interaction does. `.layoutBodies(_:)` makes every card a
body of the gallery's world, as `.layoutBody(_:)` makes one view of a placement
layout - `.layoutBodies(.followsLayout(response: .milliseconds(300),
damping: 0.8))` and each card lags a breath behind the turn and settles back
onto its place - and `.itemSize(width:height:)`, `.isSwipeEnabled`,
`.emptyView`, `.shade` and `.fade` say the rest. Give it a
bounded size - a `.height`, or a `.fill` row of a `Grid`.
No view is built again while the run moves. Laid out right to left, the cards
stand in reading order, as a row's views do: the next one on the left, a
swipe to the right moving the run on.

### A placement layout

`PlacementLayout` places its views by arithmetic of the application's own. One
type serves every layout an application writes itself: one that stands still,
one that measures its views and adapts their places to the room it is given,
and one worked out from parameters the program and the user's hand move. The
arithmetic is handed a `LayoutPlacementContext` - the room as
`context.bounds`, from the layout's own top left, and the views as
`context.subviews`, each of which says how large it is - and answers one
`Placement` per view, in the items' order: its bounds from the layout's top
left, and a transform, an opacity, a shade and a `zIndex`. `.measure` says
the layout's own size. Both are handed a `LayoutContext` - the room offered
as `context.proposal`, and the views - so one plan of the application's
answers both. Here a bar stands its buttons in a row while the room holds
them and takes the next row where it does not:

```swift
struct ToolBar: View {
    let tools = ["Cut", "Copy", "Paste", "Find", "Replace"]

    var body: some View {
        PlacementLayout(tools) { tool in
            Button(tool) { use(tool) }
        } placements: { context in
            plan(context).placements
        }
        .measure { context in
            plan(context).size
        }
    }

    func use(_ tool: String) {}

    /// The buttons at their own sizes, a row at a time.
    func plan(_ context: some LayoutContext<String>) -> (size: Size, placements: [Placement]) {
        let gap = 8.0
        let width = context.proposal.width
        var placements: [Placement] = []
        var (x, y, line, widest) = (0.0, 0.0, 0.0, 0.0)
        for button in context.subviews {
            let size = button.sizeThatFits()
            if let width, x > 0, x + size.width > width {
                (x, y, line) = (0, y + line + gap, 0)
            }
            placements.append(Placement(Rect(x: x, y: y, width: size.width, height: size.height)))
            widest = max(widest, x + size.width)
            x += size.width + gap
            line = max(line, size.height)
        }
        return (Size(width: width ?? widest, height: y + line), placements)
    }
}
```

Lent no parameters, as here, the layout is worked out again when its room
changes or a view measures otherwise, and nothing else moves it
([a layout that measures](#a-layout-that-measures)). Lent parameters - a state
of the application's, with `parameters:` - the arithmetic is worked out from
them too, and runs on the host's frames whenever the room or the parameters
move, with no view built again. A layout with no `.measure` takes the room its
own layout gives it, whatever its views need, so give it one - a `.height`, or
a `.fill` row of a `Grid`:

```swift
struct Shelf: View {
    @State private var turn = 0.0

    let names = ["Mural", "Nebula", "Ridge"]

    var body: some View {
        PlacementLayout(names, parameters: $turn) { name in
            Text(name)
        } placements: { context, _ in
            names.indices.map { index in
                let width = context.bounds.width / Double(names.count)

                return Placement(Rect(x: Double(index) * width, y: 0, width: width, height: context.bounds.height))
            }
        }
        .height(60)
    }
}
```

The parameters are where the run rests or is going: the program moves the run by
writing it; say an `.interaction(_:)` of it and the hand moves it too - a
finger or a pointer dragged, a trackpad's two fingers, a wheel - on its own,
with no scroller under it, carrying the view in front with it across its
range and coming to rest on the nearest of its snaps. An `Interaction` names
the state it moves, the number of it, and the gesture; its methods say the
rest:

| Method | What it says |
| --- | --- |
| `.range(_:)` | how far the hand may take the value; no end unless said |
| `.snaps(_:)` | where it may rest - `.every(1)`, `[1, 2]`, `.endpoints`; anywhere unless said |
| `.periodic(_:)` | whether it comes round, its range one turn |
| `.reversed(_:)` | which way it grows: to the right or down unless reversed |
| `.release(_:)` | how it goes on let go: `.projected(_:)`, `.nearest(_:)`, `.stay` |
| `.programWrites(_:)` | what a write of the program does to it under the hand: `.interrupt` unless said, `.deferLatest` |

A value grows as the hand moves right or down. A row of cards whose growing
number moves them left - most carousels - says `.reversed(true)`:

```swift
struct Carousel: View {
    @State private var turn = 0.0

    let names = ["Mural", "Nebula", "Ridge", "Bloom"]

    var body: some View {
        VStack {
            PlacementLayout(names, parameters: $turn) { name in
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
list's and a gallery's activation is; `.shade(_:)` darkens a far view by
the `shade` its placement answers.

Laid out right to left, a placement layout keeps the shape its arithmetic writes:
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
        PlacementLayout(["Notes"], parameters: $open) { name in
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
        PlacementLayout(names, parameters: $turn) { name in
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
            PlacementLayout(names, parameters: $turn) { name in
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
        PlacementLayout(["Mural", "Nebula", "Ridge", "Bloom"], parameters: $turn) { name in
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
        PlacementLayout(names, parameters: $turn) { name in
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
            PlacementLayout(names, parameters: $board) { name in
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

            PlacementLayout([0, 1], parameters: $board) { _ in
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
        PlacementLayout(names, parameters: $turn) { name in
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

A run with no ends comes round: `periodic: true` makes one turn of the range
bring the layout back where it was - its upper end is its lower one a turn
on, its snaps repeated each turn - so the hand and the program both move it
on forever. The arithmetic folds the parameters themselves:

```swift
struct Ring: View {
    @State private var turn = 0.0

    let names = ["Mural", "Nebula", "Ridge", "Bloom", "Dune"]

    var body: some View {
        PlacementLayout(names, parameters: $turn) { name in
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

Parameters of several axes are a `LayoutParameters` of your own: a struct of numbers
listing its axes. Each axis moves on its own - one under the hand, another
written by the program - and travels under the one motion of the state that
holds them. Every stored property is an axis; a number worked out of the axes
is a computed one:

```swift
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
            PlacementLayout(names, parameters: $orbit) { name in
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
        PlacementLayout(names, parameters: $dial) { name in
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
        PlacementLayout(names, parameters: $sheet) { name in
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
        PlacementLayout(names, parameters: $arrangement) { name in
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
            PlacementLayout(names, parameters: $arrangement) { name in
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

#### A layout that measures

Each of `context.subviews`, a `LayoutSubviews`, is a `LayoutSubview`: a
handle to one view, in the items' order, found by its place or by its
item's identity (`context.subviews[id: 1]`).
`sizeThatFits(width:height:)` asks how large the view is in a room offered:
`sizeThatFits()` offers nothing and answers the size the view takes by
itself, `sizeThatFits(width: 200)` the size its words take wrapped to 200
points. `firstBaseline(width:height:)` answers where its first line of words
rests. The answer is a `Size` with the view's stated sizes and
bounds in it; measuring writes nothing, and a placement's own bounds stay
the size the view is drawn at.

`.measure(_:)` gives the layout a size of its own from the same views: its
closure is handed a `LayoutMeasurementContext` - the room offered as
`context.proposal`, a `LayoutProposal`, and `context.subviews` - with the
parameters where the layout has any, and
answers a `Size`. The arithmetic's `LayoutPlacementContext` says
`context.proposal` too, the room the layout stands in, both sides known;
both are a `LayoutContext`, so one plan, `plan(_ context: some
LayoutContext<Int>)`, places the views and says the size. Here two fields
stand side by side while their own widths fit, one under the other where
they do not, and the layout is as tall as that makes it:

```swift
struct Fields: View {
    @State private var name = ""
    @State private var city = ""

    var body: some View {
        PlacementLayout([0, 1]) { index in
            TextField(index == 0 ? $name : $city)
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
        let own = fields.map { $0.sizeThatFits() }
        let row = own.reduce(0) { $0 + $1.width } + 12 * Double(max(own.count - 1, 0))
        let width = context.proposal.width ?? row
        let sideBySide = row <= width

        var placements: [Placement] = []
        var (across, down, height) = (0.0, 0.0, 0.0)
        for (field, own) in zip(fields, own) {
            let size = sideBySide ? own : field.sizeThatFits(width: width)
            placements.append(Placement(Rect(x: across, y: down, width: size.width, height: size.height)))
            height = max(height, down + size.height)
            if sideBySide { across += size.width + 12 } else { down += size.height + 12 }
        }
        return (Size(width: width, height: height), placements)
    }
}
```

This layout is placed by no parameters: `PlacementLayout(items) { … }
placements: { context in … }` is lent none, and its arithmetic and its
`measure` are handed the room and the views alone. Its type says so - a
`PlacementLayout<[Int], Int, NoLayoutParameters>` - where one placed by parameters
names their type, a `LayoutParameters`; both are `LayoutAxes`, what any
placement layout is placed by. It has no state of its own
- nothing the hand or the program moves, so no `\.parameters` to read and no
axis to map - and is worked out again when its room changes, a view measures
otherwise, or a state it names with `.following(_:)` is written.

Both arrangements are one layout of the same two views, so a field keeps
what was typed in it and the keyboard as the row becomes a column. A view
is asked once for a room in each working-out of the layout, however often
the arithmetic asks, and a layout that measures is worked out again when a
view of it is sized anew - its words changed, its stated width moved. Read
what the views measure, never where they were last drawn: the room is no
result of the measuring. A stated `width` or `height` on the layout still
bounds what `.measure` answers.

Every platform measures a view in the width offered, as its own layouts do,
so a height offered changes no answer. The layout's own `.measure` is handed
the room the tree states, the same on every platform:

| Side | Known where | `nil` where |
|---|---|---|
| `proposal.height` | the layout states its `height`; it stands in the whole room of a `ZStack` whose height is known, less its own margin and no more than its `maximumHeight` | its toolkit decides it: a column's share, a row's line, the axis a scroller scrolls, a page's own room, a part of a `ZStack` named by `area`, a view another layout's arithmetic places |
| `proposal.width` | the width its toolkit offers; on the Web, the width the browser laid the layout out to | a row asking how wide the layout is by itself; on the Web, the first ask, before the page is laid out |

A side is `nil` only as the layout is measured: placed, its
`proposal` is the room it stands in, both sides known. So
`proposal.height ?? 48` is the whole known room where one is known: a
layout that wants forty-eight points and no more than its room writes
`min(48, context.proposal.height ?? 48)`, measured and placed alike. A known height written - the
layout's own, its `ZStack`'s - has the layout measured again. In a test's
window with no toolkit every view measures nought
([Testing an application](testing.md)).

`PlacementLayout` has its own row in the
[Platform contract](../platform-contract.md); `GalleryView` behaves as far as
the rows it uses - the placement layout and frame reporting - are checked
there.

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
