# Gestures, drag and drop

A tap, a swipe, a long press, a pan, a pinch, a turn, and things dragged from
one place to another. Choose by what should move:

| You want | Write |
| --- | --- |
| something done on a tap, a double tap, a long press | [`.onTapped`, `.onTapped(count: 2)`](#tap-and-swipe), [`.onLongPressed`](#long-press) |
| a swipe one way | [`.onSwiped`](#tap-and-swipe) |
| a value the hand moves, throws and catches: a panel, a slider of your own | [`.interaction(.value($x, gesture: …))`](#the-hand-moving-a-state) |
| a view that gives under the finger, or is dragged and thrown away | [`.interaction(.press(…))`, `.drag(…)`](#the-hand-on-a-view-itself) |
| a gesture worked out by arithmetic of your own | [`.onPanUpdated`, `.onPinchUpdated`, `.onRotationUpdated`](#pan-pinch-and-rotation) |
| a mouse passing over | [`.onPointerEntered`, `.onPointerMoved`](#pointer) |
| words dragged out, words or files dragged in | [Drag and drop](#drag-and-drop) |
| cards moved within one surface | [a value dragged within the application](#a-value-dragged-within-the-application) |

For an action with a name write a [Button](../controls/Button.md): the keyboard
and a screen reader reach it by themselves. A gesture goes on any view, a
stack used as one row included.

## Tap and swipe

```swift
enum Route: Hashable { case details, next }
@State private var path: [Route] = []

HStack {
    Text("Open details")
}
.padding(12)
.onTapped { path.append(.details) }
.onSwiped(directions: [.left, .right], threshold: 40) { direction in
    if direction == .left {
        path.append(.next)
    }
}
```

A single tap is pressed as a button is, on every platform: the view is
pressed while the finger or the pointer is over it - out as it leaves, in
again as it comes back - and taps where it lets go over the view; let go
away, or taken by a scroll around it or the view's own drag, it taps nothing.
A style shows the press with `.controlState(.pressed)`:

```swift
Style<ZStack>()
    .controlState(.pressed) { $0.background(.lightGray) }
```

Use `onTapped(count:_:)` for a double or higher tap, which keeps the
platform's own run of taps. A swipe handler receives the one dominant
`ScreenDirection`; the `ScreenDirections` on the modifier say which directions
are recognized.

A view hears taps of one count: with `.onTapped` and `.onTapped(count: 2)` on the
same view both handlers run at the last count written, and the log says so. Put the
other on a view inside or around it. A view also has one swipe threshold, one long-press time
and one `.interaction(_:)`, where several go together in
`.simultaneous(_:)`.

A view that answers a tap is a button to assistive technology. The platform's
accessibility press runs the same handler a tap runs, so a screen reader or an
automation script activates the row without a pointer. Give such a view an
`accessibilityLabel` so the button has a name.

## Long press

```swift
import StateUI

struct PhotoCard: View {
    @State private var selected = false
    @State private var showsActions = false

    var body: some View {
        VStack {
            Text(selected ? "Selected" : "Long press to select")
                .onTapped { selected = false }
                .onLongPressed { selected = true }
            Text("Press a little longer for its actions")
                .onLongPressed(minimum: .milliseconds(800)) { showsActions = true }
        }
        .padding(12)
    }
}
```

A long press answers once a press has stood still as long as the platform's
own, or as long as `onLongPressed(minimum:_:)` asks. Its release is no tap,
and it drags nothing. A press the view drags first is no long press.

Android and Windows keep the system's own time, whatever a view asks, and
Windows tells a long press of a finger or a pen, not of a mouse button; on Android a
control that takes its own press - a slider, a scroller, a list - hears no
long press. The control dictionary says it member by member.

## Pan, pinch and rotation

A continuous gesture reports where it is since it began: `PanUpdate` its
phase and how far it has gone (`total`), `PinchUpdate.scale` how far the fingers have
spread, and `RotationUpdate.angle` how far they have turned, in degrees
clockwise. A handler keeps what it held when the gesture began and applies
the gesture to that:

```swift
@State private var x = 0.0
@State private var moved = 0.0
@State private var scale = 1.0
@State private var scaled = 1.0
@State private var angle = 0.0
@State private var turned = 0.0

Rectangle()
    .fill(.cornflowerBlue)
    .translationX(x)
    .scale(scale)
    .rotation(angle)
    .onPanUpdated { update in
        if update.phase == .began { moved = x }
        x = moved + update.total.x
    }
    .onPinchUpdated { update in
        if update.phase == .began { scaled = scale }
        scale = scaled * update.scale
    }
    .onRotationUpdated { update in
        if update.phase == .began { turned = angle }
        angle = turned + update.angle
    }
```

A pan of two fingers is `.onPanUpdated(touchCount: 2)`. A view asks for one count:
with two of them the last wins, and the log says so. A platform that cannot tell
the count does not hear it.

A view drawn away from where it was laid out - moved, turned or sized - takes
input where it is drawn, on every host: a tap on a turned card's corner is
the card's, and a tap where its frame lies and nothing is drawn is nobody's
(the Gallery's Drawn away sample). A control a platform tracks itself keeps
the platform's own tracking: a button of the Mac's is found where it is drawn
and follows its click by the frame it was laid out in.

Each report also says how fast the gesture goes, a second: `velocity`, a
`Point` for a pan and a number for a pinch or a rotation. It is nought as the
gesture begins and, at its end, as fast as the hand lifted. A view thrown on
from the hand, and caught on its way, needs no handler: [an
interaction](#the-hand-moving-a-state) does it.

## The hand moving a state

A handler hears a gesture; an `.interaction(_:)` gives a state to the hand.
The hand - a finger or a pointer dragged, a trackpad's two fingers, a wheel -
moves a number of the state on the display's own frames, with no handler run
and no view built: whatever shows the state follows the hand, and a write of
the program travels on the same value, so a panel sent somewhere by a button
and caught on its way goes on from where the hand took it:

```swift
struct Panel: View {
    @State private var offset = 0.0

    var body: some View {
        VStack {
            Rectangle()
                .fill(.cornflowerBlue)
                .width(100)
                .height(80)
                .translationX($offset)
                .interaction(
                    .value($offset, gesture: .translation(.horizontal))
                        .range(0...240)
                        .snaps([120])
                        .release(.projected(.spring())))

            Button("Middle") { offset = 120 }
            Button("Start") { offset = 0 }
        }
        .motionLaw(.spring(), for: $offset)
    }
}
```

**A drawer** is the same with two stops, `.range(0...240)` and `.snaps(.endpoints)`.
Leave a strip or a handle in sight while it is closed: a view wholly outside the
window cannot be taken hold of. While the hand moves, the state holds the stop the
drawer would rest at, not where it is. A shade that darkens with it on the same
frame samples it with [an
engine](../concepts/motion-and-channels.md#an-engine-that-samples), reading the
sample's `value`, and shows its own state under `.motionLaw(.none, for: $shade)`.

An `Interaction` names the number and the gesture - for a state of several
numbers the number is its field (`.value($table.zoom, gesture: .magnification)`);
`.range(_:)` says how far the hand may take it - less and less
past an end - `.snaps(_:)` where it may rest, the ends of its range among
them, and `.release(_:)` how it goes on let go: thrown on to the snap nearest
where the throw would end (`.projected(_:)`, and unsaid
`.projected(.glide(longest: .milliseconds(800)))`), onto the nearest to where it was
let go (`.nearest(_:)`), or at once onto the nearest place it may rest at, which
without a range and snaps is where the hand left it (`.stay`). A value grows as
the hand moves right or down, a point a point unless the gesture's `unit:` says
otherwise. Two fingers move a value by `.magnification` or
`.rotation(degreesPerUnit:)`, and several values moved at once are
`Interaction.simultaneous(_:)`. A write of the program to a value the hand
holds takes it from the hand, unless the interaction says
`.programWrites(.deferLatest)`. A [custom `Layout`](custom-layout.md)
takes the same declaration for its parameters, and measures the view in front
for the hand's unit (`.frontItem`).

The state need not be drawn: `.interaction(.value($turn, gesture:
.translation(.horizontal)).release(.stay))` moves a state an engine follows,
left where the hand leaves it.

## The hand on a view itself

An interaction also says what the hand does to the view itself, which moves
no state: the view is drawn off the place its layout gives it while the hand
is on it, and where its layout puts it again once the hand is gone.

A press is watched, not taken - a tap, a scroll and a drag go on as they
would. `.press(values:_:)` hands its effect a `PressUpdate` on every frame
the press moved - where it is in the view (`at`), where about the
view's middle from -1 to 1 (`normalizedLocation`), how far it has gone
(`total`) and how fast (`velocity`) - and draws the view by the
`PresentationOffset` the effect answers: moved, turned and scaled about its
middle. Of the answer only the numbers `values` names are kept, a
`PresentationValues` - `.translation`, `.rotation`, `.scale`, or `.all`. The
effect writes no state; everything it is handed is measured in the view as
its layout places it, so moving the view moves nothing it reads.
`.elasticPress()` is the press most views want: grown a little wherever the
finger goes down, pulled toward it as a band stretched - quickly at first,
less and less toward the view's edge - and stretched the way it is pulled,
wider as the finger goes across, taller as it goes down. It comes after the
finger on a spring of its own, so nothing jumps.

```swift
struct Cards: View {
    var body: some View {
        VStack {
            // Tilts toward the side it is pressed on, and shrinks a little.
            Rectangle()
                .fill(.cornflowerBlue)
                .height(80)
                .interaction(.press(values: [.rotation, .scale]) { press in
                    PresentationOffset(rotation: press.normalizedLocation.x * 4, scaleX: 0.97, scaleY: 0.97)
                })

            // Grown under the finger, pulled toward it and stretched the way it is pulled.
            Rectangle()
                .fill(.tomato)
                .height(80)
                .interaction(.elasticPress(maximumOffset: 8, scale: 1.02, maximumScale: 1.06))
        }
        .spacing(12)
    }
}
```

A press with an effect of its own is drawn at once, and comes back at once
when it lifts. A view that is a body of its layout -
`.layoutBody(.followsLayout())` - is carried by such a press as by any move
of its place: it lags behind the finger and springs back.

`.drag(_:begins:)` gives the view to the hand: it stays under the hand along
its `Orientations` - `.horizontal`, `.vertical` or `.all` - over what is
beside it, and goes back to its place let go: as a body where it is one
(`.layoutBody(_:)`, or its layout's `.layoutBodies(_:)`), at once where it
is none. `begins:` is a `DragStart`:
`.immediately` as soon as the press moves; `.longPress` once it has stood
still a long press's time; `.directional` once its first move goes the
drag's one axis - a first move across is left to whatever is behind the
view, a scroller or a layout the hand moves. Once the drag has begun, the
press is the drag's: let go - moved or not - the view taps nothing, so a card
lifted by a long press and put down where it stood is not opened.

```swift
struct Shelf: View {
    var body: some View {
        HStack {
            // Lifted up or down by the hand; a move sideways scrolls the shelf.
            ForEach(["Mural", "Nebula", "Ridge"]) { name in
                Text(name)
                    .padding(16)
                    .interaction(.drag(.vertical, begins: .directional))
            }
        }
        .spacing(12)
    }
}
```

`.dismissal(directions:threshold:motionLaw:)` on a drag lets the view go for
good. Let go past `threshold` points one of its `directions` - or thrown
that far, as `motionLaw:` carries a throw, a spring unless said - it flies on out
of the room that holds it, and `.onDismissed` runs once it has left, given a
`Dismissal`: the way it went and the hand's speed. The handler removes what
the view shows, and the views beside it close up. A view no handler removes
comes back to its place - after a handler that awaits has ended, so
`.onDismissed(policy:)` may ask before it removes. A press on a view on its
way out catches it.

```swift
struct Reminders: View {
    @State private var notes = ["Milk", "Call Ada", "Tickets"]

    var body: some View {
        VStack {
            ForEach(notes) { note in
                Text(note)
                    .padding(16)
                    // Thrown eighty points to either side, the note leaves the stack.
                    .interaction(.drag(.horizontal).dismissal(directions: [.left, .right], threshold: 80))
                    .onDismissed { _ in notes.removeAll { $0 == note } }
            }
        }
        .spacing(8)
    }
}
```

A press, a drag and values go together in one
`Interaction.simultaneous(_:)`. In a [custom `Layout`](custom-layout.md),
`.onItemDragUpdated` reports a drag of an individual view and
`.onItemDismissed` reports an item thrown out of the layout.

## A gesture taken away

A gesture ends when the hand lets go - or when it is taken away: a call
arrives, a system gesture takes the touch, a scroller around the view
begins to scroll, the view is disabled or shrunk to nothing under the hand.
A gesture taken away is no letting go, on every platform:

| What the hand had | Taken away |
| --- | --- |
| a press | no tap, no click; its pressed look and its `.press` effect let go |
| a pan | `onPanUpdated` hears `.cancelled`, with no speed; never a swipe |
| a pinch, a rotation | ends as `.cancelled`, with no speed |
| a value (`.value`) | no throw: it comes to rest where it was bound, by its `.release` |
| a view (`.drag`) | back at its place; never a dismissal, however far it was taken |

It is told once, and nothing more of that touch reaches the view. A handler
that moved something by a pan puts it back on `.cancelled`:

```swift
struct Drawer: View {
    @State private var pulled = 0.0
    @State private var held = 0.0

    var body: some View {
        Rectangle()
            .fill(.steelBlue)
            .height(120)
            .translationY($pulled)
            .onPanUpdated { update in
                switch update.phase {
                case .began: held = pulled
                case .changed: pulled = held + update.total.y
                case .ended: pulled = held + update.total.y > 60 ? 120 : 0
                case .cancelled: pulled = held
                }
            }
    }
}
```

## Pointer

`.onPointerEntered` and `.onPointerExited` hear a mouse, a trackpad or a pen come and go. `.onPointerMoved`, `.onPointerPressed` and `.onPointerReleased` are given the `Point` in the view's own coordinates. A finger never hovers, so nothing may depend on hover alone.

```swift
struct Coordinates: View {
    @State private var place: Point? = nil

    var body: some View {
        ZStack {
            Text(place.map { "\(Int($0.x)), \(Int($0.y))" } ?? "Point at the box")
        }
        .width(200)
        .height(120)
        .background(.lightGray)
        .onPointerMoved { place = $0 }
        .onPointerExited { place = nil }
    }
}
```

## Drag and drop

A drag can offer text to other views, and to other applications - but on
Android, where a drag stays in the window it began in:

```swift
struct Item {
    let id: String
    let title: String
}

let item = Item(id: "note-1", title: "Shopping")
@State private var dragging: String? = nil
@State private var highlighted = false
@State private var received = ""

Text(item.title)
    .dragText(item.id)
    .onDragEnded { dragging = nil }

ZStack { Text(received.isEmpty ? "Drop here" : "Received \(received)") }
    .onDragEntered { highlighted = true }
    .onDragExited { highlighted = false }
    .onDropped { text in
        // A drop is no exit: the highlight goes here too.
        highlighted = false
        received = text
    }
```

`.isDraggable(false)` turns the drag off for now, and `.onDragStarting` hears
it begin. The payload is declared before the native drag starts. A start handler may
react to the drag but cannot asynchronously replace what the current drag
carries: a drag under way goes on to its end, and what is said meanwhile - other
words, `.isDraggable(false)` - is for the next one. On a touch screen the drag begins once the finger has held the view a
moment, as the platform's own drags do.

### A value dragged within the application

A local drag carries a Swift value between a view and its surrounding surface. Keep a
`LocalDrag<Value>` in state, attach `.dragValue(_:in:)` to the source, and receive it
on the surrounding `ZStack` with `.onLocalDropUpdated(in:_:)`, whose handler takes one
`LocalDropUpdate`: the `value` carried, the drag's `phase`, where it is - `at`,
measured from the surface's top left - and the surface's `layoutDirection`, which lets
a row place an item in reading order. Preview while the phase is `.changed`, commit on
`.ended` and clear the preview on `.cancelled`. A release outside the surface cancels
the drag. The payload stays in this application.

Use `.onLocalDrop(in:proposing:preview:perform:)` when release must
match a preview. Propose a comparable operation, or nil to refuse.
The surface evaluates it again on release and clears the preview before
performing a still-matching operation. Replacing the area or removing the
surface clears its preview and refusal. Include the identity of the target
in the operation when a reorder could change what the same index means. Where the proposal
is nil, the platform's own drag shows the refusal - the no-drop cursor in a browser and on
Windows, the forbidden mark on iOS - a turn after the drag reaches the point; GTK shows its
no-drop cursor once the drag moves again after it; on a Mac the picture slides back as a
refused drag is let go, and Android marks none. A release there performs nothing, as the proposal decides. A surface takes one drop: declared twice on one
ZStack, the later declaration owns it, the earlier is left out, and the
library says so (`UNSUPPORTED_CONTEXT`). Give each area a ZStack of its own
around its sources.

```swift listing LocalDropSample
// Sources/Samples/Gestures/LocalDropSample.swift
enum LabelName: String, CaseIterable { case red = "Red", green = "Green", blue = "Blue" }

@State private var area = LocalDrag<LabelName>()
@State private var labels = LabelName.allCases
private struct Move: Equatable {
    let label: LabelName
    let destination: LabelName
}
@State private var target: Move?
@State private var frames: FrameSet<LabelName>?

var body: some View {
    VStack {
        Text("Drag a label onto another to move it there.")
        ZStack {
            HStack {
                ForEach(labels, id: \.self) { label in
                    ZStack { Text(label.rawValue).alignment(horizontal: .center, vertical: .center) }
                        .width(80).height(48)
                        .stroke(label == target?.destination ? Palette.accent : Palette.outline)
                        .lineWidth(2)
                        .frameKey(label)
                        .dragValue(label, in: area)
                }
            }
            .spacing(0)
        }
        .width(240).height(48)
        .onFramesChanged(for: LabelName.self) { frames = $0 }
        .onLocalDrop(in: area, proposing: proposal, preview: $target, perform: move)
        Button("Restore order") { labels = LabelName.allCases }
            .isEnabled(labels != LabelName.allCases)
    }
    .spacing(12)
}

private func proposal(_ drop: LocalDropUpdate<LabelName>) -> Move? {
    guard let destination = labels.first(where: { frames?.contains(drop.at, in: $0) == true }),
          destination != drop.value, labels.contains(drop.value) else { return nil }
    return Move(label: drop.value, destination: destination)
}

private func move(_ action: Move) {
    guard let from = labels.firstIndex(of: action.label),
          let place = labels.firstIndex(of: action.destination) else { return }
    var order = labels
    order.insert(order.remove(at: from), at: place)
    labels = order
}
```

The sample finds the label under the drag by `frameKey(_:)` and
`.onFramesChanged(for:)`: [several views' frames
together](frame-readings.md#several-views-together). A key that is absent, or
written on two views, is no target.

### Files from the system

Files dragged from the system - from a file manager, another application, the
desktop - land on a view through `onDropped(files:)`, as `ChosenFile`s of the
kinds it lists, an empty list taking any file:

```swift
@State private var report = ""

ZStack { Text("Drop a report here") }
    .onDropped(files: [FileType("Text", extensions: ["txt", "md"])], policy: .waitForPrevious) { files in
        report = String(decoding: try await files[0].read(), as: UTF8.self)
    }
```

A view may take words and files both; `onDragEntered` and `onDragExited` serve
either. Files of other kinds are not taken, and a drop holding none of the
view's kinds is heard by nobody. A dropped file reads and launches as one the
user opened ([Files and links](asking-the-platform.md#files-and-links)).
