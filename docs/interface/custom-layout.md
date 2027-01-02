# Custom layout

Use `Layout` when you can calculate each child's rectangle from its data,
measurements or a moving value. You supply the items, a view for each and
a function that places them. The views keep their state, input and
accessibility. Check first whether a built-in container already does the job.

| You want | Write |
| --- | --- |
| buttons that go on in a second line | `HStack { … }.wraps(true)` ([Stack](../controls/Stack.md#onto-the-next-line)) |
| columns shared by several rows | a [Grid](../controls/Grid.md) |
| a few views over one another, each at a place you know | a [ZStack](../controls/ZStack.md#a-part-of-the-room) with `.area` |
| cards the hand turns, throws and lets swing, as a wheel, a fan, a row or a deck | a [CarouselView](../controls/CarouselView.md#cards-with-a-little-weight) |
| views placed by a scale, an angle, a formula | [a `Layout`](#the-smallest-one) |
| a rule worked out from what the views measure | [`.measure`](#a-layout-that-measures) |
| an arrangement that moves along its own path, or under the hand | [`parameters:`](#move-it-with-a-state) |
| one view picked up and put elsewhere | [`.onItemDragUpdated`](#let-the-user-move-one-view) |
| quite different arrangements, and the way between them | [keyframes](#from-one-arrangement-to-another) |

## The smallest one

A day's meetings, each as tall as it is long, sixty points an hour:

```swift
struct Meeting {
    let id: Int
    let title: String
    let start: Double
    let hours: Double
}

struct Day: View {
    let meetings = [
        Meeting(id: 1, title: "Standup", start: 9, hours: 0.5),
        Meeting(id: 2, title: "Design", start: 10, hours: 2),
        Meeting(id: 3, title: "Review", start: 14.5, hours: 1),
    ]

    var body: some View {
        Layout(meetings, id: \.id) { meeting in
            Text(meeting.title).padding(6).background(.lightGray)
        } placements: { context in
            meetings.map { meeting in
                Placement(Rect(
                    x: 0, y: (meeting.start - 8) * 60,
                    width: context.bounds.width, height: meeting.hours * 60))
            }
        }
        .height(9 * 60)
    }
}
```

The schedule starts at 8 am. **Standup** starts 60 points below the top
and occupies 30 points. **Design** starts at 120 and occupies 120.
Return one `Placement` per meeting in the original order. Here `.height`
reserves nine hours of space. Without it a `VStack` would have no way to
know how tall the schedule should be ([give it a size](#give-it-a-size)).

## What it is handed, and what it answers

| | |
| --- | --- |
| the items | any collection, in order. An item is known by its own value, or by `id:`, and two may not be alike |
| the first closure | the view of one item. It fills the rectangle you give it |
| `context.bounds` | the room, from the layout's own top left: its `x` and `y` are 0 |
| `context.subviews` | the views in the items' order, `context.subviews[0]` or `context.subviews[id: 7]`, for [measuring](#measuring-a-view) |
| the answer | an array with one `Placement` for every item, **in the items' order**, wherever they are on the screen |

A `Placement` is a rectangle, and what else you want of the view there:

| Part | Unless said | What it does |
| --- | --- | --- |
| `Placement(rect)` | | where the view is, and how large it is |
| `transform:` | none | moves, turns and sizes the drawing about the view's middle: `.rotate(8).scale(0.9)` |
| `opacity:` | 1 | 1 is opaque and 0 is transparent |
| `zIndex:` | 0 | a higher one is drawn over a lower one, equal ones in the items' order |
| `shade:` | 0 | how much of the layout's `.shade { … }` lies over it: it darkens a far card without showing the one behind |
| `.measureOnly` | | the whole answer for a view you leave out: not seen, not touched, but kept with its state, and measured |

Keep the placement function pure. It can run when the available space or a
child's measured size changes, when the layout rebuilds, and on each frame
of a moving [parameter](#move-it-with-a-state). Avoid writing state or
relying on a previous call. Views can draw beyond the layout's bounds.
Use `.clipsContent(true)` to cut them off at the edge.

### When the answer is wrong

| You see | Because | The log says | Write |
| --- | --- | --- | --- |
| nothing at all | the layout has no height, as in a `VStack`, or no width, as in a row | nothing | `.height`, a `.fill` row of a `Grid`, or [`.measure`](#a-layout-that-measures) |
| the last views gone: they are at the top left with no size | fewer placements than items | `A Layout's placements answered 2 placements for 3 views.` | one for each item; `.measureOnly` for one you leave out |
| a placement of yours that no view takes | more placements than items: the extra ones go | the same words | one for each item |
| a view at the left or top edge, or with zero size | a nonfinite coordinate or size is replaced with 0 | `A Layout's placements answered a number that is not finite` | check for an empty collection or zero size before dividing |
| a state changes and nothing moves | the state is read in the closure alone | nothing | read it in the body, or name it in [`.following`](#follow-another-state) |
| a view jumps to another's place | the items' order is not the placements' | nothing | map the items themselves, as above |

## Give it a size

Without a word of its own a layout takes the room it is given. That is enough
where the parent decides: a page, a `.fill` row of a `Grid`, or a `.height`
written on it. Where the parent asks - a `VStack` asks each child how tall it
is - say it with `.measure`.

### A layout that measures

Two fields are side by side while each gets 140 points, and one under the
other in less. How tall that is depends on the fields, so the layout measures
them. One function works out both answers, and they cannot disagree:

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
        let gap = 12.0
        let rowWidth = 2 * leastWidth + gap
        let width = context.proposal.width ?? rowWidth
        let sideBySide = rowWidth <= width
        let fieldWidth = sideBySide ? (width - gap) / 2 : width

        var placements: [Placement] = []
        var x = 0.0
        var y = 0.0
        var height = 0.0
        for field in context.subviews {
            let fieldHeight = field.sizeThatFits(width: fieldWidth).height
            placements.append(Placement(Rect(x: x, y: y, width: fieldWidth, height: fieldHeight)))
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

The field being typed in keeps its words and the keyboard as it moves: it is
the same view. The Gallery's *Custom Layout, Adaptive fields* does this under
a slider.

Both closures take a `LayoutContext<ID>`, where `ID` is the type of the items'
identity, here `Int`. They differ in what they know of the room:

| Closure | Is handed | `context.proposal` |
| --- | --- | --- |
| `.measure` | a `LayoutMeasurementContext<ID>` | the room offered; a side nobody has decided is `nil` |
| `placements:` | a `LayoutPlacementContext<ID>`, with `bounds` | the room given, both sides |

`proposal.width` is `nil` where a row asks how wide the layout would like to
be. `proposal.height` is `nil` in most places: it is known where the layout
has a `.height` of its own, or fills a `ZStack` that has one. So work from the
width, give a `nil` side a size you would like, `?? rowWidth`, and take the
height only as a limit: `min(48, context.proposal.height ?? 48)`. A `.width`
or a `.height` written on the layout still bounds the answer.

### Measuring a view

| Ask | It answers |
| --- | --- |
| `view.sizeThatFits()` | the size it would like |
| `view.sizeThatFits(width: 200)` | its size when 200 wide, its words wrapped |
| `view.firstBaseline(width: 200)` | how far down its first line of words rests; `nil` with no words |

The answer has the view's own `.width`, `.minimumWidth` and the like in it,
and leaves its `.margin` out. A control is measured by the width alone; a
container that wraps or fills uses a height offered too. Work from what the
views measure, never from where they last stood: a layout that reads its own
frame answers its own question.

### Show one of several forms

Build every form, show the one that fits, and answer `.measureOnly` for the
rest. They stay measured, out of sight and out of the keyboard's way:

```swift
struct AdaptiveAction: View {
    @State private var count = 0

    private func choose(_ context: some LayoutContext<Int>) -> Int {
        let width = context.subviews[0].sizeThatFits().width
        return (context.proposal.width ?? width) >= width ? 0 : 1
    }

    var body: some View {
        Layout([0, 1]) { index in
            Button(index == 0 ? "Add another item (\(count))" : "Add") { count += 1 }
        } placements: { context in
            let active = choose(context)
            return context.subviews.indices.map { $0 == active ? Placement(context.bounds) : .measureOnly }
        }
        .measure { context in context.subviews[choose(context)].sizeThatFits() }
    }
}
```

## Follow another state

Reading `pointer` inside `placements:` alone doesn't register a dependency.
Add `.following($pointer)` so each change recalculates the placements.
Here the names grow as the pointer approaches.

```swift
struct Dock: View {
    @State private var pointer = -1_000.0
    private let names = ["Mail", "Maps", "Music", "Notes", "Photos"]

    var body: some View {
        Layout(names) { name in
            Text(name).textAlignment(horizontal: .center)
        } placements: { context in
            names.indices.map { index in
                let middle = context.bounds.width * (Double(index) + 0.5) / Double(names.count)
                let near = max(0, 1 - abs(pointer - middle) / 120)
                return Placement(
                    Rect(x: middle - 30, y: 28, width: 60, height: 24),
                    transform: .scale(1 + 0.5 * near))
            }
        }
        .following($pointer)
        .height(80)
        .onPointerMoved { at in pointer = at.x }
        .onPointerExited { pointer = -1_000 }
    }
}
```

Move the pointer from **Mail** to **Maps**. Removing `.following($pointer)`
leaves the names unchanged until something else triggers layout. The
modifier registers a dependency without adding an argument to the closure.
Reading `pointer` gives its destination. For a position on each frame,
use `parameters:` below. To derive a separate value from that position,
use [an engine that samples](../concepts/motion-and-channels.md#an-engine-that-samples).

## Move it with a state

There are two ways to change an arrangement, and they look different:

| | A value read in the body | A state lent as `parameters:` |
| --- | --- | --- |
| each view goes | straight to its new place, on a spring of its own | along the path your arithmetic draws, frame by frame |
| how it moves is said by | [`.layoutBodies(_:)`](#views-that-join-leave-and-change-places) | the state's law, `.motionLaw(_:for:)` |
| when only this value changes | the reader rebuilds | the placement function runs with a new sample |
| dragging | reading a state gives its destination | [`.interaction(_:)`](#let-the-hand-move-it) can drive the placement directly |
| write it for | a new order, a switch between two plain arrangements | a path none of `CarouselView`'s shapes has |

A hand of cards that opens along an arc, the parameter going from 0 to 1:

```swift
import StateUI
import StateUIFoundation

struct Fan: View {
    @State private var open = 0.0
    private let names = ["Mural", "Nebula", "Ridge", "Bloom"]

    var body: some View {
        VStack {
            Layout(names, parameters: $open) { name in
                Text(name).textAlignment(horizontal: .center).background(.lightGray)
            } placements: { context, open in
                names.indices.map { index in
                    let degrees = (Double(index) - 1.5) * 18 * open
                    let angle = degrees * .pi / 180
                    let x = context.bounds.width / 2 - 40 + sin(angle) * 160
                    let y = 170 - cos(angle) * 150
                    return Placement(
                        Rect(x: x, y: y, width: 80, height: 110),
                        transform: .rotate(degrees),
                        zIndex: index)
                }
            }
            .height(180)

            Button("Open or close") { open = open == 0 ? 1 : 0 }
        }
        .motionLaw(.spring(response: .milliseconds(420), damping: 0.8), for: $open)
    }
}
```

Press **Open or close**. The state changes to 1 immediately. The second
argument of `placements:` is the current sample, so the cards move along
the arc. Reading the state directly would give the end of the arc.

`parameters:` takes a binding to a `Double` or to
[several numbers](#several-numbers-at-once). The measurement closure also
receives the sample. Omit `parameters:` for a static layout.

## Let the hand move it

`.interaction(_:)` gives the same state to the user's hand: a finger, a
pointer dragged, two fingers on a trackpad, a wheel. What an interaction is -
its range, its snaps, how it goes on let go, what a write of yours does to a
value the hand holds - is
[the hand moving a state](gestures.md#the-hand-moving-a-state).

Cards alike in size, one of them in front, are a
[CarouselView](../controls/CarouselView.md): the hand, the throw and the swing
are ready in it. Write a `Layout` where the cards differ in size, or go along a
path of your own. Here is how little such a run is made of:

```swift
import StateUI

struct Cards: View {
    @State private var turn = 0.0
    @State private var opened = "Tap a card"

    let names = ["Mural", "Nebula", "Ridge", "Bloom"]

    var body: some View {
        VStack {
            Layout(names, parameters: $turn) { name in
                Text(name).textAlignment(horizontal: .center).background(.lightGray)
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
            .onItemActivated { name in opened = name }
            .height(200)

            Button("Next") { turn = min(turn + 1, Double(names.count - 1)) }
            Text("\(opened), card \(Int(turn) + 1) in front")
        }
        .motionLaw(.spring(response: .milliseconds(240)), for: $turn)
    }
}
```

- `.reversed(true)`: a value grows as the hand moves right or down, and here
  dragging left brings the next card.
- `turn` is the snap the run rests on or is going to, so the caption changes
  as the hand passes a card, not on every frame.
- `.onItemActivated` is a tap on a view, or a click, a double-click once.
- A wheel turned notch by notch goes a snap a notch.

Snaps are places on the number, and the range's ends are always among them:
`.every(1)` steps from the lower end, `[1, 2.5]` lists them, `.at(stops)`
takes a list worked out, and `.endpoints` leaves the ends alone, for a drawer
that is open or closed.

A layout adds to the interaction's words how far the hand goes for one unit:

| `unit:` | One unit is | For |
| --- | --- | --- |
| `.frontItem` | as far as the card in front moves for it, whatever size the window gives it | cards that go with the finger |
| `.containerLength` | the room's length | pages |
| `.points(90)`; `.points(1)` unless said | that many points | a pile whose front card hardly moves |

### A card or a page a hand

`.swipe` goes one snap a hand, however far or fast the hand goes, so it needs
`.snaps`. Icons in pages, three to a page:

```swift
struct Pages: View {
    @State private var page = 0.0

    let names = ["Mail", "Clock", "Notes", "Music", "Maps", "Books"]

    var body: some View {
        Layout(names, parameters: $page) { name in
            Text(name).textAlignment(horizontal: .center)
        } placements: { context, page in
            names.indices.map { index in
                let (own, slot) = index.quotientAndRemainder(dividingBy: 3)
                let width = context.bounds.width / 3
                let left = (Double(own) - page) * context.bounds.width
                return Placement(Rect(x: left + Double(slot) * width, y: 0, width: width, height: context.bounds.height))
            }
        }
        .interaction(
            .value($page, gesture: .swipe(.horizontal, unit: .containerLength))
                .reversed(true).range(0...1).snaps(.every(1)))
        .clipsContent(true)
        .height(80)
    }
}
```

Another layout lent the same `$page`, a row of dots, goes with it under the
hand and on every throw.

### Which way the run goes

Half-way between two cards, the number alone does not say which of them is
leaving. A closure that takes a third argument is handed where the motion set
out: the start of the last segment it passed, one a card here. A card then
leaves to the side the hand sends it and tucks in under the pile:

```swift
import StateUI
import StateUIFoundation

struct Pile: View {
    @State private var turn = 0.0

    let names = ["Mural", "Nebula", "Ridge", "Bloom"]

    var body: some View {
        Layout(names, parameters: $turn) { name in
            Text(name).textAlignment(horizontal: .center).background(.lightGray)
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

`.axis(range:segments:)` says how the layout reads the number, and
`.interaction` what the hand does to it. Draw a card at a whole number the
same whichever way it came, and nothing jumps as the hand turns back.

### A ring with no end

`.periodic(true)` joins the ends of the range: the hand and the program go on
round. The arithmetic folds the number itself:

```swift
struct Ring: View {
    @State private var turn = 0.0

    let names = ["Mural", "Nebula", "Ridge", "Bloom", "Dune"]

    var body: some View {
        Layout(names, parameters: $turn) { name in
            Text(name).textAlignment(horizontal: .center)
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
                .reversed(true).range(0...Double(names.count)).periodic(true).snaps(.every(1)))
        .height(200)
    }
}
```

Five items make a range of `0...5`: 5 is 0, a turn on. A layout that also maps
the number with `.axis` says `periodic: true` there too.

### A number nobody bounds

With no `.range` the hand goes on for ever, and with no `.snaps` the value
rests where the hand or its throw leaves it. Inside a scroller keep the answer
bounded all the same: places that grow with the room make the room grow, and
the layout never comes to rest.

## Views that join, leave and change places

Change the items, or a value the body reads, and the views travel: one that
joins fades in, the others make room, a new order slides.
`.layoutBodies(_:)` says on what spring, 300 milliseconds and never past the
place unless you say; `.layoutBody(_:)` on one view says its own. The three
kinds are in [How children come onto their
places](layout.md#how-children-come-onto-their-places).

```swift
struct Table: View {
    @State private var names = ["Mural", "Nebula", "Ridge"]
    @State private var added = 0
    @State private var spread = true

    var body: some View {
        let gap = spread ? 90.0 : 14.0

        VStack {
            Layout(names) { name in
                Text(name).textAlignment(horizontal: .center).background(.lightGray)
            } placements: { context in
                names.indices.map { index in
                    Placement(
                        Rect(x: Double(index) * gap, y: 0, width: 80, height: context.bounds.height),
                        zIndex: index)
                }
            }
            .layoutBodies(.onChange(response: .milliseconds(300), damping: 0.8))
            .height(110)

            HStack {
                Button("Add", action: add)
                Button("Shuffle") { names.shuffle() }
                Button("Spread or gather") { spread.toggle() }
            }
            .spacing(8)
        }
    }

    private func add() {
        added += 1
        names.append("Bloom \(added)")
    }
}
```

`.followsLayout` on a card makes it lag behind the run as the hand turns it and
swing a little where a throw ends:

```swift
struct Swaying: View {
    @State private var turn = 0.0
    @State private var resting = 0

    var body: some View {
        VStack {
            Layout(["Mural", "Nebula", "Ridge", "Bloom"], parameters: $turn) { name in
                Text(name)
                    .textAlignment(horizontal: .center)
                    .layoutBody(.followsLayout(response: .milliseconds(420), damping: 0.55))
            } placements: { context, turn in
                (0..<4).map { index in
                    Placement(Rect(
                        x: context.bounds.width / 2 - 60 + (Double(index) - turn) * 140, y: 0,
                        width: 120, height: context.bounds.height))
                }
            }
            .interaction(
                .value($turn, gesture: .translation(.horizontal, unit: .frontItem))
                    .reversed(true).range(0...3).snaps(.every(1)))
            .onSettled { turn in resting = Int(turn) }
            .height(160)

            Text("At rest on card \(resting + 1)")
        }
    }
}
```

`.onSettled` runs once everything has come to rest - no hand, the number where
it was going, every view in its place - with the number it rests at. It is the
place to save where the user left a run.

If you remove the current card at the end of a collection, update the index
in the same handler. When items remain, `turn = Double(names.count - 1)`
selects the new last card. For an empty collection, show an empty view and
reset `turn` to zero before displaying cards again.

## Let the user move one view

A view says itself that the hand may take it,
`.interaction(.drag(_:begins:))`; the layout hears of it and changes the order.
The held view stays under the hand over the others, and they make room:

```swift
struct Board: View {
    @State private var names = ["Mail", "Clock", "Notes", "Music"]

    var body: some View {
        Layout(names) { name in
            Text(name)
                .textAlignment(horizontal: .center)
                .interaction(.drag(.all, begins: .longPress))
                .controlState(.dragging) { $0.scale(1.18) }
                .motionLaw(.spring(response: .milliseconds(260), damping: 0.55), .transform)
        } placements: { context in
            names.indices.map { index in
                let width = context.bounds.width / 4
                return Placement(Rect(x: Double(index) * width, y: 0, width: width, height: context.bounds.height))
            }
        }
        .onItemDragUpdated { drag in
            // Over another name, the held one takes its place.
            guard let over = drag.over, let from = names.firstIndex(of: drag.id),
                  let to = names.firstIndex(of: over) else { return }
            names.remove(at: from)
            names.insert(drag.id, at: to)
        }
        .height(80)
    }
}
```

| `ItemDragUpdate` | What it says |
| --- | --- |
| `phase` | the hand takes the view, moves it, lets it go, or it was taken away: a `GesturePhase` |
| `id`, `over` | the item held, and the item whose place is under the hand, or nil |
| `at`, `bounds` | where the hand is, in the layout's room |
| `still` | how long it has stood still, told again each long press's time: turn the page once it waits at the edge |
| `velocity` | how fast it goes, points a second |

`begins: .longPress` lifts an icon off a board. `begins: .directional` with
`.vertical` pulls a card up out of a run the hand scrolls sideways. A view
that may be thrown away says so on its drag, `.dismissal(directions: .up,
threshold: 120)`, and the layout's `.onItemDismissed { id in … }` runs once it
has left: remove the item there, or it comes back
([the hand on a view itself](gestures.md#the-hand-on-a-view-itself)).

## Several numbers at once

Make a `LayoutParameters`: a value whose stored numbers are all listed in
`axes`. Each moves on its own, by the hand, by the program, by a control.
`Point`, `Rect` and `Insets` are ones already, so a place moved both ways
needs no type of its own:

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
                Text(name).textAlignment(horizontal: .center).background(.lightGray)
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
            .height(130)

            Slider($orbit.zoom).minimum(1).maximum(2)
            Button("Nearer") { orbit.zoom = 2 }
        }
        .motionLaw(.spring(response: .milliseconds(240)), for: $orbit)
    }
}
```

The slider's thumb goes with the zoom under *Nearer*, and the turn goes on as
it was. `try $orbit.zoom.motionChannel?.move(to: 2)` moves the zoom alone, and
`.motionLaw(_:for: $orbit.zoom)` gives it a law of its own. A number worked
out of the others is a computed property, and is in no list.

`Interaction.simultaneous(_:)` lets one gesture move several numbers, each its
own way. One `.interaction` says all of it: written twice, the second wins.

### Two fingers

`.magnification` multiplies a number by how far two fingers spread, so its
range is above 0. `.rotation(degreesPerUnit:)` moves one a unit for so many
degrees:

```swift
import StateUI
import StateUIFoundation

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
            Text(name).textAlignment(horizontal: .center)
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

With a mouse, a drag with Option or Alt held is two fingers about the layout's
middle, and the wheel with Control held spreads them. Chrome and Firefox
report no turn of a trackpad's two fingers; the drag with Alt does it there.

### A surface moved both ways

One number across and one down are a pan, and two fingers may spread at the
same time:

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
            Text(name).textAlignment(horizontal: .center).background(.lightGray)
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

## From one arrangement to another

Give the number keyframes, and the arithmetic is asked at them alone. Between
two of them every view goes from its place in one to its place in the next. So
a row, a column and a pile become one layout, and the hand moves through it:

```swift
struct Arrangements: View {
    @State private var arrangement = 0.0

    let names = ["Ada", "Ben", "Cy", "Di", "Eve"]

    var body: some View {
        VStack {
            Layout(names, parameters: $arrangement) { name in
                Text(name).textAlignment(horizontal: .center).background(.lightGray)
            } placements: { context, arrangement in
                // Asked at 0, 1 and 2 alone: a row, a column, a pile.
                [row(in: context.bounds), column(in: context.bounds), pile(in: context.bounds)][Int(arrangement)]
            }
            .axis(range: 0...2, keyframes: .every(1))
            .interpolation(.catmullRom)
            .interaction(
                .value($arrangement, gesture: .translation(.horizontal, unit: .points(160)))
                    .range(0...2).snaps(.every(1)))
            .height(260)

            HStack {
                Button("Row") { arrangement = 0 }
                Button("Column") { arrangement = 1 }
                Button("Pile") { arrangement = 2 }
            }
            .spacing(8)
        }
        .motionLaw(.eased(.milliseconds(700), curve: .cubicInOut), for: $arrangement)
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

| `.interpolation(_:)` | Between keyframes a view goes |
| --- | --- |
| `.linear`, unless said | in a straight line |
| `.catmullRom`, `.catmullRom(tension:)` | along a smooth curve, which may swing past a keyframe |
| `.monotone` | along a smooth curve that never passes one |

- Name every snap among the keyframes, so the run rests on an arrangement of
  yours and not on a blend.
- The arrangements follow one another: from the row to the pile the views pass
  the column.
- An arc between two keyframes is drawn as a straight line. Add keyframes on
  the way, or leave them out and let the arithmetic run every frame.
- Blend a `.scale` rather than a width where the views hold much: a size lays
  their content out on each frame.

Without the `.interaction` the buttons alone move it.

The three above are each a `LayoutCurve`. **A curve of your own** is a type
conforming to `LayoutInterpolation`, and is asked for one number at a time. `segment` is the keyframe before the place, `knots` where
the keyframes are, `values` the number at each. `reach` says how many keyframes
beyond the two around the place it reads; there are fewer at an end, so ask the
arrays how long they are:

```swift
struct SmoothStep: LayoutInterpolation {
    let reach = 0

    func value(at place: Double, segment: Int, knots: [Double], values: [Double]) -> Double {
        let (from, to) = (knots[segment], knots[segment + 1])
        guard to > from else { return values[segment] }
        let along = (place - from) / (to - from)
        let weight = along * along * (3 - 2 * along)
        return values[segment] + (values[segment + 1] - values[segment]) * weight
    }
}
```

Write `.interpolation(SmoothStep())`. At a keyframe the views are where your
arithmetic put them, whatever the curve.

## Right to left

A `Layout` keeps its places in every language: a dial and a clock read alike
everywhere. One that runs in reading order, as `Cards` above, says
`.mirrorsRightToLeft(true)`. Its places, its moves and the hand over it then
turn about the middle of the room, and you go on writing left to right.

## Test it

Keep the rule in a function of its own. A test then asks it with no window,
and `Placement` is `Equatable`. A [test window](testing.md#test-a-measured-page)
shows the same rule on a page:

```swift
import StateUI
import StateUITesting

struct Stairs: View {
    let steps = ["One", "Two", "Three"]

    static func places(_ count: Int, in room: Rect) -> [Placement] {
        guard count > 0 else { return [] }
        let width = room.width / Double(count)
        let height = room.height / Double(count)
        return (0..<count).map { index in
            Placement(Rect(x: Double(index) * width, y: Double(index) * height, width: width, height: height))
        }
    }

    var body: some View {
        Layout(steps) { step in
            Text(step).accessibilityIdentifier("step.\(step)")
        } placements: { context in
            Self.places(context.subviews.count, in: context.bounds)
        }
    }
}

let places = Stairs.places(3, in: Rect(x: 0, y: 0, width: 300, height: 90))
assert(Stairs.places(0, in: .zero).isEmpty)
assert(places.count == 3)
assert(places[2].bounds == Rect(x: 200, y: 60, width: 100, height: 30))

let room = TestLayout(size: Size(width: 300, height: 90))
let window = try await TestWindow(configuration: .init(layout: room), motionLaw: .none) { Stairs() }
let last = try window.element("step.Three")
let wide = try last.frame()
assert(wide == Rect(x: 200, y: 60, width: 100, height: 30))

try await window.resize(to: Size(width: 150, height: 90))
let narrow = try last.frame()
assert(narrow.width == 50)

let complaints = window.complaints
assert(complaints.isEmpty)
try await window.close()
```

Also check a single item and a zero-sized rectangle. This layout assigns
every size. If yours asks for a child's natural size, declare `var room`
and register the child's measurement **before** creating the test window,
as in [Test a measured page](testing.md#test-a-measured-page). Try dragging
and releasing in the application to check how it feels.

The Gallery's *Custom Layout* has these under your hand: a home screen, an
application switcher, a deck that changes, a light table, two fingers.

## Names in the compiler's messages

You rarely write these. You meet them in an error, or after the dot:

| Name | What it is |
| --- | --- |
| `LayoutSubviews`, `LayoutSubview` | `context.subviews`, and one of them |
| `LayoutProposal` | `context.proposal`, a width and a height, each of them optional |
| `NoLayoutParameters` | the parameters of a layout lent none: such a layout has no `.axis` and no `.onSettled` |
| `LayoutAxes` | what `NoLayoutParameters` and every `LayoutParameters` share; conform a type of yours to `LayoutParameters` |
| `AxisValues` | places on a number: `.snaps`, `keyframes:`, `segments:` |
| `InteractionGesture`, `InteractionUnit` | `.translation(.horizontal, unit: .frontItem)`, and its unit |
| `InteractionRelease`, `InteractionProgramWrites` | what `.release(_:)` and `.programWrites(_:)` take |
