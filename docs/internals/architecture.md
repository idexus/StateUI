# Architecture

The whole model on one page: what happens between a write of a state and a
frame on the screen, and who does each part. An application's author meets it
from the outside in [State and reactivity](../concepts/state-and-reactivity.md)
and [Motion and channels](../concepts/motion-and-channels.md); this page is the
same from the inside, for whoever changes it. The packages that hold the parts,
and why, are in [the design notes](../design/architecture.md).

## One change, end to end

```text
  the user taps a button              the user drags a slider
        |                                   |
        v                                   v
  handler on MainActor                report through CoreLink
  writes @State                       lands on the state, no rebuild
        |                                   |
        +-----------------+-----------------+
                          |
          a body read it  |  a control is bound to it
          (path 1)        |  (path 2)
                          v
  render: rebuild the bodies that read it, diff by key -> HostPatch
  cycle:  engines and conversions -> the bound states' changes
                          |
                          v
  host: PatchIntake applies the patch; StateChannels carry the bound values;
        Animator animates both; one walk of the tree sets native properties
                          |
                          v
                   native views on screen
```

## Two reactive paths

There is one declaration, `@State`, and where a state is used decides which
path a write takes. One state may take both.

| | Path 1: a body reads it | Path 2: the host carries it |
| --- | --- | --- |
| Begins with | the wrapped value read while a body is built, which records that body as a reader | a binding handed to a control, a modifier, a conversion or an engine; nothing is read |
| A write | invalidates the current readers alone | reaches every attachment on the display's cycle |
| What runs | those bodies, then the diff | no body; engines and conversions, then the changed states' images |
| What crosses | a sparse `HostPatch` | the state's value, or its channel's lanes |
| Made for | which views stand, their order, their identity, a value computed in Swift | two-way values, properties that move, what the platform reports |

Path 1 is never a frame loop. A reader set belongs to the current tree: a body
that no longer reads a state is no longer built for it.

On path 2 each attachment says which way it goes:

| Direction | Carries | Example |
| --- | --- | --- |
| output | the state to a native property | a driven text |
| input | the platform's report to the state | `.isFocused(into: $focused)` |
| both | both, on one channel | `Slider($value)` |

One state may be shown moving on its channel by one view and set as it stands
by another, `Rectangle().width($limit)` beside `Slider(0.5).maximum($limit)`:
each has its own image of the one state.

### In what order

1. The platform's report is committed to its state.
2. The handler runs, and reads the new value.
3. What the handler wrote is rendered, or carried on the next cycle.

A program's write raises no event of the user's, and the same value written
again stops on both sides of the boundary, so a native echo starts no loop.
`onChanged`, `onCreated` and `onDestroying` belong to path 1: they compare
descriptions and follow the element's life, never a native object's.

## A value that moves

A moving value has three owners, and each owns one thing:

```text
  the state           the destination: where the interface is going
      |
      v
  the host layer      the movement: where the value stands on this frame,
      |               how fast it goes, the animation carrying it
      v
  the native view     the presentation: the property the platform draws
```

- A state's value is where its animation is going, never the frame it has
  reached. A body, a conversion and an engine following the state read the
  destination. A state nothing shows is at its value the moment it is written.
- The host layer gives a state one channel, which every control bound to it
  shows, so two of them never stand in two places. It moves a layout's children
  to their places the same way.
- A host sets each frame's result through the toolkit's public properties. It
  decides no value and no timing.

Not every state has a channel: one that only a body reads never animates. Two
movements are worked out beside the state: the frames an
`.engine(animating:)` writes, and the places a custom layout's arithmetic
answers as the host asks it, frame by frame.

### How a value flows

```mermaid
flowchart TD
    S["State: the destination and its motion"] --> C["Conversions of destinations: convert, multi"]
    S --> H["Host channel: where the value stands, its speed, its run"]
    C --> H
    N["Native input"] -->|"the user's report"| S
    N -->|"the hand over a layout"| L
    H --> P["A control's property"]
    H --> E["Engines sampling a state"]
    E -->|"write a state"| S
    H --> L["A layout: its parameters, its room, its views' measures"]
    L --> G["Each child's place: where it goes"]
    G --> B["The child's body, or the layout's motion: how it comes there"]
    P --> V["The native view"]
    B --> V
    V -->|"a frame read: where the layout puts it, where it is drawn"| S
```

A write goes down. Three things come back up, each a write of a state like any
other: what the user did, what an engine chose to write, and where a view
stands, read by its key. A frame of a state's animation never comes back as a
write of that state.

### What always holds

These hold for every state and every host. Each has tests of its own, named in
[the design notes](../design/architecture.md#a-moving-value-has-three-owners).

| | |
| --- | --- |
| One value | A state's value is the one value of the model. While it animates, it is where the animation is going, never the frame it has reached. |
| One sample | A state has one channel, and every control showing the state draws the same sample of it. |
| Nothing starts by being named | Making a binding, taking `$x.motionChannel` or declaring a conversion starts no channel and no clock. A channel lives while something shows or follows the state. |
| Destinations in, a destination out | A conversion reads where its sources are going and nothing else: never where they stand, how fast they go, or their motion. |
| Watching changes nothing | Reading where a value or a view stands is said outright and never alters the movement it watches. |
| One way onto a place | A layout says where a view goes; the view's body, or the layout's motion, says how it comes there. Nothing else moves that place. |
| One result | Every movement ends exactly once, with one result, and a movement begun earlier never answers for one begun later. |
| One clock | Every movement runs on the display's one clock, under one rule for a user who asks for less motion. |

A clock wound by hand therefore gives the same frames every time.

## Deterministic ownership

One concept has one owner, on every host:

| Owner | Owns |
| --- | --- |
| the application | its states, among them where the user is: paths, tabs, sheets |
| [the core](core.md) | reader tracking, identity, building and diffing the tree, conversions, engines, the timing laws |
| [the host layer](host-layer.md) | the mounted tree, the turn and the frame, channels and animations, layout arithmetic, the rules of input |
| a host | native objects and their life, the toolkit's layout pass, the platform's reports, the display's clock |

`HostPatch` is the only description of a change a host applies
([Host contract](host-contract.md)). The same session gives the same patches
on every run: whatever a dictionary or a set yields is sorted.
