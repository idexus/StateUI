# Channels

A state is discrete: reading `fade` answers the destination at once, and
writing it sends the value there. Its channel is how a host shows the value
between two destinations - inside the core, the channel's lanes
(`ChannelLanes`); an application reaches it through the binding's channel,
`$fade.motionChannel`, which owns nothing and starts nothing. A value that can have one conforms to `ChannelValue`: a number,
a point, a rectangle, insets, a color. Text has no half way, a whole number
animated through rounding stutters, and a truth value has two places and no
distance, so none of them is `ChannelValue`.

Of a moving value's three owners
([architecture](../architecture.md#a-moving-value-has-three-owners)) the core
is the first: it holds the destination, and of where the value stands only
what the host layer reported.

## The channel lanes

A value the host animates lies on its image as `ChannelLanes`, the shape a
host's animation is fed from, read through `HostBoundary.channelLanes(from:)`:

```text
  value        w lanes   where it stands, as the host last said
  destination  w lanes   where it is going: the state's own value
  velocity     w lanes   signed, per second, lane by lane - kept as numbers (a speed)
  law          3 lanes   LawLanes: [kind, millis, curve or damping]
  completion   1 lane    the negative id a waiter is registered under, or 0
  stopped      1 lane    how many times an animation stopped - a counter, so two
                         stops in a row are two changes
                         (w = the value's own lane count; 3w + 5 in all)
```

One of these is one state channel on the host however many controls are handed
`$fade`: each control holds a handle on the one value, written from the same
lanes on the same frame, so two controls on one state can never stand in two
places.

## A speed

How fast a value goes is its type's `ChannelValue.Velocity`: signed amounts a
second, one for each lane, in the lanes' own order.

```text
  Double                  Double
  Point, Rect, Insets     themselves: a width shrinking, an edge going in
  Color                   [Double] - red, green, blue, alpha
  an application's type   [Double], unless it names another
```

A speed is no value of the type it is the speed of. A color's channel falls
at two a second and no color holds a channel below nought, so a color's speed
is numbers; a rectangle keeps a negative width as it is, so a rectangle's
speed is a rectangle. `ChannelValue.velocity(lanes:)` and `velocityLanes(_:)` are
the two ways across, and a type that names no speed of its own has both for
nothing.

`ChannelLanes.velocity` is therefore the lanes as they lie, never a value: it
is read from the image and laid back number for number, and where a throw
reaches (`MotionSample.reach(_:)`) is worked out of the speed the host said
(`ChannelSample.velocity`). `EngineMotion.velocity` reads it as the type's
`Velocity`, and `update(value:velocity:)` takes one - a speed of another
count than the value's lanes, or of a number that is none, is refused and
said, and the frame writes nothing.

The trap is the speed read through the value's type: a color made of the
speed's lanes holds each to a channel's range and its eight bits, and laid in
the theme in force it is another color again - a channel falling at two stood
still (`ChannelValueVelocityTests`). `MotionSample.velocity` is read lane by lane, in
the value's own `Velocity`.

## A channel's life

A channel exists while the state has a consumer: a property of a live element
showing it, an engine sampling or animating it, or a hand moving it. The core
counts them on the image (`CarriedImage.consumers`); the host layer counts the
same ones ([motion in the runtime](../host/motion.md#state-channels)).

```text
  no consumer          a value and a motion; no sample, no speed, nothing to wait for
  the first consumer   a channel of a new generation, at the destination, still
  another consumer     joins the channel where it stands
  one of several goes  the rest go on
  the last one goes    a movement under way ends `.detached`; the sample goes
  attached again       a new generation; nothing of the last one comes back
  another model, or    a new generation on the channel that stands: a movement under
  a position lost      way ends `.detached`, and what comes to stand there starts still
```

The count changes element by element as a tree is walked, and is settled once
the walk is done (`Differ.settleChannels`): a consumer that leaves one element
for another in the same walk never closes the channel. As a channel closes the
image is laid at its destination, still, so the next channel starts there and
replays nothing it did not see: what commands had yet to send ends with the
channel too, its crossings dropped (`CarriedImage.detachRun`).

An element's driven properties tie it to their states; the channels its
engines and readings follow with no property are told to the host apart, in
`HostPatch.consumed`, so the host carries a channel for a state nothing draws.

The trap is a getter that makes a channel. Taking `$x.motionChannel` makes no
image and asks for no cycle - it is nil while nothing consumes the state - so a
thousand handles cost nothing (`ChannelLifetimeTests`).

## A binding's channel

`$width.motionChannel` is the handle a movement is commanded through:
`move(to:)`, `move(to:_:)` and `stop()`, and nothing else - no setter of the
motion, the position or the speed. It is there while the state has a channel
and nil otherwise, so `try $width.motionChannel?.move(to: 200)` says "if a
view shows it", and `width = 200` says "from here on", shown or not.

The getter is passive. It asks what already stands and makes nothing: the
state's own storage, or a field's source where a build made one
(`LentPart.standingSource`) - never `Binding.storage`, which makes a field a
source and arms a model's hearing. A field that is an axis of its owner is
asked first, for the same reason: its handle is the owner's channel with that
lane alone. A body that takes a handle records no read.

A handle stands for one channel. It knows the storage weakly and the
channel's generation (`CarriedImage.generation`), so a command through a handle
whose storage is gone, whose state nothing shows, or whose channel is of
another generation is refused before anything is written: `move` answers
`.notStarted(.noConsumer)`, `stop` throws. The generation counts, it does not
compare: a model exchanged for another and back again is two generations on,
though the object is the one the handle was taken on. A field read past an
object is heard only once the object's setter has returned, so a command first
brings the field's source up with its model (`catchUpWithItsModel`) - else a
handle of the model before would write the model that stands. A command a live handle takes is
the state's own movement: the state's refusal, a conversion's way back and the
law declared for the binding hold as for any movement.

A channel's command is the one road to a movement (`Binding.send`, internal).
On a state an engine of the application animates, `.none` through the channel
is no motion of the command's own but a place to be put at: the state lands there
once, the movements handed to the engine end `.superseded`, the engine is not
asked until the state is written again (`AnimatingEngine.putAt`), and the run is
answered `.reached` once the host has shown it.

A command is admitted before the channel is looked at (`MotionChannel.admit`).
In a superseded run it throws `CancellationError`. While the application's
host is closing, and from a conversion's arithmetic - which is worked out, and
may be worked out again - it throws `StateUIError.notPerformed`, `move` and
`stop` alike, and nothing is written (`ChannelMovementTests`).

The arithmetic that works a frame out commands no channel either
(`FrameArithmetic`): an engine's run, and a layout's placements and its own
size. It reads samples and writes states; a command sent from it would reach
a channel the frame is being worked out of, and mix what it read with the
next movement. So `move` and `stop` throw there, and the refusal is said as
well: such a closure throws nothing, and behind `try?` a refusal alone would
pass unseen. A handler commands a channel (`FrameArithmeticTests`). The mark
is the arithmetic's own run, not whatever happens to be on the stack under
it: a handler begun meanwhile - an event a view raises as it is measured, an
`onCreated` a render finds there - is begun outside it, at the one place
every handler's run begins (`GateRuns.start`, `FrameArithmetic.outside`). A
layout's curve between its keyframes is its arithmetic too, and is asked
under the mark - how far it reads (`reach`) and each number between the
keyframes: a curve of the application's that reaches the UI thread's state is
refused as the placements are.

The trap is a handle that keeps something alive, or that steers a channel
opened after it was taken: an application may keep one in a property for as
long as it likes (`MotionChannelTests`).

## The sample

The sample (`ChannelSample`, read as a `MotionSample`) is the host's last report of the channel, whole: where the
value stands, the destination the channel is taking it to, and its speed, with
the time of the display's frame it is read on. It is nil where the state has no
channel.

```text
  sample.value         where the host shows it
  sample.destination   the destination the channel had taken; the state's own
                       value may be a newer one waiting for its frame
  sample.velocity      per second, lane by lane
  sample.time          the frame's time, shared by every sample read on it
```

The core keeps the report as `CarriedImage.sample`, set by
`Renderer.hostReported` from the channel's own word and never pieced together
from lanes this side wrote since. It carries no time of its own: a channel
standing still is the same sample on every frame and wakes nobody; the time
handed out is the board's `frameTime`, the latest frame the core heard of.

## An engine's samples

`.engine(sampling: $x, $y) { cycle, x, y in … }` hands an engine where each
state stands on the frame being worked out: a `MotionSample` each, in the
order the states are named - `value`, the `destination` the channel was taking
it to, `velocity` in the value's own `Velocity` ([a speed](#a-speed)), and the
frame's `time`.

```text
  one declaration     the samples are a parameter pack; every state is resolved once,
                      as the view is described (`SampledState`)
  a consumer          of each state's channel while its view stands, though no
                      property shows the state
  no run              until every state named has a sample
  one frame           every sample of a run carries the run's own instant, the one
                      that stood still too - and so does one read inside the run,
                      as an engine is handed it: a cycle's instant is the latest frame's
                      this side heard of, a report's or its own, and a report made
                      while the cycle runs moves no clock
  one set a frame     a number another engine wrote on this cycle - where it is
                      going, or where it stands, put there at once - has its sample
                      of the frame still to come (`CarriedImage.awaited`, by axis):
                      the run is put off, not made, and comes in the round after
                      the host's answer, handed the whole set once - where the
                      engine that writes says the lower priority
  put off             a sampler keeps its turn in this frame and its last answer.
                      It receives the time since its last run, zero on the first
                      frame after a silence. Each round clears the axes awaited
                      by the preceding round
  a changed sample    its value, its destination or its speed - never time alone,
                      never the engine's own write
  a field of a state  a field that is an axis of its state is that state's lane:
                      its own number of the state's sample
```

A whole state's engine follows the state's presentation watch. One sampling
a field that is an axis follows a `LaneWatch`, kept by the state a lane: the
state's own watch moves when any of its numbers does, the lane's only where
that number's value, destination or speed did, so another axis moving alone
is no reason to run.

`sample.reach(_:)` is where a law alone would carry the value from the
sample, by the speed as it is, worked out of the sample alone - so of one kept
after its view left. `.none` answers the value; `.inherited` names no law a
sample knows and answers nil.

A state the host writes itself - a feed - has no channel to have: an engine
handed one would wait for a sample that never comes, which is said as its
view is described. A conversion's result is a state with a channel of its own
and is sampled as any other.

The trap is reading a second state inside the closure instead of naming it:
what the closure reads of a state it does not sample is the state's
destination, not where it stands, and of no frame in particular.

## Two reader sets

A body that reads `fade` is a reader of the state's storage and is asked when
the destination moves. No body reads the sample: an engine sampling the state
is handed it, and compares the state's `PresentationWatch` - asked when the
sample changes, comes or goes. The watch is made at the first such engine; it
is no image and keeps no channel
([what wakes an engine](cycle.md#what-wakes-an-engine)).

## Which motion

A channel with the host's animator travels under, in order:

```text
  the motion given to `move(to:_:)`     that move's alone
  the law a view declares for it        `.motionLaw(_:for:)`, the binding's
  the application's                     `ApplicationSession.motionLaw`
  `MotionLaw.standard`
```

No receiver decides it: a channel is every receiver's, so an element's
`.motionLaw(_:)` says how that element's described properties travel and nothing
about a state it shows. What a view says of a state's travel it says for the
binding ([a law for a binding](#a-law-for-a-binding)). `.inherited` on the image is a request the crossing
answers with the application's motion on every read (`CarriedImage.crossing()`,
`inherited`), so a change of the application's reaches a value already
standing.

A law declared or let go changes what the next destination travels under. It
lays nothing on the image: a movement begun keeps the motion it set out under.

## A law for a binding

`.motionLaw(_:for:)` declares how the destinations of the state a binding lends
travel, wherever the state is shown. The law is the binding's: the view
declaring it need not show the state, and declaring it makes no source of a
field, arms no hearing of a model and opens no channel.

```text
  .motionLaw(m, for: binding)     Node.motionDeclarations: [MotionDeclarations.Declaration]
      key    what the binding lends: (the owner's storage, the part's PartIdentity or none)
      |
  the differ, describing the element     MotionDeclarations.declare(_:by:at:)  - gone with the element (retract)
  the walk done                          MotionDeclarations.settle()    - beside the channels' settling
      |
  a write, a move                        State.Storage.traveling(_:) -> (law, the lanes that land)
  a hand let go, a notch                 HostBoundary.restingLaw(of:lane:), asked per number
      a field's source     its own part's law, weighed with its whole state's
      a state of several   the law of each lane changed: the whole state's with that axis's;
                           an axis's own move, that axis alone - sent where it is going too
```

A lane goes by the one motion among the declarations on its whole state and on
its own field. Law B on `$table.zoom` alone is the zoom's and leaves the turn
to the application's; A on `$table` with B on `$table.zoom` disagree on the
zoom and nowhere else.

The laws are weighed once a render, after the whole walk, never as an
element declares or lets go: two places that switch together - a setting both
read - pass through no disagreement. A declaration whose state is gone weighs
nothing and is forgotten: the identity it was keyed by may come to be another
state's, and a tree no walk let go keeps its declarations. A law settled is
laid on nothing at once: a write crosses under the law settled as it crosses
(`CarriedImage.settleLaw`, as the host reads it) - one written before a render
that changed its law travels under the new one - and a command sent in the
turn the law changes keeps its own, its crossing closed with it (`CycleBoard.seal(_:)`). What moves
with no law handed to it - a hand let go still, a wheel's notch, a hand taken
away - asks the core for the law of the number it moves
(`HostBoundary.restingLaw`, through the host's `CoreLink`): the one views
declare for that number, its part's or its whole's, `.none` where they
disagree, else the application's - never the law of the command that last
reached the channel, and per number, so two axes of one state rest under their
own. Where no law stands the application's motion is the state's, and no law
is ever written into the state. A law declared beside an animator for the
same state disagrees with it: the animator idles, a movement is refused
`.conflictingDeclarations`, and it is said ([an engine that animates](#an-engine-that-animates)).

Declarations of one motion agree, however many places make them. Different
motions for one key are a disagreement:

```text
  as it arises    said once, naming every place; what travels of the state is put where it is
                  bound (State.Storage.lawsDisagree -> hostLand), so its movement ends .superseded
  a write         lands at once on the lanes that disagree
  a move          refused before anything is written, .notStarted(.conflictingDeclarations) -
                  with no motion and with a curve; `.none` alone goes through
  once it ends    the next destination travels under the law that remains
```

The image holds one law a write, and plain writes of one turn reach the host
as one change, so lanes written in one turn travel under one law, the last
laid; a frame apart, each travels under its own (`LaneLawTests`). One write
that moves lanes of different laws travels under the first, and that is said.
A command is a crossing of its own
([a command's own crossing](cycle.md#a-commands-own-crossing)): two movements
sent in one turn each travel under their own.

## The law on the image

```text
  kind 0  none (an eased law of no length)
  kind 1  inherited - the application's, resolved at each crossing
  kind 2  eased:  millis, curve (Easing's number)
  kind 3  spring: response millis, damping
  kind 4  custom  - an engine on this side animates the value
  kind 5  glide:  longest millis - on from the speed it was handed
```

Under `.custom` the host animates nothing: the crossing hands it `.none` and a
destination equal to wherever this side's engine last put the value, so the
host shows each frame as it comes, and the destination the author wrote -
which the engine reads, and the host never sees - sends the host nowhere.

## Who animates it

```text
  shown by a driven modifier, a two-way control or a scroller
      -> the HOST animates it and reports where it stands every frame
  an engine(animating:) mounted for it, alone
      -> an engine of the application says where it stands
  no consumer
      -> nothing animates it: a write is the whole of it
```

## Moving and waiting

`$x.motionChannel?.move(to:_:)` sends the value and returns its `MotionRun` at once.
It has two spellings, one with a motion and one without, and no optional
motion: `.none` written there is always the motion that does not move. A move
is a write of the destination: admitted as one (`Storage.admits`, state.md),
the state reads the target at once, its readers are built again and a kept
state keeps it (`Storage.moved(to:)`).

The waiter is booked with the renderer under a negative id from the counter
every awaited act draws from, and the id is written into the completion lane;
the host answers by that id when its run ends. The completion lane is forced
dirty, and the destination lanes are forced too where none of them changes, so
sending a value where it is already going is still a fresh movement with a
fresh waiter. Where some lanes change, only they are laid: the host sends those
lanes on as one run, and a lane the move leaves alone travels on as it was
(host/motion.md, a channel lane by lane). A given motion is that move's alone:
the next write that names none lays the state's law back with its destination.

A movement reaches its state's storage once. A field of a model is caught up
with its model each time it is reached; reached again between the destination
laid and the model told, it would be put back where the model still stands,
and the write that put it there would lay the state's law over the
movement's (`ObservedPartTests.testAMovementOfAModelsFieldKeepsItsOwnMotion`).

## A movement's result

Every movement ends once, and `MotionRun.result()` answers how:

```text
  .reached                                it stands at its destination: it
                                          traveled there, or was put there at
                                          once - there already, a motion that
                                          does not animate, less motion asked for
  .superseded                             a newer destination, a snap, the
                                          user's hand
  .stopped                                `stop()`
  .detached                               the last consumer left
  .notStarted(.noConsumer)                nothing consumes the state any more: a
                                          channel kept past its last consumer
                                          writes nothing
  .notStarted(.invalidDestination)        the state refuses it; nothing written
  .notStarted(.incompatibleAnimator)      an engine's state takes no motion
  .notStarted(.readOnlyConversion)        a conversion with no way back
```

The host says how a run ended as a `HostMotionResult` through
`HostBoundary.complete(_:as:)`, after it applied the run's last frame; the
core answers `.detached` itself as a channel closes, and every `.notStarted`
before anything is booked. An outcome crosses as its number
(`HostMotionResult.rawValue`), each one its own result; an answer no result answers to - a number nothing codes, or none - is
never a success: the movement ends `.detached`, and it is said. `.reached` is the boundary's word that the last
sample was applied, not a frame seen on the glass.

Each waiter waits under a number of its own. A task cancelled while it waits
stops waiting with `CancellationError` and leaves alone: the movement goes on
for every other waiter, and `stop()` is what ends it. Every resume is counted
as it is made and taken back as the waiter runs again
(`Renderer.resumesPending`), so a host waiting for the queue to go quiet never
waits on one already answered. A waiter the application's end takes hears
`.detached`.

## A change and what it started

`MotionRun` answers for one state's movement. A write often starts more
than one - a panel's opacity, its children's - and what an author waits for
is all of it. `Control.presentationChange(_:)` runs the
writes and answers a `PresentationChange`: what those writes start under the
view the handle is pinned on is what it watches.

```text
  presentationChange { … }   the handle is read first: on no view, or on several, it throws, the writes not run
                             the writes run, at once
                             two waiters are booked, and a record queued for the next render
  the next render            carries the record beside its patch (`HostRender.changes`):
                             where the handle's view stands, and the two waiters
  the host                   answers the first once the patch is applied   -> applied()
                             answers the second once every movement that patch started
                             under the handle's view has ended             -> settled()
```

The record names a place, and the host opens the change on the view standing
there *before* it applies the render's patch (`PresentationChanges.begin`):
the view the caller saw as it made the change. A view that same patch makes
at the place is another view, and the change is not its. A handler the render
runs saw the tree the render makes: a change it makes at a view the render
describes whole - a panel's own `.onCreated` - says so
(`HostPresentationChange.comesWithItsView`), and opens as that view is made. A view a
later walk of the same render puts at its place is another: the change keeps the element
it was made at (`Renderer.changesMadeAt`) and, where that one left before the host heard of
it, names no place, so it ends `.notPresented`. So the rule an act
is held to ([an act is for the view its caller saw](acts.md#an-act-is-for-the-view-its-caller-saw))
holds here by when each opens, with no generation carried.

The change asks for its render itself (`Renderer.setNeedsTurn`): a write no
view reads asks for none, and one a host carries crosses as lanes and not
as a patch, so the writes alone would leave the record waiting.

A state a host carries moves by its channel, which belongs to no one view.
So the change notes which such states its writes sent somewhere, and which numbers of
each - the board records them as the write lands (`CycleBoard.recording`), a change made
inside another's writes noting for both - and the record names them
(`HostPresentationChange.states`); the host knows which of them the handle's
view shows. A value a state had already sends nothing, but to an engine that animates it,
which is handed it anew. The states converted from those written are worked out before the
record is closed, so they are sent with them, and what was written before is worked out
before it is opened; a conversion's own arithmetic makes no change, as it sends no act. A
number sent on before that render - by a later write, a command, another change - is the
change's no more (`Renderer.changesHear`): the movement the host will start is another's,
and the change says so (`sentOn`), interrupted where its view shows that number. But a
conversion the render itself builds anew - its arithmetic holds a value a body read - sends
its state where the new arithmetic puts it, and that is every change's the render carries,
as a property it moves is. As the record leaves, it names the lanes the host has yet to read,
each by the crossing that carries what was written last (`HostSentState.crossings`) - sent so, or by a
change a handler of the render made - for the host to take the run that crossing brings, or to
hear that they landed at once: an earlier command of the same handler crosses before it, and
is another's. What a handler found by the render's
walk sends on is that handler's, converted or not. A
write refused on the way back through a conversion is taken off the record with what it
tried (`stager`).

```text
  applied()   true                a host took the writes
              false               nothing shows the handle's view; the writes stand
  settled()   .settled            every movement rested where the change sent it - or it started none
              .interrupted        at least one did not
              .notPresented       nothing shows the handle's view
```

The two answers are `Reply`s to booked waiters, as a movement's end is
(`HostBoundary.answer(_:applied:)`, `answer(_:settled:)`); a host that went
answers neither, so an application that ends ends every change it made
(`Renderer.endChanges`), and they end `false` and `.notPresented`. A waiting task that is
cancelled hears its own cancellation; the change, and what it watches, go
on (`AwaitedEnd`, which a `MotionRun` waits by too).

The record is no field of a patch, as
[the id a view returns as](identity-and-diffing.md#an-identity-that-comes-back)
is none: a patch is copied at every level a host's mount goes down.

The trap is reading the change as an owner of the movements. It stops
nothing and prolongs nothing: a later write that sends a view elsewhere ends
the change `.interrupted`, and the movement that write
started belongs to no earlier change.

## Stopping

A stop ends a movement where the state's views last stood, and the state
takes that value before anything is told to stop:

```text
  the numbers that move          value differs from destination, or a speed is left
      none                    -> nothing is written: a state at rest is left alone
  the state as it would stand    those numbers bound for where they stand, still
      it refuses that value   -> thrown, and the movement goes on
      derived, no way back    -> thrown, and the movement goes on
      derived, a way back     -> its sources take what the value makes of them
  laid                           value, destination and speed of those numbers, and the
                                 stop counter - the lanes named are the ones that stop
```

The host puts the named lanes where the state took them and answers their
waiter `.stopped` ([a stop](../host/motion.md#a-stop)); a number that was not
moving is not named, so its lane, a hand on it and a run beside it are left
as they are. A model may take another value than it was handed - a setter
that keeps tenths: the movement ends on what the model holds, its setter run
once. A stop through a channel throws what the state refuses
(`.notPerformed`). The color pair the state
kept is let go: the value stands at a color between two, which no pair names.
A state with no channel is unaffected.

A state an engine animates is one movement, the engine's: a number of it that
moves stops it whole. A number at rest stops nothing while another moves;
the whole state at rest writes nothing - a movement the engine left open there,
its value put at the destination and never finished, hears `.stopped`, the
engine idles, and a put waiting for its frame is left to it. The value the engine showed is the state's first, so one
it refuses throws as above; taken, the waiters hear `.stopped`, the state is
put where it stood - value, destination and speed still, offered as its
sample, so an engine sampling the state reads the stop - and the engine idles
until the state is written again, as after a `.none` move
([an engine that animates](#an-engine-that-animates)).

## Writing a group of lanes

Each write lays its own groups of lanes (`ChannelLaneGroup`: the value's, the
destination's, the speed's, the law's, the waiter's, the stops') and leaves
every other lane as it lies, bit for bit. A value read back through its type is not always the lanes
it came from - a color is eight bits a channel, and the host reports the
frames between them - so a stop or a move laying every lane again would
say the value and its speed moved, and the host would start over from them
(`AnimatedStateTests.testAChannelWriteLaysOnlyItsGroupOfLanes`).

Only a write of the destination is a write of the state: it alone moves the
image's stamp, which an engine following the state compares, and the
destination's revision, which a conversion compares.

## An engine that animates

A state is animated by the engine mounted for it with `engine(animating:)`,
while that view stands. The engine is a declaration of what moves the state,
weighed with the laws views declare for it (`MotionDeclarations`) once a render's
whole pass is done: one animator alone animates it; two, or an animator
beside any `.motionLaw(_:for:)` of the state or of a part of it, disagree as
two laws do - none animates, writes land at once, a movement is refused
`.conflictingDeclarations`, every place is said. A view replaced by another in one
render hands the state over with no disagreement between; the new animator is
another engine, so the movements handed to the one before end `.detached` and
the state goes on to the same destination under the new one. The state keeps an
`AnimatingEngine`: which engine the declarations settled on, the call under
way, and the movements handed to it.

```text
  who animates         settled with the laws, after the pass; an engine not
                       settled on stands idle
  coming               the animator goes on from where the host shows the
                       value, as fast as it goes there; its law crossing, the
                       host asks the core (`HostBoundary.engineAnimates`) and
                       ends `.superseded` what it animated, even while the
                       animator only waits, and takes every number a hand
                       holds: no hand moves a state an engine animates
                       ([host/interaction.md](../host/interaction.md#a-state-an-engine-animates));
                       the arrival writes nothing
  leaving              its movements end `.detached`; whoever still shows the
                       state stands at its destination, and the next one
                       travels under the state's law
  a disagreement       arising, it ends the animator's movements
                       `.superseded` and puts the state at its destination
  one view, two laws   the law written last for a binding takes the place of
                       the one before it; animators are never one
  a whole state        an engine animates a whole state of its own
                       destinations: one given a part, or a conversion's
                       result, is said and stands idle
  a token a call       `EngineMotion` is good for the call it is handed to;
                       kept, it writes nothing
  update               lays where the value stands and its speed (a speed),
                       and offers them as the frame's sample; no destination
  finish               lays the value on its destination, still, and ends the
                       movements handed over `.reached`; the call is
                       over - an update after it in that call writes nothing and is said; one
                       from a motion kept past its call is silent
  .wait                waits for the next destination; it is no arrival
  asked                how many destinations it was handed, and how the last
                       one's movement ended, nil under way
                       (`HostBoundary.engineMovement`): what a change waits by
  less motion          the value is landed for the engine and the author's
                       arithmetic is not run: `.reached`
```

`move(to:)` on such a state writes the destination and books the movement
with the state's `AnimatingEngine`. A newer destination ends it `.superseded`, a stop `.stopped`,
the animator or the last consumer leaving `.detached`. A finished movement is
answered by the host once it has shown the frame: the cycle hands the ids over
in `HostCycleResult.finished`. A `.none` move is booked with the `AnimatingEngine` and answered
the same way, so a newer destination before that frame - a second put in the
turn - takes it back from the list and ends it `.superseded`, and the last
receiver leaving ends it `.detached`, while the answer still waits on the
board. Once the cycle has handed it to the host, a render before the frame is
shown no longer takes it back.

Animators run before every other engine of a cycle, each on what the frame
before left, and the samples they offer are published together once they have
all run ([engine order](cycle.md#engine-order)): no animator reads another's
half-made frame.

## What a run reads

A custom layout's run reads two things of the channel its parameters travel
on (`ChannelBinding.swift`, which nothing outside the library reaches): where
the host's channel shows them (`shown`) - the lanes' own value, under the
hand where a hand holds them - and where they are going (`going`), the
state's own. It writes neither: the hand's hold and its letting go are the
host's, said as the channel's reports
([a lane a hand holds](../host/motion.md#a-lane-a-hand-holds)).

## Readings

A reading is taken at a rate its author chooses:
`.samples(\.opacity, into: $shown, .every(.milliseconds(100)))` delivers at
most ten times a second, and the body reads that state under the ordinary
rules. The window belongs to the reading, not the property: one view's opacity
read twice at two rates is two readings, taken in the order asked
(`ReadingBooking`).

```text
  a value told changes  due(at: frame):  now        -> take it, the window starts here
                                         waitUntil  -> book it with the board for the
                                                       window's end
                                         waiting    -> one is booked and covers this
```

A reading is of what the host shows: a value told is noted
(`CycleBoard.sampled`), and taken once the host says the frame showing it is
shown (`CycleBoard.applied(at:)`, the host's `HostBoundary.frameApplied(at:)`) -
never ahead of the view it reads.

Time is the display's: a reading is taken at the shown frame's time, and one
booked is taken by the first frame shown at or past its time
(`CycleBoard.book`), so the last frame of an animation arrives. A booked
reading keeps no cycle awake: `applied` answers the earliest time one waits
for, and the host owes one frame then and none meanwhile
([a wake at a time](../host/runtime.md#a-wake-at-a-time)). With no value to
deliver nothing is booked. Nothing here sleeps.

The window has to survive the render the reading's own write asks for. That
render walks the very view that asked for the reading; made afresh there, the
window would start over. So the standing reading is handed the new render's
closure and kept ([a reading of what a view shows](#a-reading-of-what-a-view-shows));
a changed rate is a new reading.

A reading reads a view. Where no view's property carries a value on its way,
an engine reads it: `.engine(sampling: $x)` is handed the channel's sample on
each frame and writes a state of its own ([an engine's samples](#an-engines-samples)).

## A reading of what a view shows

`.samples(\.value) { … }` and `.samples(\.width, into: $shown)` read one
property of one view as the host shows it - a state's value on its way, a
described change as it travels, what a native control holds within its own
limits. The key is a key of `SampleKeys`, the catalog of one view type's
keys, and it reads back what the property holds into the value's own type
(`SampleKey.reading`). A key is made of any member; the catalog names the
requests of how a view looks or stands, the values a state bound to a
control moves, and a view's two rectangles - `\.layoutFrame` and
`\.presentationFrame`
([a frame read by key](../host/runtime.md#a-frame-read-by-key)).

```text
  .samples(key, cadence) { … }           a ShownReadingDeclaration on the node: the property, the
                                         cadence, what one delivery does
      |  the differ: one ShownReading a declaration, held by the element (RenderedNode.shown);
      |  the standing one is kept where the same property is read at the same rate in the
      |  same place into the same receiver - its window, and what it last delivered
      v
  HostRender.shownReadings               every (place, property) read, the whole set, in the
                                         tree's order, said where it changed - a place too,
                                         as a scope moves a view, and the order, as readers
                                         exchange theirs - and by every complete message
      |
      |  the host, once a frame is shown or a render applied: HostBoundary.shown(value,
      |  of: property, at: place) for each value that is not what it last told
      v
  ShownReading.tell                      noted with the board (CycleBoard.sampled), taken at
                                         applied(at:) by its window - now, or booked
```

The reading is no part of the element's patch and no member of a contract: it
crosses as a list on the render, so a view that is read costs its patch
nothing and a view that is not costs a frame nothing. It is not a state
driving the property either - nothing of it stands in `driven`.

Why the host tells at all: the core hears a state's lanes every frame, but
not a described property on its way under a motion, and not what a native
control makes of a value: a scroller sent past its reach
stands at its end, and the reading says the end while the state keeps where
it was sent.

A value told is delivered where it is not the value delivered last, by the
reading's own window ([readings](#readings)); the closure a render hands in
replaces the one before it, and the window stands.

One `ShownReading` is one observation: a property, a rate, and where it is
read into.

```text
  the same property, rate and        the standing observation: its window and what it last
  receiver, in the same place        delivered are kept
  another state named by `into:`,    a new observation, which begins with what the one before it
  another rate, another part         was told - the view shows what it showed, so the host says
                                     nothing again - taken with the next frame shown, at rest too
  the reading written no more,       the observation has ended (`end()`): what waited for its
  its view gone                      frame or its window is delivered to nobody
  the view shows nothing of the      told as `.nothing`: what waited is let go, nothing is
  property (a width left to the      delivered and no window begins; a state read into keeps its
  layout)                            last reading
```

A closure is the receiver its place in the view says; a state read into is
the receiver its field says (`FieldIdentity`), so a state that comes to hold
another model is another receiver.

A frame's key reads a part of what its property holds (`FramePart`): the
rectangle in one space's coordinates - the parent's, `\.layoutFrame[in: .global]`
the window's - or one number of it, `\.layoutFrame.width`. The host is named the
property and tells its eight numbers whole, every space in one report; the
reading keeps the whole it was told, so the observation after it is handed all
of it, and compares and remembers its part. A delivery comes as the part
changes: a view moved aside, as wide as it was, delivers no width and books no
wake, and a scroll that moves the window's corner alone delivers nothing to a
reading in the parent's space.

## Conversions

`$volume.convert { $0 * 100 }` is a second state whose destination is worked
out from the first's destination. It is a state of its own identity: shown by a
host it has its own channel and travels under the law declared for its own
binding - `.motionLaw(_:for:)` on the derived binding, the application's
unless said - whatever its sources travel under, and showing
it opens no channel for a source. It never reads where a source stands on a
frame, a source's speed or a source's motion.

What it does not promise is `result.value(t) == f(source.value(t))`. A value
that must follow the presentation frame by frame is an engine sampling the
channels, or a layout's own arithmetic.

```text
  derived state   known to the first source's storage under a key spelled
                  nowhere (DerivationKey): where the element being built
                  stands - the keys from the root down to it - and the call's
                  file, line and column (PathNumber), the identities of the
                  ForEach rows it stands in, and which time that line ran in
                  the build; held by that element as it holds its readings: one
                  state per use across renders, each row of a ForEach its own,
                  a helper called twice two; an element that leaves takes its
                  own; made with no element being built, the source holds it,
                  worked out at once
  sources         each the storage its binding was made from, held, asked for
                  the one it stands for - itself, or the one it was given up for
                  at an adoption while that stands (state.md, storage and box)
```

Handing a conversion on reads nothing. A body that reads one reads its sources:
the value is brought up to the writes made so far on the read
(`Conversion.refresh`), with no render forced and no channel opened, and the
body becomes every source's reader.

The arithmetic is synchronous and has no effect. While one runs
(`ConversionScope`), a state written and an act sent are refused and
said; a state read that is not a source is said, since the result will not
follow it.

No ring of references closes. The derived state is kept on the first source,
strongly where no element was being built, and its conversion's arithmetic
holds the sources; so the derived state knows its conversion weakly. What owns
a conversion is the element wearing its result and the binding made for it.

## The graph of destinations

The conversions whose results live elements wear form a graph
(`ConversionGraph`, the board's). An element wears a result by a property
that shows it, and by an engine that consumes its channel - one sampling it
with no view showing it would otherwise be handed its first destination for
ever (`EngineSamplingTests`). The consumer keeps the conversion
(`ConsumedChannel`): made where the engine is declared,
`.engine(sampling: $x.convert { … })`, its result has no other holder, and
the storage knows it weakly. An engine following or tracking a result wears
it the same way (`EngineDeclaration.converting`): with no view showing it,
its destination would never be worked out again, and the engine never woken
by its change. A conversion is stale when a source's
destination revision moved since it was worked out
(`AnyStateStorage.targetRevision`: the image's count of changed destination
lanes, or every write where the value cannot be compared).

```text
  settled      before a patch is prepared, and twice in a cycle: after the
               writes are latched and after the engines ran
  order        a conversion after every one it is worked out from; the rest in
               the order declared
  one pass     each stale conversion once: an upstream result published makes
               the next stale within the pass, so two branches of one source
               meet at their common result once, both moved
  equal        a result equal to the last is nothing: no revision, no movement
               begun again
  published    a destination alone (`Storage.publish`): the result's standing
               value and speed are its channel's
```

A declaration that would close a ring - a source worked out from the very
result - is refused, said once, and the declaration before stands. No fixed
point is sought.

## A chain of conversions

A conversion of a conversion - `$volume.convert { $0 * 100 }.convert { "\(Int($0))%" }`
- is worked out from the first sources. Each conversion holds the ones its
sources are the results of (`upstream`), since the middle of a chain has no
binding of its own once the expression writing it ends; the element wearing
the last wears every link, so a write to the first source goes through the
chain in one pass. A body reading the last reads every link's sources.

## The way back

`back:` says what a derived value goes back to, in each source's own type. It
runs for a write into the result and for nothing else: the user's report on a
control, their choice among the values it offers, or the program's write to the
derived binding. A frame of animation,
a measured frame, a result published from its sources and a patch applied
again never run it. Who made a report is said, not worked out:
`HostBoundary.report` carries a `WriteOrigin`.

`Conversion.writeBack(_:origin:)` is one transaction, whole or not at all:

```text
  gathered     a destination for every source, up the whole chain; a link with
               no way back makes the result read-only
  merged       one state met twice takes one value: equal proposals are one,
               others a conflict
  asked        each state's own refusal, as things stand; then every source
               staged silently and each asked again with all the others
               standing
  canonical    the chain worked out over the staged sources; a program's value
               must be exactly that - `forward(back(value)) == value`
  taken back   everything staged, whatever the answer
  committed    every source written together: where the user moved it, at once
               and still; where they chose it, or the program wrote it, a
               destination under its own motion; then the chain worked out for
               good
```

A source that is one part of a state hands its destination to the part's
owner (`PartCandidate`): the parts of one owner are laid into one record, each
over the one before, and every part read again - a record that cannot hold
them all together is the conflict above. That record is what is asked, staged
and committed, once, whatever the owner's type; the parts' sources are staged
beside it and follow its commit. No part is asked on its own: its word is its
owner's on the record with that part alone replaced, a record half written,
which may be refused where the whole is taken - a span moved from `0...1` to
`2...5` passes `2...1` (`PartRecordTests`). A part that is a property of an object has
no record to be laid in: asking would write the object. The user's value whose
way back ends at that one property has nothing beside it to be asked with, so
it goes through the property's setter as a control's own report does - a
picker of a model's `Date` - and any other way back into an object is refused
before anything is asked or written.

A refusal leaves nothing written and wakes nobody: staging restores each
state's value, what the host carries of it and what waited to be published,
and every count (`Storage.stager`). A refusal that reads the other states
anywhere but their storages reads what the same write proposes for them
(`BackProposalScope`): a window's value does.

After the user's report the control stands at what its sources make of it
(`Conversion.land`): the round trip's value where the way back is no exact
inverse, the value before where the report was refused or the result is
read-only, whether or not the sources say anything now. Each state's image
counts the values it refused (`CarriedImage.refusals`): the host layer raises
the event of a report its own state took, and of no other. A program's write to a read-only result is refused and said, and
`move` answers `.notStarted(.readOnlyConversion)`. A `move` of a result with a way
back is the transaction first, then one movement of the result's own channel
under the motion given.

A field of a result - `$converted.x` - is written as the result with that
field replaced, sent back whole. The result is worked out of its sources as
they stand first (`LentPart.write`): laid in the result as it was last read,
the write would send back what a source no longer holds.

A conversion keeps its sources' reach and nothing of the binding it was made
of. A field's is the owner's reach and the road (`LentPart.sourceReach`): the
binding's box is handed another state at an adoption, and a conversion
keeping it would keep that state past its view.

## A conversion declared again

A conversion is one object across renders, and each render declares it again:
its sources, its arithmetic and its way back are the new declaration's alone;
its law is declared for its binding, apart. A body that wrote `back:` before and does not now leaves
no way back, and a report made while there was none goes back to nobody,
then or later (`Conversion.declareAgain`, `declareBack`).

## Many sources

`.multi($a, $b).convert { a, b in … }` is the same machinery over two or more
states. `.multi` is a static member of `Binding`, so the leading dot resolves
against the type the control takes. It is one declaration: two named sources
and a pack of the rest, which the sources' type keeps as a tuple of its own -
`(A, B, (repeat each More))` - so an empty rest is `()`, a type the call infers,
and two sources compile as ten do; a pack alone would take `.multi()` and
`.multi($a)`, and a flat `(A, B, repeat each More)` leaves an empty tail
uninferred. The sources are read off their storage, not through their bindings,
so the line that wrote the conversion does not become a reader of every
source. Two states take a way back as one does, the way back answering both,
each in its own type.

## Motion laws

`MotionLawArithmetic` gives where an animation stands at a time since it began. Every
runtime animates with these numbers by calling it, and `MotionLawArithmeticTests` holds
every animation of its table to where it starts and where it lands.

```text
  closed form in the elapsed time   nothing is integrated frame by frame, so a
                                    run of frames gives the same numbers at any
                                    frame rate, a hand-wound clock reproduces
                                    them, and a suspended application slews to
                                    the end rather than resuming mid-air
  velocity                          the law's own derivative, never a difference
                                    of two samples; a new animation starts from
                                    the speed the old one reached, so a new
                                    destination bends the value
  eased, from standstill            the curve itself
  eased, already moving             the curve bent by p(1 - p)²: it sets out at
                                    the speed it had and lands where the curve
                                    does - at the curve's own starting speed the
                                    curve itself, overshoot and all
  spring                            about the distance left, so the three
                                    damping cases are the textbook ones; an
                                    overdamped one's rates written so no
                                    damping a motion admits overflows or
                                    cancels them away
  no number                         a sample past what a double holds - its
                                    speed told back per second included -
                                    lands, for every animator alike
  still                             0.001 in the value's units, and 1 a second
                                    for a speed: below any display's resolution
                                    for a color channel (0 to 1) or a point
  longest                           a spring is over after 10 s, so no animation
                                    holds a display clock awake for ever
```

Time is in milliseconds, the unit a `MotionLaw` keeps its length in, and a speed
is per second everywhere - told to the law, answered by it, carried by an
animation and reported by a sample - the law alone working in milliseconds
inside, so no animator converts. The slope of an eased curve is a central
difference on the curve, a function of progress alone, so it answers the same
number in every run.
