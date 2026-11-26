# Architecture

StateUI is a platform-neutral Swift model for native interfaces. StateUI's
core owns the description tree, identity, state, diffing, and motion laws. A
platform host owns native objects, platform lifecycle, input callbacks, layout
integration, and display-frame updates.

The model has two reactive paths and one motion axis:

```text
                         a state is written
                                |
               +----------------+----------------+
               |                                 |
       a body read the state             a host surface carries
               |                           the state binding
               v                                 |
    rebuild that description                      v
               |                       update on a host cycle
               v                                 |
        diff -> HostPatch                         |
               |                                 |
               +----------------+----------------+
                                v
                       native object tree
                                |
                                v
                       host-side motion clock
```

Motion is not a third state system. It is how a changed property or a
host-carried state travels from its standing value to its destination.

## One state declaration

`@State` is the only declaration for mutable application state. A value type
keeps its storage while its identity remains in the tree. A class declares its
individual properties with `@State` as well.

```swift
final class Profile {
    @State var name = "Ada"
    @State var notifications = true
}

struct ProfileForm: View {
    @State private var profile = Profile()

    var body: some View {
        VStack {
            TextField(profile.$name)
            Switch(profile.$notifications)
        }
    }
}
```

`@Binding` borrows existing storage. It creates neither another value nor
another owner. `@Environment` reads what the library offers by its name -
`@Environment(\.window)` - and the nearest object an ancestor provided by its
type; it is the route for session state and shared application models.

A state's identity is its storage, not its current value. A state is the UI
thread's: it is read and written on `MainActor`, and a write is what the next
read sees. Another thread posts to it with `$x.post`.

## Reactive path 1: description invalidation

Reading a wrapped state value while a composed body is built records that body
as a reader. A later write invalidates only the current readers of that state.
StateUI rebuilds those descriptions and diffs their result against the retained
tree.

```swift
struct Greeting: View {
    @State private var name = "StateUI"

    var body: some View {
        VStack {
            TextField($name).placeholder("Name")
            Text("Hello, \(name)")
        }
    }
}
```

The body reads `name` to build the `Text`, so an edit rebuilds `Greeting`.
The resulting patch contains only values and descendants that actually
changed. Reader sets are a function of the current tree: when a body no longer
reads a state, that state no longer invalidates it.

This path is for structural decisions and authored values:

- choosing which views or pages exist;
- changing child order or identity;
- computing a property from ordinary Swift values;
- running `onChanged` after a value differs between two descriptions.

It is intentionally not a frame loop.

## Reactive path 2: host-carried state

Handing a `Binding` to a control, driven modifier, feed, conversion, or engine
does not read its wrapped value for dependency tracking. StateUI registers one
typed state channel and the host can read or report it without rebuilding the
body.

```swift
struct Level: View {
    @State private var level = 0.25

    var body: some View {
        VStack {
            Slider($level)
            Rectangle()
                .fill(.cornflowerBlue)
                .scaleX($level)
            Text($level.convert { "\(Int($0 * 100))%" })
        }
    }
}
```

The slider and the scale share `level`'s state channel; the label shows a
second state the conversion works out from `level` on the host cycle. The host
applies a program write to every attachment on its display cycle. A native
input report lands on the same state. A program write is not echoed as a user
event; a handler runs only for input or lifecycle reported by the platform.

A host attachment declares its direction:

| Mode | Meaning | Example |
| --- | --- | --- |
| output | state to native property | driven label text |
| input | native report to state | measured `frame` |
| input/output | both directions on one channel | `Slider($value)` |

One state has one carried shape. A journey channel cannot simultaneously be a
plain text/feed channel. Declare a second state when the two roles are
different.

This path is for continuous or platform-owned values:

- two-way control values;
- properties driven directly by state;
- frame, focus, size, scroll, and gesture feeds;
- conversions evaluated on host cycles;
- engine inputs and outputs.

## Feedback and handler ordering

Bindings and handlers may coexist on one control. The host first commits the
reported value to its state channel, then invokes the handler. The handler
therefore observes the new state.

Program writes are silent at the event boundary. This prevents a write such as
`enabled = true` from pretending that the user toggled the native control.
The same-value guard exists on both sides of the boundary, so a native echo
does not create a render loop.

`onChanged` belongs to the description path. It compares the value carried by
the previous and current descriptions and runs after the tree walk. `onCreated`
and `onDestroying` describe StateUI element lifetime, not native allocation
callbacks.

## Destination, movement, presentation

A value that moves has three owners, and each owns one thing:

```text
  the state           the destination: where the interface is going
      |
      v
  the host layer      the movement: where the value stands on this frame,
      |               how fast it goes, the animation carrying it
      v
  the native view     the presentation: the property the platform draws
```

1. **The destination is the state's.** An `@State` holds one value, and while
   that value animates it is where the animation is going, never the frame it
   has reached. A body, a conversion and an engine following the state all
   read the destination. This half needs no host: a state nothing shows is at
   its value the moment it is written.
2. **The movement is the host layer's.** Handing a state to a control, a
   driven modifier or a scroller gives it one channel in the host layer, which
   owns where the value stands on each frame and how fast it goes. Every
   control tied to the state draws that one answer, so two of them never stand
   in two places. A layout says where each child is going in the same way, and
   the host layer decides where the child stands on the way there.
3. **The presentation is the platform's.** A host applies each frame's result
   to its native views through the toolkit's public properties. It decides no
   value and no timing.

Not every state has a channel, and not every property passes through a
layout: a color handed to a control goes from its channel straight to that
control's property, and a state only a body reads is never animated at all.

Two movements are worked out beside the state instead: a state declared
`@State(animatedBy: .engine)`, whose every frame an engine of the application
writes ([Custom engines](#custom-engines)), and a
[motion layout](../interface/layout.md#a-motion-layout), whose places its own
arithmetic answers as the host asks it frame by frame, where the parameters
stand, and whose views the host brings onto those places.

### How a value flows

```mermaid
flowchart TD
    S["State: the destination and its motion"] --> C["Conversions of destinations: convert, multi"]
    S --> H["Host channel: where the value stands, its speed, its run"]
    C --> H
    N["Native input"] -->|"the user's report"| S
    N -->|"the hand over a layout"| L
    H --> P["A control's property"]
    H --> E["Engines and readings following a journey"]
    E -->|"write a state"| S
    H --> L["A layout: its parameters, its room, its views' measures"]
    L --> G["Each child's place: where it goes"]
    G --> B["The child's body, or the layout's motion: how it comes there"]
    P --> V["The native view"]
    B --> V
    V -->|"a frame read: where the layout puts it, where it is drawn"| S
```

A write goes down: from the state, through a conversion where one stands
between, to the channel, and from the channel to whatever shows the value -
a property, a layout's parameters. A layout says where each child goes, and
the child's body, or the layout's motion, how it comes there. Three things
come back up, each a write of a state like any other: what the user did to a
control, what an engine or a reading following a journey chose to write, and
where a view stands, read by its key into a state. A frame of a state's
animation never comes back as a write of that state.

### What always holds

These hold for every state and every host, and the library's tests keep
them:

| | |
| --- | --- |
| One value | A state's value is the one value of the model. While it animates, it is where the animation is going, never the frame it has reached. |
| One sample | A state has one channel, and every control showing the state draws the same sample of it. |
| Nothing starts by being named | Making a binding, taking `$x.journey` or declaring a conversion starts no channel and no clock. A channel lives while something shows or follows the state. |
| Destinations in, a destination out | A conversion reads where its sources are going and nothing else: never where they stand, how fast they go, or their motion. |
| Watching changes nothing | Reading where a value stands - an engine following a journey, a reading, a body reading the sample - is said outright and never alters the movement it watches. Reading where a view stands is the same: a frame read at either [stage](../interface/layout.md#frame-readings) changes no motion of the view or of the views around it. |
| One way onto a place | A layout says where a view goes; the view's [body](../interface/layout.md#how-children-come-onto-their-places), or the layout's motion, says how it comes there. Nothing else moves that place: no second animation runs beside a body. |
| One result | Every movement ends exactly once, with one result, and a movement begun earlier never answers for one begun later. |
| One clock | Every movement runs on the display's one clock, under one rule for a user who asks for less motion. |

A clock wound by hand therefore gives the same frames every time: a test
that advances it by the same steps reads the same values
([Testing an application](../interface/testing.md#time-wound-by-hand)).

## Journey

A state remains discrete: reading the state answers its destination
immediately. For every `Walked` value, `$value.journey` is a handle to how a
host shows the value between destinations. It owns nothing and starts
nothing.

| Journey member | Meaning |
| --- | --- |
| `sample` | where the host shows the value on this frame, where it is taking it and how fast; `nil` while nothing shows the state |
| `motion`, `setMotion(_:)` | the motion this state travels under wherever it is shown |
| `move(to:_:)` | set a destination; the `MotionRun` it answers awaits how the movement ends |
| `reach(_:)` | where a motion alone would carry the value on from where it stands |
| `stop()` | end the active animation where it currently stands |
| `snap(to:)` | set current value, destination, and zero velocity together |

```swift
struct Fader: View {
    @State private var fade = 1.0

    var body: some View {
        VStack {
            Text("Native motion").opacity($fade)
            Button("Fade").onClicked { $fade.journey.move(to: 0.15, .eased(.milliseconds(400))) }
            Button("Restore").onClicked { $fade.journey.snap(to: 1) }
            Button("Stop").onClicked { $fade.journey.stop() }
        }
    }
}
```

Reading `fade` in a body subscribes to destination writes. Reading
`$fade.journey.sample` in a body subscribes to the host's frames and therefore
rebuilds while the value moves. When a body does not need every frame, read
the view that shows the value, `.samples(\.opacity, into: $shown, .every(.milliseconds(100)))`. When only a native property or
caption needs the live value, sample the state with an engine -
`.engine(sampling: $fade) { _, fade in … }` - and keep the work on the host-cycle path.

One host-carried state is one motion channel shared by all controls attached to
it. Independent motion requires independent state.

## Motion

The complete motion contract, including selection precedence, awaited journey
outcomes, visibility, layout lanes, and the `Walked` value set, is in
[Motion and journeys](motion-and-journeys.md).

StateUI describes destinations once. A host that implements the corresponding
motion surface advances current property values and layout placements on its
native display clock and lands exactly on the described destination. Until a
host has that checked matrix row, an application relies only on the final
destination.

```swift
struct ResizingPanel: View {
    @State private var expanded = false

    var body: some View {
        VStack {
            Rectangle()
                .fill(.cornflowerBlue)
                .width(expanded ? 280 : 120)
                .cornerRadius(expanded ? 28 : 8)
                .motionLaw(.spring(response: .milliseconds(320)))

            Button("Resize").onClicked { expanded.toggle() }
        }
    }
}
```

The write rebuilds the body once. The sparse patch carries the final property
values with `HostTransition` entries. No intermediate description tree crosses
the boundary.

There are three movement laws:

- `MotionLaw.eased` has a duration and easing curve;
- `MotionLaw.spring` has a response and damping, retaining velocity when
  retargeted;
- `MotionLaw.glide` goes on from the speed it was handed and slows onto where it
  is sent, within its longest - a throw.

`MotionLaw.none` snaps. `MotionLaw.inherited` on a described property resolves
through the element, then the application, then `MotionLaw.standard`. A motion on
`@State(motion:)`, or given by `journey.setMotion(_:)`, belongs to that value:
it is what the state's channel travels under whatever shows it, and no
element showing the state decides it. `.motionLaw(_:_:)` can override semantic groups such as opacity, size,
place, transform, spacing, and text. Layout placement uses `HostLayoutMotion`
and `MotionLanes` because a child's native rectangle is a layout result rather
than a described property.

Reduced-motion input is part of the host cycle. The final state remains the
same; only the animation is shortened or removed.

## Custom engines

An engine runs inside the host display cycle and reads and writes state. One
declared with `.engine(following:)` runs on the display cycle after what it
follows changed - once, however many changes came - and once after each
render that describes its view; one declared with `.engine(tracking:)` answers
`.again` while it needs another frame, or `.wait` until then. Following `$x`
wakes it on a write of the destination; following `$x.journey` wakes it on a
frame of where the host shows the value.

A state declared `@State(animatedBy: .engine)` gives the walk itself to an
engine, registered with `.engine(animating:)`:

```swift
struct FallingDot: View {
    @State(animatedBy: .engine) private var y = 0.0

    var body: some View {
        VStack {
            Rectangle()
                .fill(.cornflowerBlue)
                .translationY($y)
                .engine(animating: $y) { cycle, motion in
                    let elapsed = cycle.elapsedSeconds
                    let pull = (motion.destination - motion.value) * 180
                    let velocity = motion.velocity + (pull - motion.velocity * 24) * elapsed
                    let value = motion.value + velocity * elapsed
                    if abs(motion.destination - value) < 0.5, abs(velocity) < 0.5 {
                        motion.finish()
                        return .wait
                    }
                    motion.update(value: value, velocity: velocity)
                    return .again
                }

            Button("Drop").onClicked { y = y == 0 ? 300 : 0 }
        }
    }
}
```

A waiting engine wakes when a state named in `following:` or `tracking:` is
written, and once after a render that describes its view. An engine's own
write does not wake itself; it explicitly returns `.again` when it has more
work. Engines run by ascending priority and stable registration order.
They do not await, ask the host for anything, or touch a control: they run
inside the frame the platform draws.

## Application sessions

The structural path is:

```text
Application -> Scene -> windows -> a view
```

Each structural protocol has one composition property. A window shows a view,
which stands on a page - an arrangement is the page itself - and says what
that page is by modifier: its values with `.pageTitle`, `.pageIcon`,
`.pageBackground`, `.showsNavigationBar`, `.showsTitle`, `.showsBackButton`
and `.backButtonTitle`; its phases with `.onAppearing`, `.onDisappearing`,
`.onNavigatedTo`, `.onNavigatingFrom` and `.onNavigatedFrom`; and what stands
on its bar and over its window with `.titleView { }`, `.toolbar { }` and
`.overlays { }`
([What a view says of its page](../interface/application-and-sessions.md#what-a-view-says-of-its-page)).
A window's own policies, `.hidesWhenInactive` and `.floatsOnTop`, are written
on its `WindowGroup` or `Window`
([Window policy](../interface/application-and-sessions.md#window-policy)).
Runtime values belong to identity-bearing sessions and are obtained with
`@Environment`.

```swift
struct HandbookApp: Application {
    var body: some Scene {
        WindowGroup { HandbookPage() }
    }
}

struct HandbookPage: View {
    var body: some View {
        Text("Hello from StateUI")
            .pageTitle("StateUI")
    }
}
```

An application's body lists its scenes - a window written there, as above, is
a scene of its own - and a scene's body its windows.
`WindowGroup { MainPage() }`, one in the application, is what launch and
*File ▸ New Window* make a window of; `WindowGroup(.kind)` makes as many
windows of a kind as are opened, `Window(.kind)` one, and
`WindowGroup(.kind) { $value in … }` one per value. Each scene stands at most once, from
its first window to its last, and its windows share its `@State`; no window is
a main one. `application.openWindow(.kind)` opens a window in the scene
declaring the kind, which opens with it where it does not stand
([Scenes](../interface/application-and-sessions.md#scenes)). Activation,
restoration, focus, hiding, and closure are mapped to those sessions while
StateUI retains deterministic state and tree ownership.

Navigation paths, tab selections, sidebar visibility, and presented sheets are
state. A control method is invoked through an `@Aim`; an aim identifies a
control and is not state.

## Deterministic ownership

The invariant across every host is one concept with one owner:

- StateUI's core owns state, reader tracking, identity, tree construction,
  diffing, conversions, engines, and motion laws;
- the host owns native objects, native layout integration, input reports,
  platform lifecycle, and the display clock;
- application state owns navigation and presentation choices;
- `HostPatch` is the only reconciliation result a host applies.

The concrete control/property/event surface and its implementation status are
defined in [Platform contract](../platform-contract.md). The typed boundary is
defined in [Host contract](../internals/host-contract.md).
