# Motion and channels

You choose **what updates** when you read a value or pass a binding.
You choose **how it moves** separately. Both layers of
[reactivity](state-and-reactivity.md#selecting-a-reactive-path) support
animation. Start with an ordinary assignment.

```swift
struct MovingPanel: View {
    @State private var expanded = false

    var body: some View {
        VStack {
            Rectangle()
                .fill(.cornflowerBlue)
                .width(expanded ? 280 : 120)
                .height(64)
                .cornerRadius(expanded ? 28 : 8)
            Text(expanded ? "Target width 280" : "Target width 120")
            Button("Resize") { expanded.toggle() }
        }
    }
}
```

Press **Resize**. The stack reads `expanded`, so it builds its content
again to choose the new width, corners and caption. The caption changes
immediately. The rectangle animates to its new shape over 200 ms by
default, slowing as it arrives. The stack's closure runs once for the
change. It stays out of the animation loop.

Add `.motionLaw(.spring(response: .milliseconds(280)))` to the rectangle
to change the motion, or `.motionLaw(.none)` to make the change immediate.
The same code still reads `expanded` in all three cases.

## What should move together?

| What changes | Where to choose the motion |
| --- | --- |
| A property computed during a build, like `.width(expanded ? 280 : 120)` | Put [`.motionLaw(_:)`](#described-property-motion) on the view. |
| One value shared by several controls, like `Slider($level)` and `ProgressBar($level)` | Declare [`.motionLaw(_:for:)`](#one-binding-one-movement) once for `$level`. The controls share a motion channel. |
| The positions of children after a layout change | Let the layout move them together or [give each child a spring](../interface/layout.md#how-children-come-onto-their-places). |

Imagine a button sets `level = 1` while the slider is at 50%. The state
already holds 1. A caption derived with `$level.convert` can show the
target immediately. To make the caption count up with the thumb, use
[`.samples(\.value)`](state-and-reactivity.md#the-channel-and-sampled-readings)
on the slider. To drive another property from the moving value **in
the same frame**, use [`.engine(sampling: $level)`](#an-engine-that-samples).

The [Gallery's card layout](https://stateui.dev/#sample/customLayout)
uses the speed of a drag to spread the cards apart. Swift computes their
positions each frame without rebuilding their contents. You can also
[write the animator itself](#an-engine-that-animates) in Swift and use
it on every platform.

## Which road answers which question

| You want | Write | More |
| --- | --- | --- |
| something larger, faded, elsewhere, for a state or while pressed | the look for the state: `.scale(open ? 1.08 : 1)`, `.controlState(.pressed) { $0.scale(0.94) }` | [described property motion](#described-property-motion) |
| another way to travel: a spring, a longer time, none | `.motionLaw(.spring())`; for some of its properties, `.motionLaw(.none, .size)`; for one state wherever it shows, `.motionLaw(.spring(), for: $width)` | [motion laws](#motion-laws), [one binding, one movement](#one-binding-one-movement) |
| a value sent somewhere by a button, stopped, sent at once | `try $width.motionChannel?.move(to: 200)`, `.stop()`, `.move(to: 0, .none)` | [a state and its channel](#a-state-and-its-channel) |
| something done when it has arrived | `try await run.result()` | [a movement and its result](#a-movement-and-its-result) |
| a view that comes and goes with a movement | `.transition(…)` | [a view that comes and goes](#a-view-that-comes-and-goes) |
| one thing going from here to there: a thumbnail and its picture | `.transitionID(…)` | [a shared presentation](#a-shared-presentation) |
| the hand to move it, throw it, catch it | `.interaction(.value($x, gesture: …))` | [the hand moving a state](../interface/gestures.md#the-hand-moving-a-state) |
| a caption saying where it is now | `.samples(\.width) { … }` on the view that shows it | [sampled readings](state-and-reactivity.md#the-channel-and-sampled-readings) |
| another value worked out of it on the same frame | `.engine(sampling: $width) { cycle, width in … }` | [an engine that samples](#an-engine-that-samples) |
| a movement of your own arithmetic | `.engine(animating: $offset) { cycle, motion in … }` | [an engine that animates](#an-engine-that-animates) |

| A mistake | What you see | Write instead |
| --- | --- | --- |
| reading the state to know where the view is | it says the destination, at once | a reading, `.samples(\.width)` |
| `motionChannel?.move(to:)` on a state nothing shows | nothing happens: the channel is nil | write the state, `width = 200` |
| a size worked out of a measurement, left to travel | the layout crawls after every change | `.motionLaw(.none)` on the view it sizes |
| a loop of small writes to animate | jerks, and a build for each | one write under a law, or an engine |

A channel has no setter of a law, a place or a speed: a setting the user
should keep is ordinary state, and a law that follows it is declared from it
(`.motionLaw(slow ? a : b, for: $x)`).

Each road is shown working in the Gallery: *Motion* (laws), *A value the host
moves* (commands through the channel and the law declared from a switch),
*Control states* (the look by a control's state), *Animated properties* (a
movement awaited), *Reading a driven state* (an engine sampling), *A state on a
cadence* (readings by key), *Engine animation* (an animator) and *A state under
the hand* (the hand's interaction).

## Motion laws

`MotionLaw` has three destination-seeking laws:

- `.eased(length, curve: curve)` takes the stated `Duration` - `.milliseconds(300)` -
  and lands on the destination exactly, along the [curve](#curves) you name;
- `.spring(response:damping:)` takes how quickly the spring answers and how it is
  damped - `.spring(response: .milliseconds(260), damping: 0.8)`, 300 milliseconds
  and never past the destination where neither is said - keeps standing velocity
  when retargeted and settles on the destination rather than at an unrelated
  resting point;
- `.glide(longest:)` sets out at the speed the value has and slows onto the
  destination, as long as that speed takes to get there and no longer than
  `longest` - what a value thrown by the hand goes on with.

Two values name no timing:

- `.inherited` resolves through the value or element, the application default,
  and finally `MotionLaw.standard`;
- `.none` snaps to the destination.

A state an engine of the application's animates is said so where the engine
is mounted, `.engine(animating:)`, not by a motion
([An engine that animates](#an-engine-that-animates)).

`MotionLaw.standard` is a 200-millisecond cubic-out movement. Reduced-motion input
may shorten or remove an animation, but never changes its destination.

### Curves

The `curve:` of `.eased` says how the time is spent. Left out, it is `.cubicOut`.

| Curve | The movement |
| --- | --- |
| `.linear` | one speed all the way: a turning wheel, a bar of progress |
| `.sineIn`, `.sineOut`, `.sineInOut` | sets out gently, arrives gently, both |
| `.cubicIn`, `.cubicOut`, `.cubicInOut` | the same, more strongly |
| `.backIn`, `.backOut` | draws back before it sets out; goes past the end and returns |
| `.bounceIn`, `.bounceOut` | bounces at its start; at its end |

## Described property motion

A property that depends on ordinary state is described once, with its final
value, and the host carries what is drawn there. What has nothing between its
values - words, a picture, a choice, a gradient of another kind - shows the
new one at once, and so does a value with no place to set out from.

### Selection precedence

Several laws may be said for one property. StateUI takes, in this order:

1. the last `.motionLaw(motion, values)` on that element whose group matches;
2. the element's base law, `.motionLaw(motion)`;
3. `ApplicationSession.motionLaw`;
4. `MotionLaw.standard`.

A later selective law wins over an earlier matching one. An element's law
applies to that element, not recursively to its descendants. A composed view
may supply a default motion plan, and modifiers written where it is used are
merged over that plan.

`MotionValues` groups semantic changes rather than platform properties:

| Group | Meaning |
| --- | --- |
| `.opacity` | opacity |
| `.color` | every color-valued property |
| `.width` | requested, minimum and maximum width, and the widths a layout gives its children |
| `.height` | requested, minimum and maximum height, and the heights a layout gives its children |
| `.size` | width and height |
| `.shape` | corner radius and outline width |
| `.place` | host-arranged position and translation |
| `.transform` | scale, rotation, and the pivot |
| `.spacing` | padding, margin, stack spacing, and grid spacing |
| `.text` | font size, line height, and letter spacing |
| `.all` | every property, including one with no narrower group |

This lets size snap while placement travels:

```swift
let content = Text("Content")

VStack { content }
    .motionLaw(.spring(response: .milliseconds(240)))
    .motionLaw(.none, .size)
```

Properties that represent an identity, index, count, selection boundary,
range, region, or layout rule are discrete even when encoded as numbers. They
do not acquire an in-between meaning merely because an interpolator could
process their bytes.

## A property a command moves

A property that is sent somewhere - moved to a value, awaited, stopped - is a
state's: the view is handed the binding, and the command goes to the
binding's channel. Properties commanded apart are fields of one state, each
handed to its own modifier:

```swift
struct PanelExample: View {
    struct Panel {
        var width = 120.0
        var background = Color.cornflowerBlue
        var fontSize = 17.0
    }

    @State private var panel = Panel()

    var body: some View {
        VStack {
            VStack {
                Text("A property, carried")
                    .font(size: $panel.fontSize)
            }
            .width($panel.width)
            .background($panel.background)

            Button("Expand", policy: .cancelPrevious) {
                guard let width = $panel.width.motionChannel, let color = $panel.background.motionChannel else { return }
                let wider = try width.move(to: 200, .eased(.milliseconds(260), curve: .backOut))
                let warmer = try color.move(to: .orange, .eased(.milliseconds(500)))

                guard case .reached = try await wider.result() else { return }
                guard case .reached = try await warmer.result() else { return }
                try $panel.fontSize.motionChannel?.move(to: 28, .eased(.milliseconds(400)))
            }

            Button("Restore") {
                try $panel.width.motionChannel?.move(to: 120, .none)
                try $panel.background.motionChannel?.move(to: .cornflowerBlue)
                try $panel.fontSize.motionChannel?.move(to: 17, .none)
            }
        }
    }
}
```

`move` starts the movement and answers its `MotionRun` at once, so two of
them sent one after the other travel together and each is awaited apart; a
result nobody needs is simply left
([a movement and its result](#a-movement-and-its-result)). The width and the
color start together, and the caption grows once both arrived. *Restore* puts
the width and the caption's size back with `.none`, and the color - no motion
named - travels under the law declared for its binding, else the
application's.

A field handed on with `$` makes no reader: the body is not built again as
the three travel, and a command of one leaves the others as they were. The
destination is the state's value as `move` returns, and the state outlives
the view - one that comes later shows where it was sent. `motionChannel` is
there while a view shows the state, and a command through it moves every view
that does ([commanded through its channel](#commanded-through-its-channel)).

Properties that follow ONE value need one state, not a field each: describe
them from it, and they travel as a described change does
([described property motion](#described-property-motion)). A control of an
application's own takes a binding for a property that is commanded, as the
library's controls do
([Extending StateUI](../interface/extending.md#a-state-the-host-animates)).

## A state and its channel

A `@State` whose value conforms to `ChannelValue` is shown by the host on a channel
while something shows it. The state itself remains discrete: reading it
returns the destination immediately. Where the value is between two
destinations is the channel's: `$x.motionChannel` is `nil` while nothing shows
the state, and taking it starts nothing. A movement under `.none` hands the
host the destination under the law that does not move, and the host puts the
value there; `sample.reach(_:)` says where a law would carry the value on
alone from a sample, at the speed it has.

The built-in `ChannelValue` values are `Double`, `Point`, `Rect`, `Insets`, and
`Color`. Each has a fixed set of numeric lanes. A field that is an axis of a
state of several numbers (`$table.zoom`) is one lane of that state's channel;
its own channel moves and stops that lane alone - where an engine animates the
whole state, a stop of an axis the engine moves ends the engine's one
movement.

A state is shown once a control, a driven modifier or a scroller is handed
it, or an engine samples it. Only then does the host carry the state. A
reading of what a view shows opens no channel of its own; it is how a caption
follows a movement:

```swift
struct Fader: View {
    @State private var fade = 1.0
    @State private var words = "100%"

    var body: some View {
        VStack {
            Rectangle().fill(.cornflowerBlue).height(40).opacity($fade)
                .samples(\.opacity) { shown in
                    words = "\(Int((shown * 100).rounded()))%"
                }
            Text($words)
            Button("Fade") { fade = 0.2 }
        }
    }
}
```

## A movement and its result

A move is a write of the destination, under a motion of its choosing: the
state reads the new value at once and every body that read it is built again,
as after an assignment, while the host animates the value there. It returns at
once, answering a `MotionRun`, whose `result()` awaits how the movement ends:

```swift
@State private var opacity = 1.0

if let channel = $opacity.motionChannel {
    let result = try await channel.move(to: 0.2, .eased(.milliseconds(400))).result()

    if result == .reached {
        // The value stands at 0.2.
    }
}
```

Every movement ends exactly once:

| Result | Meaning |
| --- | --- |
| `.reached` | the value is at its destination: it traveled there, or was put there at once - it stood there already, its motion does not animate, or the user asks for less motion |
| `.superseded` | a newer destination, a movement under `.none`, the user's hand, an engine taking the state over - a movement waiting for the hand included - or what the views declare for the state coming to disagree took the value |
| `.stopped` | `stop()` ended it |
| `.detached` | nothing carries the movement any more: the state's last consumer left, or the animator that had it left or was replaced |
| `.notStarted(reason)` | no movement was made |

`run.resultSoFar` is the same without waiting, nil while the movement goes on. A
body that reads it is not built again as the movement ends: await `result()` for
that.

`.notStarted(.noConsumer)` is the answer of a channel kept past its last
consumer: nothing is written. The other reasons say a refusal:
the state refuses the destination, an engine's state was given a law that animates, a
derived state has no way back, what the views declare for the state disagrees
- two laws, two animators, or an animator beside a law.

The destination is written as `move` is called, so moves sent one after
another are in the air together, each awaited apart. A task cancelled while it
waits stops waiting; the movement goes on. An unrelated body rebuild does not
restart or cancel a movement: the motion channel belongs to the state and
continues from its standing value and velocity. A motion passed to `move` is
that move's alone: the next plain write, or a move that names no motion,
travels under the law declared for the binding again.

```swift
struct Drawer: View {
    @State private var offset = 0.0

    var body: some View {
        Button("Open", action: open)
            .translationY($offset)
            .motionLaw(.spring(), for: $offset)
    }

    private func open() throws {
        try $offset.motionChannel?.move(to: 300, .eased(.milliseconds(2000)))
        offset = 0   // on the binding's spring, not the two seconds
    }
}
```

Each movement is answered its own result, and the handler that awaited it
goes on on the main actor. Two handlers whose movements are answered on the
same frame go on in no promised order: where one must follow the other, one
handler awaits the results one after another, and two handlers that each keep
what they heard keep it in a state each.

For a state a host shows, the motion is chosen in this order:

1. an explicit motion supplied to `move(to:_:)`;
2. the law a view declares for the binding, `.motionLaw(_:for:)`
   ([one binding, one movement](#one-binding-one-movement));
3. the application's motion, then `MotionLaw.standard`.

One state is one host motion channel, and the channel is every receiver's:
each control and driven property attached to it shows the same standing value,
destination and velocity, and none of them decides the motion - an element's
`.motionLaw(_:)` says how its own described properties travel. Use separate
states for independent animations.

## One binding, one movement

A state shown in several places moves as one: the thumb and the bar below are
handed the same binding, so they show the same value on every frame. How
that value travels is said once, for the binding, on any view that stays on the page
while it should hold:

```swift
struct SharedWidth: View {
    @State private var width = 140.0
    @State private var slow = false

    var body: some View {
        VStack {
            Slider($width).minimum(100).maximum(300)
            Rectangle().fill(.indigo).width($width).height(12)

            Button("Wider") { width = 260 }
            Toggle("Slowly", isOn: $slow)
        }
        .motionLaw(.eased(.milliseconds(slow ? 1200 : 300)), for: $width)
    }
}
```

`width = 260` is a plain write, and it travels under the law. The switch
changes the law of the next movement; one under way keeps the motion it set
out under. A bar that joins half way is where the others do, and the
slider taken away leaves the bar traveling: the channel is the state's, not
a view's.

The law belongs to the binding, not to the view that declares it and not to
a view that shows the state - `.motionLaw(.none, .size)` on the rectangle is
about the rectangle's own described size and does not hold the shared width
back. `.width(width)` describes the rectangle's own property, rebuilt with
the body; `.width($width)` joins the shared movement, and no body is built
for it.

| The law | What happens |
| --- | --- |
| declared in several places with the same motion - two windows of one scene | they agree, and nothing is cut short as a place comes or goes |
| declared with different motions | said once, naming the places; the state's writes land at once, a movement of it answers `.notStarted(.conflictingDeclarations)`, and `move(to:_:)` with `.none` still puts it there. As the disagreement arises a movement under way ends `.superseded`, its target put |
| its last place gone | the next destination travels under the application's |
| for a field, `for: $table.zoom` | that number's alone, beside the law of the whole `$table`; where the two differ the field's writes land at once and the others travel under the whole state's |
| for a conversion's result, `for: barWidth` | the result's: it travels under it as its sources are written |

Numbers of one state written in one turn travel under one motion, the last
laid; written a frame apart, each goes under its own. A wheel's notch or a
hand taken away rests each number under the law declared for it - its own
axis's, else the whole state's, else the application's - whatever was written
last. A hand let go moves every number it held on together, as one run, under
the law of the one with the farthest left to go.

### Commanded through its channel

`$width.motionChannel` is the channel the state is shown on, there while a
view shows it. Its `move` and `stop` are the state's own, whichever view shows
the state and however many do:

```swift
struct CommandedTogether: View {
    @State private var width = 140.0

    var body: some View {
        VStack {
            Slider($width).minimum(100).maximum(300)
            Rectangle().fill(.indigo).width($width).height(12)

            Button("Out and back", policy: .cancelPrevious) {
                guard let channel = $width.motionChannel else { return }
                let out = try channel.move(to: 260)
                guard case .reached = try await out.result() else { return }
                try channel.move(to: 140, .eased(.milliseconds(900)))
            }
            Button("Stop") { try $width.motionChannel?.stop() }
            Button("Wide") { width = 260 }
        }
        .motionLaw(.eased(.milliseconds(300)), for: $width)
    }
}
```

`motionChannel` is nil while nothing consumes the state - no view showing it,
no engine sampling it, no hand moving it - so
`try $width.motionChannel?.move(to: 200)` moves the width if it is consumed and
otherwise does nothing: the state is not written. `width = 260` says the width
is 260 from here on, shown or not, and the first view to show it starts there.

A command is the state's own movement. `move` writes `width` - 260 as the
next line runs, the program's write - and with no motion named it travels
under the binding's law, never under the `.motionLaw` of a view that shows the
state; a motion named at the call is that movement's alone.

A control's own value is commanded through the state the control was handed:
`Slider($level)`, `.scrollOffset($offset)` of a scroll view, and the
parameters of a `Layout`, sent whole in the layout's own type -
`try $table.motionChannel?.move(to: Table(x: 2, zoom: 1))`.

| Where | `move` answers |
| --- | --- |
| the state travels - a number, a point, a color | the state's movement: `.reached` as it arrives, `.superseded` by its next destination, `.stopped` |
| the state is a conversion's result | the destination goes back to the sources by the conversion's `back:`; with none, `.notStarted(.readOnlyConversion)` |
| the state refuses the destination | `.notStarted(.invalidDestination)` |
| an engine animates the state | the engine's movement, answered as it finishes; a motion named at the call, `.notStarted(.incompatibleAnimator)`; `.none` puts it there at once |
| what views declare for the binding disagrees - laws or animators | `.notStarted(.conflictingDeclarations)`; `.none` puts it there all the same |
| the handle was kept past its channel | `.notStarted(.noConsumer)` |

A movement that did not start wrote nothing: the state and every view of it
stay as they were. A state the host shows as it is - a material, a
choice, a text - has no `motionChannel`: it is assigned.

Commands sent one after another before a frame has passed are heard in
their order, each with its own motion and its own result: two movements of
two numbers of one state - `$table.x.motionChannel` and
`$table.y.motionChannel` - travel side by side, the quicker answered while
the slower is on its way, and a later movement of a number ends the earlier
one of that number `.superseded`. So it is under a hand that waits for the
program: let go, each movement sets out under the motion it was sent with.

A view that shows the state's value as it is opens no channel: beside the bar,
`Slider(0.5).maximum($width)` shows where the width is going at once while
the bar travels there, and with the bar gone `$width.motionChannel` is nil
again, the slider still mounted.

A field has a channel of its own, `$draft.progress.motionChannel`. A field
that is an axis of its state has the channel of that axis alone:
`try $table.zoom.motionChannel?.stop()` stops the zoom and leaves the other
axes traveling. Where an engine animates the whole state, a stop of an axis
the engine moves ends its one movement whole, and a stop of an axis at rest
stops nothing.

A `MotionChannel` stands for the channel it was taken on and keeps nothing
alive. Kept past the state's last consumer (a view showing it, an engine
sampling it), it refuses - `move` answers `.notStarted(.noConsumer)` with
nothing written, `stop` throws - and the channel the state has once it is
consumed again is asked for again. So it is
with a field of a model once the model was exchanged for another, though the
first came back, and with a position of a list once the list lost it: what
moved there ended `.detached`, and what is there now has a channel of its
own. Taking one
in a body reads nothing, so the body is not rebuilt as the channel comes and
goes.

## Stop

`try $width.motionChannel?.stop()` ends the movement `.stopped` where its views
last stood, and the state holds that value as the call returns. A value put
there at once - a measurement or a report observed rather than chosen - is a
movement under `.none`; on a state nothing shows, an assignment is the whole of
it. A stop throws where the state will not take that place:

| Where | `stop` |
| --- | --- |
| the state moves | every view of it is where it stood, the state holds that value, and the movement ends `.stopped` |
| the state is at rest | nothing is written |
| the state refuses the value it is at | throws, and the movement goes on |
| the state is a conversion's result | its sources take what the stopped value makes of them by `back:`; with none it throws, and the movement goes on |
| a movement was sent just before it, in the same turn | that movement never begins, and ends `.stopped` |
| a movement is sent just after it, in the same turn | it sets out from where the views stood, and ends as it arrives |

## A throw

A value the hand throws is an interaction: the state follows the hand, and let
go it goes on at the hand's speed to the stop nearest to where the throw would
end:

```swift
struct Strip: View {
    @State private var offset = 0.0

    var body: some View {
        Rectangle()
            .fill(.cornflowerBlue)
            .width(60)
            .height(60)
            .translationX($offset)
            .interaction(
                .value($offset, gesture: .translation(.horizontal))
                    .range(0...300)
                    .snaps([100, 200])
                    .release(.projected(.spring())))
    }
}
```

[The hand moving a state](../interface/gestures.md#the-hand-moving-a-state)
says the rest.

## Visibility and layout motion

`isVisible` is a semantic visibility transition for a host that implements its
motion contract. On a continuing element, hiding retains the element while it
leaves, removes it from hit testing during that animation, and hides it after
the motion lands. Showing starts from the hidden presentation and enters. The
first description has no before-state to cross, and `.motionLaw(.none)` makes
visibility an immediate flag.

Where a layout puts its children travels too: they move from where they are
to where the new arrangement puts them, and laws naming `.place`, `.width` and
`.height` decide which of these travel.

Why a layout arranges decides whether its children travel. An arrangement a
patch caused means the layout holds something different - a row inserted, a
card grown - so its children travel, under the layout's own motion or, where it
says nothing, the application's. A room that moves with no patch behind it - a
window resized, a sidebar dragged - is followed exactly, and so is a layout
whose own width changed: a child gliding after the user's hand is late on
every frame. A layout's first arrangement arrives. A size a child states for
itself arrives while its place still travels. A label's or a button's new
words show at once, laid out where its box is bound: the box grows its own
size around them and cuts them on the way.
Reading a frame changes no motion: children travel under their layout's law,
read or not. `\.layoutFrame` is the layout's rectangle - where a traveling view
is going, once - and `\.presentationFrame` follows the steps of the way. A size or a place worked
out from a measurement says `.motionLaw(.none)` itself, on the view for its
size or on the layout for where it puts its children. A child that
joins a layout already standing fades in under the same law, unless a state
owns its opacity or the child says how it enters
([a view that comes and goes](#a-view-that-comes-and-goes)).

## A view that comes and goes

A view the tree gains can say how it comes, and one the tree drops how it
goes. `.transition(_:)` names the effect its entry sets out from and the one
its exit goes to:

```swift
import StateUI

struct Details: View {
    @State private var expanded = false

    var body: some View {
        VStack {
            Button("Details") { expanded.toggle() }

            if expanded {
                Text("More to read")
                    .transition(Transition(
                        enter: .opacity.combined(with: .scale(0.97)),
                        exit: .opacity.combined(with: .translation(y: 12))))
                    .motionLaw(.spring(response: .milliseconds(260), damping: 0.85))
            }
        }
        .spacing(12)
    }
}
```

A `TransitionEffect` is the view as it is drawn while absent: `.opacity`
faded out, `.translation(x:y:)` moved from its place, `.scale(_:)` drawn so
many times as large about its middle, `.outside(_:)` wholly out of sight, one
way - past its layout's edge where that clips its content, else past the
scroller or page that shows it. `combined(with:)` puts effects together
in the order written: a move written after a scale is the move as written,
and a scale written after a move scales the move with the view. A
`Transition` holds the effect an entry comes from and the one an exit goes
to; `symmetric(_:)` is one effect for both.

| What happens | What the view does |
| --- | --- |
| it joins a layout already standing | enters from its entry's effect, in place of the fade a joining view comes with |
| it appears with what holds it - a page shown, a window opened | is simply there; with `.initialAppearance(true)` it enters |
| a transition is given to it as it is | nothing moves |
| the tree drops it | it is the application's no more at once, and drawn until it has gone to its exit's effect |
| it comes back, under the same `.id(_:)`, while it is still leaving | a new view goes on from where the leaving one is drawn, at its speed |

Both move under the view's own `.motionLaw(_:)`, else the application's: a
transition says no law of its own. Where neither animates, or the user
asked for less motion, the view is simply there, or gone. A number a state
drives - an opacity carried from a state - stays that state's on the way
in, and the entry moves the others.

A view that comes back is another view: its state starts anew and its
handlers are its own. What goes on is the drawing alone, and only for a view
an author identified - `.id("details")`, `.id(item.id)`, or a `ForEach`
item under its own id - so a line toggled off and on again, or a row removed
and put back, neither shows twice nor jumps.

A view that has left hears nothing and tells nothing while its exit is
drawn: its handlers, its bindings and its place in the layout ended as the
tree dropped it, and the views around it take its place at once. An exit is
drawn in a stack, a grid or a `ZStack`, and for two seconds at most; in any
other holder a dropped view goes at once. So does a view
holding a web view or a map on any host: its engine would run on for as
long as it was drawn.

Hiding a view with `isVisible(_:)` keeps the view and its state, and crosses
as [visibility](#visibility-and-layout-motion) does, whatever transition the
view declares.

## A shared presentation

A thumbnail and its picture are two views and, to the user, one thing. A
`.transitionID(_:)` written on each says so: as one leaves and the other comes
in the same change, anywhere on the page, the one coming sets out from where
the other is drawn and grows onto its own place.

```swift
struct Catalog: View {
    @State private var chosen: Int?

    var body: some View {
        ZStack {
            if let chosen {
                Rectangle()
                    .fill(.indigo)
                    .width(240)
                    .height(160)
                    .transitionID(chosen)
                    .onTapped { self.chosen = nil }
            } else {
                HStack {
                    ForEach([1, 2, 3]) { item in
                        Rectangle()
                            .fill(.indigo)
                            .width(48)
                            .height(32)
                            .transitionID(item)
                            .onTapped { chosen = item }
                    }
                }
                .spacing(8)
            }
        }
        .motionLaw(.spring(response: .milliseconds(420), damping: 0.8))
    }
}
```

The two views stay two views - the picture's state is its own, and nothing
of the thumbnail's is carried over - and they may be of two kinds: what is
shared is where each is drawn, its size and its corner. A transition id is
what a view is drawn as, not who it is: `.id(_:)` and a `ForEach`'s items
share nothing. Under one `.id(_:)` too, two views of one kind among the same
siblings are one view continued, its layout moving it, and nothing is shared.

Where the views meet is the page; `.transitionScope(_:)` on the same view
narrows it to the views naming the same scope - a component's title, written once, meets only
the title of the same card:

```swift
struct CardTitle: View {
    let card: Int
    let large: Bool

    var body: some View {
        Text("Card \(card)")
            .font(.size(large ? 28 : 15))
            .transitionID("title")
            .transitionScope(card)
    }
}
```

One view leaves and one comes: where a transition id is on more than one
view of the page, in its scope, as the change runs - two leaving, two coming,
or another one staying - none takes over from another. Each comes by its own
transition, and StateUI says once which id it was - where
`Complaints.route` sends it, else to the host's log, else on the standard
output.

The entry moves under the entering view's own `.motionLaw(_:)`, else the
application's. Where the layout that held the leaving view keeps a view that
leaves - a stack, a grid, a ZStack - the two are drawn as one on the way: the
leaving one goes along onto where the entering one lands, at the speed it
had, so a view the hand throws goes on as thrown; they cross over near the
smaller of the two, and a rounded corner goes from the one's to the other's;
only the one in front, the larger, fades, so the two never let through what
lies under them. What goes along is the view with the transition id, with
what it holds; anything else that left with it - a caption under a picture -
is where it is drawn and fades out there, so a view meant to travel
whole, an app with its words, has the id itself. Elsewhere the leaving one goes at once.
Going back during the movement sets out from where the picture is drawn at
that moment. On its way the entering view is drawn in front of what it passes
over - every sibling in a stack, and what stood before it in a layout that
layers its children - until it lands; what came in with it keeps its layers,
so a picture's own caption stays over it. The leaving one, going along, is
drawn in front so too, and where one layout holds them both, the larger of
the two is in front there: a picture closing onto its thumbnail is drawn over
the other thumbnails all the way.

One change carries as many transition ids as it holds. A row of tiles laid out
again as a grid, each tile with its own, sends every tile from where it stands in
the row onto its cell. The view made takes over from the one of its id -
where it was drawn, how fast it was moving, its corner - so switching back
during the movement turns each tile from where it is, as fast as it was going:

```swift
struct Tiles: View {
    @State private var asGrid = false

    var body: some View {
        VStack {
            Toggle($asGrid)
            VStack {
                if asGrid {
                    Grid {
                        ForEach([0, 1, 2, 3, 4, 5]) { tile in
                            Rectangle()
                                .fill(.indigo)
                                .cornerRadius(12)
                                .transitionID(tile)
                                .gridRow(tile / 3)
                                .gridColumn(tile % 3)
                        }
                    }
                    .rows(.fixed(84, count: 2))
                    .columns(.fill(count: 3))
                } else {
                    HStack {
                        ForEach([0, 1, 2, 3, 4, 5]) { tile in
                            Rectangle()
                                .fill(.indigo)
                                .cornerRadius(20)
                                .width(40)
                                .height(40)
                                .transitionID(tile)
                        }
                    }
                }
            }
            .motionLaw(.spring(response: .milliseconds(480), damping: 0.78))
        }
    }
}
```

One view leaving and one coming under a transition id, in one window and on
one page, are one - a view coming with the `Layout` that places it too: the card
coming back from its detail travels into its deck. Anything else - two views
of one id leaving, a partner on another page, a view whose `Layout` is
laid out in a room of nothing, which places nothing - is not: each view then
goes by its own `.transition(_:)`.

## A change and what it started

One write often moves several things - a panel fades, the lines in it fade
with it. `presentationChange` on a view's handle runs the writes and answers a
`PresentationChange` to await: what those writes start under that view
is what it watches.

```swift
struct Notice: View {
    @State private var shown = true
    @State private var said = "shown"
    @State private var panel = Control<Stack>()

    var body: some View {
        VStack {
            VStack {
                Text("Saved")
            }
            .opacity(shown ? 1 : 0)
            .motionLaw(.eased(.milliseconds(300)))
            .control(panel)

            Button("Hide", policy: .ignoreWhileRunning) {
                let hiding = try panel.presentationChange { shown = false }
                if try await hiding.settled() == .settled { said = "hidden" }
            }

            Text(said)
        }
    }
}
```

The writes run at once, as plain assignments do. `applied()` waits until the
host took them and answers whether anything shows the handle's view;
`settled()` waits until every movement they started has ended and answers a
`PresentationResult`:

| Answer | Meaning |
| --- | --- |
| `applied()` is `true` | the host took the writes |
| `applied()` is `false`, `settled()` is `.notPresented` | nothing shows the handle's view; the writes stay |
| `settled()` is `.notPresented` after `applied()` was `true` | the application ended before the movements did |
| `settled()` is `.settled` | every movement came to rest where the change sent it, or it started none |
| `settled()` is `.interrupted` | at least one movement ended otherwise |

What interrupts a change: a later write that sends a view elsewhere, or brings
back a view that was leaving; a stop of a state it sent somewhere; a view it
moved that something else took away first; an exit that is not drawn where the view stood, so the
view went at once; and an exit cut short - too many views leaving at once, or
one leaving for longer than two seconds.

A change watches the properties its writes move under a view's own
`.motionLaw(_:)`, the places a layout carries its views to, the entry of a
view the writes bring and the exit of one they drop - on the handle's view and
every view in it - and the states its writes send somewhere, where the
handle's view or a view in it shows them - one an engine animates until the engine
finishes it, one a hand holds back until it arrives after the hand let go. Of a state of
several numbers it watches those the writes changed and the view shows. In a custom layout it watches each
view the writes send to another place, and each following a number they changed, until
that view has come there, whoever else moves the layout meanwhile. It stops
nothing and owns nothing: a movement started later is no part of it, so a
new animation never prolongs an old wait, and a task cancelled while it
waits stops waiting while the movements go on. A handle on no view, or on
several, throws before the writes are run.

## An engine that samples

`.engine(sampling: $x) { cycle, x in … }` is arithmetic the host runs before
it shows a frame, handed where the state is on that frame: a
`MotionSample` with its `value`, the `destination` the host is taking it to,
its `velocity` and the frame's `time`. What the engine writes is shown on the
same frame, so a number worked out of a movement keeps up with it - under the
hand and in a throw alike:

```swift
struct Caption: View {
    @State private var turn = 0.0
    @State private var shade = 1.0

    var body: some View {
        VStack {
            Slider($turn)
            Text("Front card")
                .opacity($shade)
                .motionLaw(.none, for: $shade)
                .engine(sampling: $turn) { _, turn in
                    let next = min(max(1 - turn.value, 0), 1)
                    if shade != next { shade = next }
                    return .wait
                }
            Button("Turn") { turn = turn == 0 ? 1 : 0 }
        }
        .motionLaw(.spring(response: .milliseconds(380), damping: 0.86), for: $turn)
    }
}
```

The shade is the number the engine worked out, as it is, so its own law is
`.none`: nothing animates it a second time.

Every field of a sample is of one frame, and `sample.destination` is the
destination the host had taken by that frame: a state written since already
holds a newer one.

Name several states and each sample is an argument, in the order named and
all of one frame - `.engine(sampling: $x, $y) { _, x, y in … }` - so a
distance or a direction is never worked out of this frame's x and the last
one's y. The engine runs once every state named has a sample, and again when
one changes: a value, a destination or a speed. It answers `.wait` until
then, or `.again` to run on the next frame whatever happens; time passing
alone wakes it not, nor does what it writes itself. One going on with
`.again` runs once a frame: what another engine writes on a frame it has
already run on, it reads on the next. While its view is on the page it
is a consumer of each state's channel, though no property shows the state. A
field that is an axis of its state, `$table.zoom`, is sampled as that
state's own number.

`sample.reach(_:)` is where a law alone would carry the value from there at
the speed it has; it needs nothing but the sample, so one kept after its view
left still answers. `.none` answers the value itself, and `.inherited` nil.

An engine reads and writes states, and commands no channel: a
`motionChannel?.move(to:)` sent from one - or from a layout's `placements` -
is refused and said. A handler commands a channel. And where a caption only
shows a number, a reading does: `.samples(…)` is told once the frame is
shown, while an engine works the frame out.

## An engine that animates

An `.engine(animating:)` mounted for a plain state is what moves it while its
view is on the page: the host animates nothing of it, and the state takes no motion.
On each frame the engine is handed an `EngineMotion`: it reads the
destination, where it last put the value and at what speed, and says where
the value is now with `update(value:velocity:)`, or `finish()` once it is
there.

```swift
struct Ball: View {
    @State private var y = 0.0

    var body: some View {
        VStack {
            Button("Drop") { y = y == 0 ? 160 : 0 }

            Rectangle()
                .fill(.cornflowerBlue)
                .width(40)
                .height(40)
                .translationY($y)
                .engine(animating: $y) { cycle, motion in
                    let seconds = cycle.elapsedSeconds
                    let pull = (motion.destination - motion.value) * 180 - motion.velocity * 24
                    let velocity = motion.velocity + pull * seconds
                    let value = motion.value + velocity * seconds

                    guard abs(motion.destination - value) > 0.5 || abs(velocity) > 1 else {
                        motion.finish()
                        return .wait
                    }
                    motion.update(value: value, velocity: velocity)
                    return .again
                }
        }
    }
}
```

The speed is the value's `Velocity`: signed amounts a second. A number's is
a number, a point's a point, a rectangle's a rectangle and insets' are
insets. A color's is four numbers - red, green, blue, alpha, `[Double]` -
since a channel falling at two a second is no color; `[2, -2, 0, 0]` is a
color turning red twice over in a second.

A state has one animator. The engine runs when the destination is written
and again each frame it answers `.again`; `.wait` waits for the next
destination and is no arrival - `finish()` is what ends a movement awaited
with `move(to:)`. Where the user asks for less motion the value is put at its
destination for the engine, whose arithmetic is not run.

A state an engine animates takes no hand. An `.interaction` naming it moves
the program's other states and leaves it, which is said once, and an engine
mounted while a hand holds the state takes it from the hand. Where the user
should move it too, let the hand move a state of its own that a view shows,
and write the animated one from it -
`.engine(following: $target) { _ in y = target }` - so the engine walks after
the hand.

Through the state's channel, `try $y.motionChannel?.move(to: 120)` hands the
destination to the engine, and a motion of the command's own is refused with
nothing written, `.notStarted(.incompatibleAnimator)`. `.none` is not a
motion but a place: `move(to: 120, .none)` puts the state there at once, the
engine not asked, and answers `.reached`. With
no `engine(animating:)` mounted for it, the state is the host's to move, as
any is.

See [State and reactivity](state-and-reactivity.md) for conversions, sampling,
and engine composition.
