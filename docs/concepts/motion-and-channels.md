# Motion and channels

StateUI describes a destination once. A native host that implements the
corresponding motion surface advances the visible value on its display clock,
while the Swift tree continues to say where the value is going. Motion
therefore does not create another state system or a frame-by-frame description
tree.

This chapter defines the semantic motion contract, not blanket platform
availability. An unverified host or unsupported `(NodeType, PropertyKey)` pair must
still apply the final destination, normally by snapping. Only checked rows in
[Platform contract](../platform-contract.md) authorize reliance on the channel.

## Which road answers which question

| The author's question | The one road | What answers it |
| --- | --- | --- |
| What is the application's data? | `width`, `width = 200` | `@State` holds the destination; a `Binding` lends the whole value, or one field of it |
| How does a value travel to its next destination? | `MotionLaw`; `.motionLaw(law)`, `.motionLaw(law, .size)`, `.motionLaw(law, for: $width)` | the value is the law; the modifier gives it to an element, a group of its properties, or one binding - declaring it starts nothing ([motion laws](#motion-laws), [one binding, one movement](#one-binding-one-movement)) |
| How do I start or stop a value's movement? | `$width.motionChannel` | an optional, typed handle to the channel standing now: `move(to:_:) throws -> MotionRun` and `stop() throws` ([a state and its channel](#a-state-and-its-channel)) |
| When is describing the look enough? | `.scale(expanded ? 1.08 : 1)`, `.controlState(.pressed) { $0.scale(0.94) }` | where the destination follows from data or a control's state, the description says the value and the host carries the change under the view's law ([described property motion](#described-property-motion)) |
| How did one command end? | `try await run.result()` | a `MotionRun` is the receipt of one movement; `MotionResult` tells arrival, takeover, stop, detachment and refusal apart ([a movement and its result](#a-movement-and-its-result)) |
| Where does the shared value stand on this frame? | `.engine(sampling: $width) { cycle, sample in … }` | a `MotionSample` reads one frame - place, the destination taken, speed, time - and the engine works its result out for that same frame ([an engine that samples](#an-engine-that-samples)) |
| What does this view actually show? | `.samples(\.width) { … }`, `.samples(\.width, into: $shown, .every(…))` | a reading taken once the frame is shown, the control's own style or limit in it; a view's geometry is `\.layoutFrame` and `\.presentationFrame` ([state and reactivity](state-and-reactivity.md#the-channel-and-sampled-readings)) |
| Who works the next place out themselves? | `.engine(animating: $offset) { cycle, motion in … }` | `EngineMotion` lets one animator `update(value:velocity:)` and `finish()` for the length of one call ([an engine that animates](#an-engine-that-animates)) |
| What does the user's hand move? | `.interaction(.value($x, gesture: …))`, `.release(…)` | the interaction names the number the hand takes; its release, where it comes to rest and how ([the hand moving a state](../interface/interaction-and-actions.md#the-hand-moving-a-state)) |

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
  and lands on the destination exactly;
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

## Described property motion

A property that depends on ordinary state rebuilds its reader once and places
the final value in `HostPatch`. A matching `HostDescribedMotion` tells the host how
to reach it:

```swift
struct MovingPanel: View {
    @State private var expanded = false

    var body: some View {
        VStack {
            Rectangle()
                .fill(.cornflowerBlue)
                .width(expanded ? 280 : 120)
                .cornerRadius(expanded ? 28 : 8)
                .motionLaw(.spring(response: .milliseconds(280)))

            Button("Resize").onClicked { expanded.toggle() }
        }
    }
}
```

The host interpolates only a semantic `(NodeType, PropertyKey)` pair it implements and
only between compatible value shapes. Unknown pairs, discrete properties, a
first value with no representable native starting point, and incompatible
compound values snap to their destination. The platform matrix records which
motion surfaces have native tests.

### Selection precedence

For an ordinary described property, StateUI chooses its law in this order:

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
| `.transform` | scale, rotation, and anchors |
| `.spacing` | padding, margin, stack spacing, and grid spacing |
| `.text` | font size, line height, and character spacing |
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
    struct Look {
        var width = 120.0
        var background = Color.cornflowerBlue
        var fontSize = 17.0
    }

    @State private var look = Look()

    var body: some View {
        VStack {
            VStack {
                Text("A property, carried")
                    .fontSize($look.fontSize)
            }
            .width($look.width)
            .background($look.background)

            Button("Expand").onClicked(policy: .cancelPrevious) {
                guard let width = $look.width.motionChannel, let color = $look.background.motionChannel else { return }
                let wider = try width.move(to: 200, .eased(.milliseconds(260), curve: .backOut))
                let warmer = try color.move(to: .orange, .eased(.milliseconds(500)))

                guard case .reached = try await wider.result() else { return }
                guard case .reached = try await warmer.result() else { return }
                try $look.fontSize.motionChannel?.move(to: 28, .eased(.milliseconds(400)))
            }

            Button("Restore").onClicked {
                try $look.width.motionChannel?.move(to: 120, .none)
                try $look.background.motionChannel?.move(to: .cornflowerBlue)
                try $look.fontSize.motionChannel?.move(to: 17, .none)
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
returns the destination immediately. Where the value stands between two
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
it; an engine sampling it counts too, while a reading of what a view shows
opens no channel of its own. Only then does the host carry the state, and
only then is there a sample:

```swift
struct Fader: View {
    @State private var fade = 1.0
    @State private var words = "100%"

    var body: some View {
        VStack {
            Rectangle().fill(.cornflowerBlue).height(40).opacity($fade)
            Text($words)
                .engine(sampling: $fade) { _, fade in
                    words = "\(Int(fade.value * 100))%"
                    return .wait
                }
            Button("Fade").onClicked { fade = 0.2 }
        }
    }
}
```

Every field of a sample is of one frame, and `sample.destination` is the
destination the host had taken by that frame: a state written since already
holds a newer one.

## A movement and its result

A move is a write of the destination, under a motion of its choosing: the
state reads the new value at once and every body that read it is built again,
as after an assignment, while the host animates the value there. It returns at
once, answering a `MotionRun`, whose `result()` awaits how the movement ends:

```swift
@State private var opacity = 1.0

if let channel = $opacity.motionChannel {
    let result = try await channel.move(to: 0.2, .eased(.milliseconds(400))).result()

    if case .reached = result {
        // The value stands at 0.2.
    }
}
```

Every movement ends exactly once:

| Result | Meaning |
| --- | --- |
| `.reached(.animated)` | it traveled to its destination |
| `.reached(.immediate(reason))` | it was put there at once: it stood there already, its motion does not animate, or the user asks for less motion |
| `.superseded` | a newer destination, a movement under `.none`, the user's hand, an engine taking the state over - a movement waiting for the hand included - or what the views declare for the state coming to disagree took the value |
| `.stopped` | `stop()` ended it |
| `.detached` | nothing carries the movement any more: the state's last consumer left, or the animator that had it left or was replaced |
| `.notStarted(reason)` | no movement was made |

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
        Button("Open")
            .onClicked {
                try $offset.motionChannel?.move(to: 300, .eased(.milliseconds(2000)))
                offset = 0   // on the binding's spring, not the two seconds
            }
            .translationY($offset)
            .motionLaw(.spring(), for: $offset)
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
handed the same binding, so they stand at the same value on every frame. How
that value travels is said once, for the binding, on any view that stands
while it should hold:

```swift
struct SharedWidth: View {
    @State private var width = 140.0
    @State private var slow = false

    var body: some View {
        VStack {
            Slider($width).minimum(100).maximum(300)
            Rectangle().fill(.indigo).width($width).height(12)

            Button("Wider").onClicked { width = 260 }
            Switch("Slowly", isOn: $slow)
        }
        .motionLaw(.eased(.milliseconds(slow ? 1200 : 300)), for: $width)
    }
}
```

`width = 260` is a plain write, and it travels under the law. The switch
changes the law of the next movement; one under way keeps the motion it set
out under. A bar that joins half way stands where the others do, and the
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

            Button("Out and back").onClicked(policy: .cancelPrevious) {
                guard let channel = $width.motionChannel else { return }
                let out = try channel.move(to: 260)
                guard case .reached = try await out.result() else { return }
                try channel.move(to: 140, .eased(.milliseconds(900)))
            }
            Button("Stop").onClicked { try $width.motionChannel?.stop() }
            Button("Wide").onClicked { width = 260 }
        }
        .motionLaw(.eased(.milliseconds(300)), for: $width)
    }
}
```

`motionChannel` is nil while nothing consumes the state - no view showing it,
no engine or reading sampling it, no hand moving it - so
`try $width.motionChannel?.move(to: 200)` moves the width if it is consumed and
otherwise does nothing: the state is not written. `width = 260` says the width
is 260 from here on, shown or not, and the first view to show it starts there.

A command is the state's own movement. `move` writes `width` - 260 as the
next line runs, the program's write - and with no motion named it travels
under the binding's law, never under the `.motionLaw` of a view that shows the
state; a motion named at the call is that movement's alone.

A control's own value is commanded through the state the control was handed:
`Slider($level)`, `.scrollOffset($offset)` of a scroll view, and the
parameters of a `MotionLayout`, sent whole in the layout's own type -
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
stand as they did. A state the host shows as it stands - a material, a
choice, a text - has no `motionChannel`: it is assigned.

Commands sent one after another before a frame has passed are heard in
their order, each with its own motion and its own result: two movements of
two numbers of one state - `$table.x.motionChannel` and
`$table.y.motionChannel` - travel side by side, the quicker answered while
the slower is on its way, and a later movement of a number ends the earlier
one of that number `.superseded`. So it is under a hand that waits for the
program: let go, each movement sets out under the motion it was sent with.

A view that sets the state as it stands opens no channel: beside the bar,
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
moved there ended `.detached`, and what stands there now has a channel of its
own. Taking one
in a body reads nothing, so the body is not rebuilt as the channel comes and
goes.

## Stop

`try $width.motionChannel?.stop()` ends the movement `.stopped` where its views
last stood, and the state holds that value as the call returns. A value put
there at once - a measurement or a report observed rather than chosen - is a
movement under `.none`; on a state nothing shows, an assignment is the whole of
it. A stop throws where the state will not stand there:

| Where | `stop` |
| --- | --- |
| the state moves | every view of it stands where it stood, the state holds that value, and the movement ends `.stopped` |
| the state is at rest | nothing is written |
| the state refuses the value it stands at | throws, and the movement goes on |
| the state is a conversion's result | its sources take what the stopped value makes of them by `back:`; with none it throws, and the movement goes on |
| a movement was sent just before it, in the same turn | that movement never begins, and ends `.stopped` |
| a movement is sent just after it, in the same turn | it sets out from where the views stood, and ends as it arrives |

## A throw

A gesture's report says how fast the hand goes, and its end how fast it
lifted. A cubic-out movement sets out three times as fast as it averages, so a
movement a third of that speed's way long leaves at the hand's speed and slows
to rest:

```swift
struct Strip: View {
    @State private var offset = 0.0
    @State private var stands = 0.0
    @State private var start = 0.0

    var body: some View {
        Rectangle()
            .fill(.cornflowerBlue)
            .width(60)
            .height(60)
            .translationX($offset)
            .samples(\.translationX, into: $stands)
            .onPanUpdated { pan in
                switch pan.phase {
                case .began:
                    // Where the strip stands as the hand takes it - a throw still under way included.
                    start = stands
                case .changed:
                    try $offset.motionChannel?.move(to: start + pan.total.x, .none)
                case .ended:
                    let seconds = 0.8
                    let thrown = start + pan.total.x + pan.velocity.x * seconds / 3
                    // The nearest stop of every hundred points to where the throw would land.
                    let stop = (thrown / 100).rounded() * 100
                    try $offset.motionChannel?.move(to: stop, .eased(.seconds(seconds)))
                default:
                    break
                }
            }
    }
}
```

`reach(_:)` answers the same question for a value already moving: where a
motion alone would carry it on from where it stands, at the speed it has.

## Visibility and layout motion

`isVisible` is a semantic visibility transition for a host that implements its
motion contract. On a continuing element, hiding retains the element while it
leaves, removes it from hit testing during that animation, and hides it after
the motion lands. Showing starts from the hidden presentation and enters. The
first description has no before-state to cross, and `.motionLaw(.none)` makes
visibility an immediate flag.

Child placement is not an ordinary authored property. A layout emits one
`HostLayoutMotion` containing a law and `MotionLanes`; the host moves the
existing native child rectangle from its standing placement to the newly
arranged rectangle. Laws naming `.place`, `.width`, and `.height` decide which
lanes travel. The Swift tree still sends only the final arrangement.

Why a layout arranges decides whether its children travel. An arrangement a
patch caused means the layout holds something different - a row inserted, a
card grown - so its children travel, under the layout's own motion or, where it
says nothing, the application's. A room that moves with no patch behind it - a
window resized, a sidebar dragged - is followed exactly, and so is a layout
whose own width changed: a child gliding after the user's hand is late on
every frame. A layout's first arrangement arrives. A size a child states for
itself arrives while its place still travels. A label or a button travels no
narrower than its words need, and a button whose new words need more room
than its box keeps showing its former words until the box holds the new ones.
Reading a frame changes no motion: children travel under their layout's law,
read or not. `.onFrameChanged` and `\.layoutFrame` report the layout's
rectangle - where a traveling view is going, once - and a reading at
`stage: .presentation` follows the steps of the way. A size or a place worked
out from a measurement says `.motionLaw(.none)` itself, on the view for its
size or on the layout for where it puts its children. A child that
joins a layout already standing fades in under the same law, unless a state
owns its opacity or the child says how it enters
([a view that comes and goes](#a-view-that-comes-and-goes)).

Visibility motion and layout motion are part of the cross-platform contract,
but an application relies on them only where [Platform contract](../platform-contract.md)
shows verified host support.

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
            Button("Details").onClicked { expanded.toggle() }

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
| a transition is given to it as it stands | nothing moves |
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
and put back, neither stands twice nor jumps.

A view that has left hears nothing and tells nothing while its exit is
drawn: its handlers, its bindings and its place in the layout ended as the
tree dropped it, and the views around it take its place at once. An exit is
drawn where the host keeps a view as it leaves -
[Platform contract](../platform-contract.md) says which - and for two
seconds at most; elsewhere a dropped view goes at once. So does a view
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
            .fontSize(large ? 28 : 15)
            .transitionID("title")
            .transitionScope(card)
    }
}
```

One view leaves and one comes: where a transition id stands on more than one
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
stands where it is drawn and fades out there, so a view meant to travel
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
            Switch($asGrid)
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
one page, are one - a view coming with the `MotionLayout` that places it too: the card
coming back from its detail travels into its deck. Anything else - two views
of one id leaving, a partner on another page, a view whose `MotionLayout` is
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

            Button("Hide").onClicked(policy: .ignoreWhileRunning) {
                let hiding = try panel.presentationChange { shown = false }
                if try await hiding.settled() == .settled { said = "hidden" }
            }

            Text(said)
        }
    }
}
```

The writes run at once, as plain assignments do. `applied()` waits until the
host took them and answers a `PresentationDelivery`; `settled()` waits
until every movement they started has ended and answers a
`PresentationResult`, whose `.interrupted` names each
`PresentationInterruption` once:

| Answer | Meaning |
| --- | --- |
| `applied()` is `.applied` | the host took the writes |
| `settled()` is `.settled` | every movement came to rest where the change sent it, or it started none |
| `settled()` is `.interrupted([.superseded])` | a later write sent a view elsewhere first, or brought back a view that was leaving |
| `settled()` is `.interrupted([.stopped])` | a state it sent somewhere was stopped where it stood |
| `settled()` is `.interrupted([.detached])` | a view it moved left first |
| `settled()` is `.interrupted([.unsupported])` | a view the writes dropped declares an exit that is not drawn where it stood: it went at once |
| `settled()` is `.interrupted([.limited])` | a view's exit was cut short: too many leaving at once, or one leaving for longer than two seconds |
| either is `.notPresented` | nothing shows the handle's view; the writes stand |

A change watches the properties its writes move under a view's own
`.motionLaw(_:)`, the places a layout carries its views to, the entry of a
view the writes bring and the exit of one they drop - on the handle's view and
every view in it - and the states its writes send somewhere, where the
handle's view or a view in it shows them. A motion layout such a state runs is
waited for until it rests, its views at their places. It stops
nothing and owns nothing: a movement started later is no part of it, so a
new animation never prolongs an old wait, and a task cancelled while it
waits stops waiting while the movements go on. A handle on no view, or on
several, throws before the writes are run.

## An engine that samples

`.engine(sampling: $x) { cycle, x in … }` is arithmetic the host runs before
it shows a frame, handed where the state stands on that frame: a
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
            Button("Turn").onClicked { turn = turn == 0 ? 1 : 0 }
        }
        .motionLaw(.spring(response: .milliseconds(380), damping: 0.86), for: $turn)
    }
}
```

The shade is the number the engine worked out, as it is, so its own law is
`.none`: nothing animates it a second time.

Name several states and each sample is an argument, in the order named and
all of one frame - `.engine(sampling: $x, $y) { _, x, y in … }` - so a
distance or a direction is never worked out of this frame's x and the last
one's y. The engine runs once every state named has a sample, and again when
one changes: a value, a destination or a speed. It answers `.wait` until
then, or `.again` to run on the next frame whatever happens; time passing
alone wakes it not, nor does what it writes itself. One going on with
`.again` runs once a frame: what another engine writes on a frame it has
already run on, it reads on the next. While its view stands it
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
view stands: the host animates nothing of it, and the state takes no motion.
On each frame the engine is handed an `EngineMotion`: it reads the
destination, where it last put the value and at what speed, and says where
the value stands now with `update(value:velocity:)`, or `finish()` once it is
there.

```swift
struct Ball: View {
    @State private var y = 0.0

    var body: some View {
        VStack {
            Button("Drop").onClicked { y = y == 0 ? 160 : 0 }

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
engine not asked, and answers `.reached(.immediate(.motionDisabled))`. With
no `engine(animating:)` mounted for it, the state is the host's to move, as
any is.

See [State and reactivity](state-and-reactivity.md) for conversions, sampling,
and engine composition, and [Host contract](../internals/host-contract.md) for the native
display-cycle obligations.
