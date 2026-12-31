# The runtime

A runtime is the part of a host that turns the core's patches and cycles into
native views, and turns what the user does back into state. Every runtime has
the same elements, one job each, named alike in every language. The
toolkit-neutral elements are the host layer, `lib/StateUI/StateUI.Host` - the module
`StateUIHost`, which reaches the core through `@_spi(Host)` - and every host,
Swift in the application's process, uses them as they are. Its folders are
its parts; [the host layer](../../internals/host-layer.md) maps them.

## The layers

```text
  application              views, @State, handlers, engines
       |
       v
  StateUI core             state, keys, diffing, timing laws        lib/StateUI/Core/Sources
       |                   HostRender / HostPatch (typed)
       v
  host layer               CoreLink        PatchIntake
  StateUIHost             MountedTree     MountedElement
  lib/StateUI/StateUI.Host         Animator        StateChannels
                           DescribedMotions TravelingLayouts
                           DisplayCycle    ProgramWrite
                           Pump            HandlerDispatch
       |
       v
  toolkit half             frame signal, each element's native half,
  one package per host     realizations, layout views, scrolling, gestures,
  (lib/StateUI/StateUI.AppKit,     focus, accessibility, windows and menus
  lib/StateUI/StateUI.UIKit,
  lib/StateUI/StateUI.Android,
  lib/StateUI/StateUI.WinUI,
  lib/StateUI/StateUI.GTK,
  lib/StateUI/StateUI.Web)
       |
       v
  native views
```

A host takes the typed patch. A native host links the core's dynamic library,
so one process holds one copy of StateUI's types; WebAssembly links no library
dynamically, so a Web build is one module holding the application, StateUI
and its host.

## The parts

Every element serves one part of the core's model: one `@State`, two reactive
paths, the channel's animations and the frame they run on.

| Part | What it is | Elements | Home |
| --- | --- | --- | --- |
| S | one `@State` is one state channel, shared by every control bound to it | `StateChannels` | host layer |
| D | reactive path 1: a body rebuilds, is diffed, arrives as a patch | `PatchIntake`, `MountedTree`, `MountedElement`, `DescribedMotions`, `TravelingLayouts` | host layer |
| | | `HandlerDispatch` | host layer |
| | | each element's native half (`NativeElement`), one realization per control family | toolkit half |
| C | reactive path 2: a value reaches a native control with no rebuild, and the user's change comes back | `ProgramWrite` | host layer |
| | | a user's change carried onto its state and its event (`MountedElement.reportUserChange`), a scroller's move (`reportScrolled`) | host layer |
| | | the native callback that hears the user | toolkit half |
| A | a channel's animations, run by the host | `Animator`, `Animation`, `AnimationTarget`; the laws are `MotionLawArithmetic` in the core | host layer |
| E | the frame engines and animations run on | `DisplayCycle`; the `FrameClock` protocol | host layer |
| | | the frame signal: the toolkit's display link | toolkit half |
| P | presenting what D describes, reporting the user into C | the layout arithmetic: `StackArithmetic`, `GridArithmetic`, `ZStackArithmetic`, `SingleChildArithmetic`, `ScrollArithmetic`, `MeasurementCache` | host layer |
| | | the layout views, scrolling, gestures, drawing, focus, accessibility, windows, menus | toolkit half |
| B | transport and process | `CoreLink`; `Registry` is the core's | host layer |
| | | `Pump`, the act performer (`HostActPerformer`); `HostRuntime` wires every part above | host layer |
| | | the doorbell's post, the acts' toolkit part (`ActToolkit`) | toolkit half |

## One frame

The frame clock ticks only while something holds it. Each tick runs one
display cycle, in this order, in every runtime, at one instant: the clock's
as the tick began, which stands through the last round and the presentation
even where rendering takes longer than the interval between ticks.

```text
  1  Hear input. Scrollers report their moves, the hand reports its paced
     input, and their handlers run. The states take the user's values.
  2  Advance the animations (`Animator.advance(to:)`): `StateChannels`,
     `DescribedMotions` and `TravelingLayouts` follow them, and each channel
     reports its sample to the core.
  3  Run the engines and settle their writes. Apply a pending render, then
     run the round it asks for. Keep the resulting states, properties,
     stirred layout slots and finished movements together.
  4  Place the current tree and step its bodies. Present the accumulated
     changes in one walk (`DisplayCycle.show`): each element's native setters
     once, deepest first, each changed parent arranged once, after its
     children. Deliver the readings, answer finished movements and perform
     the acts waiting for the changed interface.
  5  Count one displayed frame for pending changes and shared transitions.
     Keep the clock held while work remains.
```

A scroll-stop handler can read the move it just heard. A reading of a
control the user has already moved is an input too. The render waits until
the engines have run, so an `onChanged` handler reads what the engines made
of this frame's offset even when a press lights on the same frame. A view
mounted by that render can contribute another engine's result to the same
presentation. A tick delivered during input joins the outer frame
(`ScrolledFrameCycleTests`).

The render and its round can each attach channels or change a property. The
host collects their outputs before it asks the layouts for their final places.
A toolkit layout pass inside the render or the presentation can report a
new rectangle immediately. Its reading reaches the application after the walk.
If presenting the tree itself asks for a render, the runtime processes that
render at the frame's instant. Its channel and layout changes belong to the
next presentation and hold the clock until then. Between display frames a
drain works out and shows its changes in the same call, and so does an act:
it waits for no tick, so what a frame left for its next presentation is
shown with the act's own turn - a window no display ticks for answers its
acts all the same (`ScrolledFrameCycleTests`).

A number the core puts somewhere at once while it goes where it was going -
`snap` to its own destination, as its movement sets out from rest - changes
neither destination nor speed: the channel says where it stands all the same
(`StateChannel.take`), or the core's sample would stay at the place before.

## A frame settles

Step 3 is a cycle and the rounds that settle it (`DisplayCycle.work`). The
channels are handed what the cycle published and tell the core at once what
they answered - a state landed, a destination taken. Where that stirs an
engine, or an engine follows what a later one wrote, the core has a reason
for another run; the host layer asks for it there, as a settling round
([a frame settles](../core/cycle.md#a-frame-settles)), and again until
nothing asks:

```text
  cycle -> the channels take its changes -> their answers reach the core
     ^                                              |
     |           a round, at the frame's instant    v
     +---------- while the core has a reason, eight rounds at most
  then, once: the layouts the rounds stirred are asked, their bodies step, the frame
  is presented, the readings are told, the finished movements answered
```

Nothing but the cycle, the channels' taking and their answers repeats: no
animation is advanced in a round, and the frame is presented once, with what
every round wrote. So an engine sampling what another wrote is handed it on
the same frame, a layout following an engine's result is asked on that frame
whichever was declared first, and no reason is left for a turn - which would
advance the animations at its own time and work a frame out between two of
the display's (`FrameOrderCycleTests`, `ProgramFollowsEngineTests`).

A frame takes eight rounds at most, a number of the host layer's own and no
setting. Past them the frame ends and the rest of the work is carried over to
the next cycle, which is said once. Reaching the bound is no proof of a loop:
a sequence two engines step through on purpose reaches it too, and goes on.

Where a toolkit gives frames one window at a time - AppKit's display link,
GTK's frame clock - the clock takes them from a window the screen shows
(`SessionPhases.framesWindow`): the one the user is in - or was in last,
while the application is behind another - else the first that stands on the
screen, else the first; so the frames do not move from window to window as
the user goes to another application and back. A window minimized, or
hidden by its scene, draws nothing, and its frames stop; held there, every
other window's motion would stand still. The host follows the rule after
every render of its windows and every state its windows tell.

Step 4 visits the elements that present a state the cycle moved or hold a
property an animation moved - found by their state's number and their mount,
not by a walk - and the parents their moves ask to arrange, up through
elements with no view of their own; a parent whose child's `zIndex` moved
draws its children in order again. A frame costs what it touches, however
large the tree: a walk of every element on every frame, a layered one's
children compared each time, would be most of a frame's work, more than a
tablet's browser keeps up with.

The cycle's time never runs back. The display stamps each frame with the time
of its last refresh, and a turn between frames - a report, a handler, the
environment - drains on the runtime's own time, which is later. A frame
stamped before the last drain runs at that drain's time instead: an animation
advanced by the drain would otherwise step back on the frame after it, and
forward again on the next.

In step 4 a host only presents each element's moved values; what they ask
of the elements around it is decided once, for every host
(`MountedElement.presentFrame`): the element presents itself again; its
parent arranges again where a value that places it moved, or where it shows
no view of its own and is drawn by its parent's; and the window's chrome is
composed again where it shows what moved (`WindowChrome.follows`): a window's
frame, an arrangement's bar colors, and a page's title, bar, way back and
back button's words said from a state, which no render follows.

## A wake at a time

A reading is of what the host shows, so it is taken once the frame is shown:
step 2 tells the core where each channel stands, and step 4, the elements
presented, tells it the frame is shown (`CoreLink.frameApplied(at:)`). The
core takes the readings of every sample that changed, then the waiters of the
animations that ended are answered, and the changes that are over with them
(`PresentationChanges.answer`) - whoever awaited a movement or a change finds its last
reading taken. The core is told only where it says a sample changed that a
reading waits for (`CoreLink.readingsWait` - a host's channel told of it, or
an engine of the application made it in the cycle itself), or while a reading
waits for its window's end: a frame nothing reads costs no more than the
question.

A reading held back by its cadence holds no frames. `frameApplied` answers the
earliest time such a reading waits for; when nothing else holds the clock the
cycle lets it go and arms one deadline for that time (`FrameWake`: a task
of the UI thread that sleeps to it), cancelled as soon as frames run again or
nothing waits. At the deadline the clock is held for one frame, which shows
nothing new and takes the reading; the clock is let go again in its step 5.

```text
  a reading every 10 s, a movement of 32 ms
      frame 0..2    the movement; its readings fall inside the window: booked for t0 + 10 s
      frame 3       nothing moves: the clock is let go, the deadline armed for t0 + 10 s
      ...           no frame
      t0 + 10 s     the deadline holds the clock: one frame, the last value read, let go
```

## What a view shows, read

The core's render names every property of a view the application reads as
the host shows it (`HostRender.shownReadings`); the tree keeps them, with what it last
told of each (`ShownReads`). Once a frame is presented, and once a render is
applied, each is asked what its view shows, and the core is told what is not
what it was told last (`CoreLink.shown`) - before it is told the frame is
shown, so the readings are taken with that frame.

What a view shows of a property is one answer on every host
(`MountedElement.shownValue`), the first that says:

```text
  the native half's own word      NativeElement.standingValue: a scroller's offset within its
                                  reach, a slider's value, a view's opacity
  a movement of the property      where the described motion has got it to
  the state's value, the          MountedElement.resolvedValue: the lane a state shows it on,
  description                     else what the description says
```

A view that shows nothing of the property - none says - is told as showing
nothing (`.nothing`), once, as a value is: what the core kept waiting for its
window is then let go. A view that is the application's no more is asked
nothing. With nothing read the frame asks no view anything.

A value the user sets on a control no state carries - a slider written
`Slider(0.4)` - is the control's own: nothing is reported and no frame comes
to say it. Where that property is read, the readings are told as the user's
change is carried (`MountedElement.carry`), and a turn works out what a reading
changed. A scroller the user moves tells its readings as the move is said
(`reportScrolled`), inside the frame's transaction: a rest said after the move
on the same frame is heard with the last offset read.

Such a reading is an input of its turn. The toolkit shows the value already,
so nothing waits for a frame: the reading is told as the hand is heard, a
state it writes runs the engine following it in the same turn, the engine's
result is presented, and the reading of that result comes last - on every
host alike, whatever turns its loop (`FrameOrderCycleTests`). A reading of
what a frame presents is told after the frame's engines and its presentation;
no reading is told before what it reads is shown.

## A frame read by key

A view's two rectangles are properties it shows like any other:
`.samples(\.layoutFrame…)` and `.samples(\.presentationFrame…)` name them in
the render's reads, and one answer serves them on every host
(`MountedElement.shownFrame`): the rectangle worked out of what the view's
host last said of where it stands, by the arithmetic a frame report goes
through ([two rectangles](#two-rectangles)) - where its layout puts it, or the
rectangle around what is presented of it now. A transform a frame presents is
in the reading that frame hands over; a place the toolkit lays out is in it
once the host has said so.

```text
  a render names the read          ShownReads.set: the element's ViewFrameReads;
      |                            NativeElement.viewFrameReadersChanged() - its host
      v                            follows the view
  the host says where it stands    MountedElement.reportFrame keeps the numbers, and where the
      |                            layout puts it then (StandingFrame); the reader is told
      |                            nothing yet
      v
  the frame is shown               DisplayCycle.present -> tellReadings
  or the layout pass ends          FrameFollowers.reportLaidOut -> tellReadings, in its transaction
      |
      v
  ShownReads.tell                  shownValue(.layoutFrame | .presentationFrame), told to the
                                   core where it is not what it was told last
```

No patch says a reading began or ended, so the tree tells the element's native
half (`viewFrameReadersChanged`), which follows its view as it does once a patch
is in. With no reader left the numbers are kept no more: a reading that begins
later is handed where the view stands then, never where it stood. The
toolkit's layout pass ends with the readings told, in the transaction its
reports are said in and with no frame of the display: what the pass laid out
is what is drawn, and the turn that ends the transaction renders what a
reading changed. A reading that waits for its window's end is given its one
wake by the frame the pass asked for.

A key of one number of a frame, `\.layoutFrame.width`, is the same read: the
core delivers it as that number changes
([a reading of what a view shows](../core/channels.md#a-reading-of-what-a-view-shows)).

## One turn

The UI thread takes a turn whenever the core has work: a job on `MainActor`, a
cycle, a render or an act. On Apple it is taken after each pass of the main run
loop; on the Web as each call from the page ends, and the page is asked to call
again when work is left (`CoreLink.nextWake`); elsewhere the doorbell posts it.
The turn always runs in the same order.

```text
  Apple: the main run     the Web: a call      elsewhere: the doorbell posts
  loop's pass ends        from the page ends   one turn to the UI thread
    |                       |                    |
    v                       v                    v
  pump:  run the jobs  ->  an asked cycle  ->  render  ->  its cycle  ->  acts
                                                  |
                                                  v
                          PatchIntake.take(_:generation:apply:)
                            ProgramWrite marks the writes, handlers wait
                            the mounted tree applies the patch
                            a drift: refused, and render(baseline: 0) once
                            the generation is claimed only when it went in whole
```

The acts come last. During a display frame they wait for its presentation, so
an act lands on the interface its handler just changed.

The cycle a render asks for runs in the same turn, once, before anything is
drawn: a custom layout's run of the views the render put in stands with them.
Left to the next frame, the toolkit would draw the new views by a run worked
out for the old - each placed by position, so a view put in at the front
would stand where the one now after it is, and the last in no place at all,
drawn by its own values. A cycle it wakes in turn waits for the frame, so a turn ends.

`Pump` is that turn, once for every runtime. A toolkit gives the runtime one
`RuntimeToolkit`: what a render changed around the tree - the windows, their
pages, their chrome - what a frame's walk moved of the chrome, and the
performer of an act; the rest of a turn and a frame is the runtime's. A turn asked for while one
runs runs when it ends; the handlers a render created run and the turn goes
round again; the handlers waiting in `HandlerDispatch` run, a phase rendered
before what comes after it, and the turn goes round again; only then the acts.

## A presentation that ends

A runtime may end while its application goes on: Android makes an activity again and gives it
a runtime of its own, and any host may be started once more. What the runtime before
presented is over then (`HostRuntime.endPresentation`), and nothing of it will come to rest:

- what waited for its next frame is said and performed first, as that frame would: the
  movements an author's animator finished answer `.reached`, which the core has already let go
  of, then the acts run on what still stands, or fail where the toolkit has let go already
  (`HostRuntime.perform`);
- every presentation change it carried is answered - one already over as it ended, any other
  interrupted ([a change and what it started](motion.md#a-change-and-what-it-started));
- every movement of its state channels that somebody awaits ends `.detached`: the next runtime
  opens channels of its own, which know nothing of these runs, and the core counts the same
  consumers, so it would answer nobody;
- its tree leaves, and it lets the frame clock go for good (`DisplayCycle.end`), with the time a
  reading waited for.

The trap is leaving the tree alone: the last movement of a change then ends with nobody left
to answer it, and a handler waits for ever in an application that runs on.

## Probes

`STATEUI_PROBE=1` in a process's environment - on the Web, in the page's
address - times the runtime's stages (`HostProbe`) and writes, once a second
while it works, one line of each stage that ran: its milliseconds in that
second, its runs and its longest. The stages lie side by side, none inside
another: a native event's handlers (`events`), the core's jobs, a `render`,
its patch applied (`apply`), the windows and pages shown after it
(`windows`), the `animations`, the core's `cycle` - its engines - the
layout programs asked and their views stepped (`layouts`), and what moved
presented to the natives (`present`). The Web page shows
the line over itself beside its own counts (platforms/web/runtime.md,
probes). Unprobed, a stage costs one test of a static.

## The doorbell

Where the platform's loop is neither Apple's nor the browser's, a host says at
its start how a turn is posted onto its UI thread from any thread
(`CoreLink.postTurns`): Android onto its looper, WinUI through its relay, GTK
through GLib. The core posts one through it whenever work comes - a state written
or an act sent on the UI thread, a job queued from any thread, a handler's
resume or a post - on the thread the work came from; no thread of the host's
waits. One turn is posted until its drain begins. The turn itself is the
`Pump`'s.

## The main queue

Off Apple, libdispatch keeps a main queue no run loop turns: an application's
`DispatchQueue.main.async` would wait for ever. So every host there drains it
on its UI thread (`MainQueue`): libdispatch's handle for it - an eventfd on
Linux and Android, an event on Windows, signaled while the queue holds work -
is watched by the host's own loop, and as it signals the host clears it, then
runs what the queue holds (`MainQueue.drain`), the two entry points a run loop
takes of libdispatch. libdispatch binds its main queue to the thread it
started on, the process's first - the UI thread on every host - and stops the
process when another thread drains it. The library itself still sends nothing
there but `UIThread.swift`'s one drain; Apple's run loop drains the queue of
itself, and the Web has none.

## The turn on Apple

On Apple every source of work is a pass of the main run loop: a handler's
event, a resumed task on the main queue, a post's job, a frame. So AppKit and
UIKit ring nothing: `RunLoopTurns` watches the main run loop in every common
mode and, as each pass ends - before the loop sleeps, or as a run of it returns
- takes a turn where the core has work (`Pump.turnIfWanted`, the core's
`wantsTurn` or a handler waiting). The turn renders what the pass wrote before
the pass is over, ahead of Core Animation's commit, so a write is on the
screen in the frame of the pass that made it, and no thread of the host's own
ever waits on the core.

## The handlers' order

The application's handlers run in the order the user caused them, each on the
interface the last one left. `HandlerDispatch` holds a handler raised while a
patch applies - the tree is half old, half new until the patch is in - and
one raised inside the user's transaction, a gesture that changes two things at
once, such as every frame one layout pass moved. Both run in
their order once the hold is over. A turn asked for inside the transaction,
by a report that wrote a state, waits for it too: the two halves of one
gesture render together or not at all.

A page's or a window's phase - it showed, it went - is queued as a phase. It
is rendered before the handler after it runs, so an application watching the
phase sees each one.

## A user's change

```text
  a native callback: a slider moved, a field typed into
    |
    +-- inside ProgramWrite: the program's own echo, dropped
    |
    v
  StateChannels.take       the animation stops where the user holds the value
  every other control      bound to the state wears the value in the same walk
  CoreLink.report          the core has the value
  the display cycle        drains at once: followers and engines move now
    |
    v
  the handler runs, and reads the user's value already in the state
```

The carrying is the host layer's, the same on every host
(`MountedElement.reportUserChange`): what the program writes reports
nothing; a value becomes the state's - a take of a carried property's channel,
else a report - and then its event runs, or a turn renders what the
state changed where no handler listens, in one user's transaction. A host's
native callback hands the value on.

## A color chosen

A color picker shows the tree's color - black where the tree gives none - and
opens its toolkit's own panel for the user to choose another. What it reports
is the host layer's, alike on every host (`ColorChoiceArithmetic`): the four fractions
of full the toolkit hands back, at their nearest channels, and an opaque color
where the picker does not choose opacity. A toolkit's panel keeps the alpha it
last held even while its opacity control is hidden, so the rule, not the
panel, keeps that promise. The chosen color reaches a carried state as the
four lanes a color state lays (`CarriedForm(carrying:)`), then its event
runs, as any user's change does.

## The pull to refresh

A scroller or a list offers the platform's pull where it hears it - a handler
of `refreshRequested`, or a state `isRefreshing` the pull writes into - unless
it says `isRefreshEnabled(false)`: its view is given that offer as
`isRefreshEnabled` (`MountedElement.presented`), told again whenever what
hears the pull changes, whatever road the handler came by. A view the tree
disables, or one in a branch it disables, offers none - a disabled view takes
no input, and a platform's pull wrapper heeds its own switch alone - and is
told the offer again as its enablement turns (`followingEnablement`). The pull is a
user's change with nothing to carry to the handler
(`MountedElement.reportRefreshRequested`): `isRefreshing` true onto the state
carrying it, then `refreshRequested`. The spinner the platform shows as the
pull ends stays only where something will end it - a state carrying
`isRefreshing`, or the element describing it - and the host takes it down at
once where nothing would. A value of `isRefreshing` the application writes
shows or ends the spinner and reports nothing back.

## Facts read again at the front

Some of the environment's facts change with no notice a host can hear: the
time zone on GTK, WinUI and the Web, and the languages on WinUI. As the
application comes back to the front from behind another or out of sight, the
host layer asks its toolkit to read the environment again
(`RuntimeToolkit.readEnvironmentAgain`), so a zone the user changed meanwhile
stands before they look; its first activation reads nothing, the host having
reported every fact as it started. A host whose platform tells each change -
AppKit, UIKit and Android watch the zone and the locale, the Web hears
`languagechange` - reports it as it comes, and the toolkit's default reads
nothing. The core writes only what differs, so a fact read again unchanged
renders nothing.

## The runtime's parts

`HostRuntime` builds the parts every host holds alike and wires them once: the
core's link, the patch's intake, the animator, the state channels and the two
motions, the display cycle on the host's frame clock, the mounted tree and the
pump - the clock's frames run the cycle, a layout motion or an animation
starting holds the clock. It is also every road a user's change takes in: a
dispatch, a user's transaction, a report through a bound state, a channel
taken, a gesture's value. A host gives it its frame clock and how an element's
native half is made, and presents a turn's and a frame's end.

## The host layer

The toolkit-neutral elements live once, in the host layer, because every Swift host
would otherwise carry its own copy of the same arithmetic and rules: the
mounted tree and its patches, the animations, the state channels, the property
and layout animations, the display cycle's order, the one mark of a program's
write, a scroller's movement, the patch intake and the line to the core - and
the windows, the pages, the layout, drawing, text and input rules, the acts
and the environment's words, which [the host layer](../../internals/host-layer.md) maps
part by part. A toolkit gives the layer
each element's native half through `NativeElement`, its frame signal through
`FrameClock`, presents a turn and a frame through one `RuntimeToolkit`, and
hands
`TravelingLayouts` the views it places as `PlacedView`. The host layer's own suite
tests them on every platform it builds on, and `RuntimeArchitectureTests` holds
every Swift runtime to them: only `Animator` samples a timing law, only
`DisplayCycle` advances the animator and runs the core's cycle, only `Pump`
renders and takes the acts, only `CoreLink`
calls into the core, only `ProgramWrite` marks a write, and no runtime type is
an engine or a channel other than a state's. [Motion](motion.md) gives the
reasons of the animator, the state channels, the described motion and the layout
motion; [patches](patches.md) those of the patch intake and the program write;
[the mounted tree](tree.md) those of the tree and its native halves;
[layout](layout.md) those of the layout arithmetic.

## The mount's stack

The host layer makes and applies the tree by recursion - an element's patch
applied, then its children made or applied, each an element - so, as the
differ's walk does (core/identity-and-diffing.md, the walk's stack), it goes
down through small frames: an element is made - its stored properties, each
a slot of the initializer's frame in a debug build, and its native half -
by an initializer that returns before its patch is applied
(`MountedElement.make`), so the element's size costs no level; `apply`
takes the patch's own values in one step
(`received`), walks the children (`childrenApplied`, `arrange`, `mounted` -
loops, no closures held across them), and tells the native half in another
(`settled`), what crosses the children kept behind one reference
(`Applying`): a debug build keeps a slot for every local of a function, and a
tablet browser's stack - far less than a desktop's - overflows a WebAssembly
Gallery before its first frame where one function does all of a level's
work, in the differ as in the mount; `MountStackTests` holds a level under
eight kilobytes, under the thread sanitizer too. A patch is a large value:
one made from it - a complete message's patch completed with what the
element no longer names - is made in `received`, whose frame is gone before
the children are, never as a local of `apply`. A WebAssembly start that fails takes the loading screen away, so
its reason stands on the page rather than a load with no end, and ends the
program with 1, so a test's runner waiting for it hears it failed.

A patch is copied at every level the mount goes down, so what a patch carries
inline is paid for at each of them. An interaction's program keeps the view's
own press and drag out of line for it (`HostInteraction`): a dismissal
added to a drag grew every patch, and a level of the tree by a tenth.

## After a layout pass

What a host must do once the layout pass under way is over - on GTK a field's
caret the toolkit's focus undid, a list's changes held while its rows bind and
the entries it shows, and a sidebar view's first room; on WinUI a sidebar view's
first room - waits in one queue
(`HostRuntime.afterLayout`): it runs once the pass is over, in the order it
came, and work that comes while it runs waits for the next. The host asks once
to be told a pass is over and then takes a turn: GTK at the idle after its
layout and paint, WinUI in the next turn it posts, as WinUI lays out before its
queue's next message. Android's list holds its changes in its relay until the
recycler stops laying out. A scroller's offset written before its first layout
is not this queue's: it waits in the scroller (`ScrollerOffset`), which
applies it in its own arrange, before it draws and only once it has a size.

## Where a view stands

An element whose frame the tree reads by key says where it stands on the
display's next frame after anything was laid out or moved
(`MountedElement.reportFrame`), the report due as a reading begins. The numbers
are kept, and the reading asks what the element shows once the frame is shown
([a frame read by key](#a-frame-read-by-key)). The runtime's
`FrameFollowers` keeps the frames coming while a scroller moves or has
something to say, a frame read may have moved, or a reader of an element's
frame waits for it as its host follows the element again (`follow`), and on each frame lets the
scrollers say what they did, then the elements where they stand, each in the
order it was made, as one user's transaction. A host follows an element by
the element (`FrameFollowers.follow(_:of:reads:)`); one that leaves the tree
is followed no more, the tree telling it as the element is deactivated. A list's view moving
says it too (items.md, `The view moving`). A host says only what its
toolkit knows: the numbers of the place. It says nothing while the view
stands in no window or before a layout placed it - a view that joins a shown
page meets a display frame before the layout pass that places it - so the
first report a handler hears is where the view is laid out, never zeros. A
view is laid out once StateUI's layout placed it or its toolkit gave it a
size, the same on every native host (`MountedElement.isLaidOut`); the Web
asks the browser whether the element has a box. What a toolkit does before
any layout is no layout's, and each host keeps it out of what a view says: a
size a control is made with
([UIKit](../platforms/uikit/layout.md#a-control-born-with-a-size)), an event
the browser raises as an element is put in the page
([the Web](../platforms/web/runtime.md#the-relay)).
The Web, as each call from the page ends and before the browser draws, lets
what was laid out say it at once (`FrameFollowers.reportLaidOut`), so a
size worked out from a frame is drawn in the frame that measured it; a
scroller still says what it did on the display's frame. AppKit does the
same in each room's layout pass - the window's content, a sidebar view's
pane - laying the page out, letting it say, and laying it out again where
anything did (`layOutReporting`): a sidebar view sliding its sidebar lays out
only its panes, and a report left to the display's next frame would stand the
page's content in the last frame's width every other frame. UIKit does the
same in each page's layout pass (`UIKitPageController.viewDidLayoutSubviews`):
a page UIKit alone narrows - an iPad's sidebar sliding beside it, its inset
set each frame - would otherwise place a layout's views for the last frame's
room, a frame behind its width. That pass ends before the views deeper in the page
are laid out, and AppKit's runs only where something asked the room itself, so on
these two the display's frame does it once more: it lays the windows out, lets what
reads a frame say, and lays out again what that changed (`HostRuntime.displayFrame`), all at the
frame's one instant, however long a layout takes. A reading left to the next frame would meet the next
move of the hand, and an arrangement a patch and a new size reach together sends its
children gliding after the finger. GTK lets it say in its frame clock's layout
phase, after the window's own layout, and the clock lays out again what that
changed before it paints. Android lets it say as the root's window is about
to be drawn (`StateUIDrawing`, a pre-draw listener) and measures and lays the
root out again where that asked for it, before the frame is drawn - the
display's frame runs before a traversal's layout, so its report alone would
draw a narrowed room's layout a frame late; WinUI as each layout pass of a
window's content ends (`LayoutUpdated`), laying it out again
(`UpdateLayout`) before it is drawn.

### Where the safe area begins

A place read `in: .safeArea` counts from where what is clear begins in the
room the view stands in - its page, a popover - so a view at the top of its
page's content reads zero on every platform, under a stack's banner and beside
a sidebar alike. The room's space is said already (`standsContent(in:)`,
[a room's chain](layout.md#a-rooms-chain)); a host answers only the corner, in
its window, of the view it said that space in - the page's own, or on AppKit the
window's content or the pane - and the host layer adds what stands clear in it
(`MountedElement.safeAreaCorner(room:)`). In no room a view counts from its
window's own safe area. A space that turned moves that corner under views that
did not move at all, so whoever reads a frame says it again
(`MountedTree.spaceTurned`).

### The pass's time

A layout pass lays out the frame the cycle last ran at, and what it says runs
at that frame's time (`DisplayCycle.inLayoutPass`), though the runtime's
clock went on. The first clock reading establishes the initial instant.
Between passes a new operation can read the current time without changing
the timestamp of the last frame. Otherwise each measurement of an animated
width can advance the width again before the display draws it.
A slide stepped on there would
narrow the page again within the pass, whose report would step it on again -
the whole slide run out in one frame, the screen standing still until it
rests.

## Two rectangles

A view has two rectangles, and a reader names the one it reads by its key:
where its layout puts it (`ViewContract.layoutFrame`), and the rectangle around
what is drawn (`presentationFrame`). A view at rest under no transform has one.
Each is a property of its own, so a view asks its host for the one something
reads, and a reader of one hears nothing of the other.

A host says one thing whichever is read: the numbers its toolkit holds now,
the view's place with no transform in it. The host layer makes both
rectangles of them (`MountedElement.reportFrame`), the same on every host:

```text
                  its place                           its corner in the window
  layoutFrame     where the layout puts the view:     moved by what is left of its own way
                  where it is going, while it         and of the way of every layout
                  travels                             above it
  presentation-   the rectangle around the place      moved as that rectangle's corner is
  Frame           as it stands now, under the
                  view's own transform
```

- A place travels where its layout's motion carries the child or a layout
  brings a body onto it (`MountedElement.travel`). `layoutFrame` says
  where it is going, once, as the layout decides it; `presentationFrame`
  says every step of the way.
- What is left of a way is of one moment with the numbers it is added to, so
  the layout's rectangle is worked out as the host reports (`StandingFrame`)
  and stands until its next report. A way that ends in a frame leaves it at its
  destination, whose numbers the toolkit gives a frame later; a way that begins
  asks for a report (`TravelingLayouts.onStart`), though nothing moved yet.
- A transform - a move, a turn, a scale about the pivot, its own or what a
  press or the hand gives the view - moves the presentation's rectangle alone
  (`HostDrawingTransform.bounds(of:)`). It is the view's own: the transform of
  a layout above it is not in the rectangle, and a tilt out of the page is
  left out, drawing inside what the flat view covers.
- A size on its way under its own motion is a layout every frame - a stated
  size is the layout's input - and both say every step.

Each is told where it differs from what its reader was last told. A frame
of the display cycle that draws a view elsewhere with no toolkit laying
anything out - a place its layout's run moved, a transform presented - has
the views read say again before it is presented
(`DisplayCycle.reportMovedFrames`), so a reader of the presentation hears a
rectangle in the frame that draws it.

A place moved this way is said once the toolkit answers for it, never joined to
the frame before: AppKit and UIKit answer with the view's own frame as it is
set - a layout program's run moving on stands its children at once, in the room
it last stood them in - so their views say it as the frame is presented; Android, WinUI, GTK and
the Web lay out after it (`RuntimeToolkit.laysOutAfterFrame`), so the reading
waits for their pass, in the same frame
(`FrameFollowers.placesPresented`). A turn between two frames that moves a view leaves
its reading to the next frame on every host: what a reading writes takes a turn, whose
time has gone on and moves the view again - the whole way run out in one turn, the
screen standing still until it rests. Told at once there, the old place under the
new transform would be a rectangle nothing stood at, and the right one a second
delivery in the same frame. A pass that says nothing - a place its toolkit had
nothing to lay out for - holds no reading back: the next frame tells it as the
view stands then (`FrameFollowers.commit`).

What reads a frame decides nothing about motion. A layout whose frame is
read brings its children onto their places, and a size in it travels, as
where nothing reads: the core writes the same transitions and the same
lanes, and the host layer the same arrangement. A size or a place worked
out from a measurement says its own motion
([sizes worked out from a measurement](../views/measured-layouts.md#sizes-worked-out-from-a-measurement)).

## A corner in the window

The corner in the window a host says - `.global`, and `.safeArea` from it -
is where the element's laid-out rectangle stands, no transform in it, as its
place in its parent is: a transform moves what is drawn, which
`presentationFrame` alone adds ([two rectangles](#two-rectangles)). A
toolkit's conversion to the window carries the transforms of the view and of
every view above it on most hosts, so the rule is the host layer's
(`MountedElement.cornerInWindow`): where no transform stands on the element
or a layout above it - its own, or the one its layout's program draws it
with, a side card of a deck drawn smaller - and no layout's program places
either, the toolkit's own corner, exact under bars, insets and scrolls; else
the corner of the layout placing it, its place there added and that layout's
scroll taken away, down from the nearest layout neither transformed nor
placed by a program. The way up ends at a sheet's page, a popover and an
overlay, which stand elsewhere whatever view declared them: the toolkit says
their corner, and a view moved or placed by a program moves nothing of the
sheet it shows. How far a press or the hand moves a view is no transform of the
rule's: it is in the corner the toolkit says, and taken back from it. The trap:
taken for one, it sends a row to its list's corner and a view under an inset up
by the inset's height, as neither a cell nor a scroller's document is a layout
of the tree. What a press turns or scales stays in the corner, a point or two
for as long as it lasts. A program is asked in the display frame, and a toolkit
laying out apart from it - WinUI - stands a view there only at its next
pass: the trap, a deck's front card made as the board came back from its
detail set out from that detail shifted by its whole place in the deck. A host hands it its toolkit's corner, an element's place and a
scroller's offset (`windowCorner`), and its driver reads a press's point from
that corner (`HostDriver.reaches`). AppKit's conversion carries no layer
transform, so its own corner is the rule's answer and AppKit reads it alone.

## A scroller's movement

The scrolling is the platform's: a drag, a throw, a wheel and a key move a
scroller under its toolkit's own physics, and nothing in a host aims,
shortens or corrects them. `UserScroll` adds what no toolkit says in one
shape: where a movement went, frame by frame, and when it is over.

Reports wait for the display's frame. A toolkit moves a scroller from inside
its own frame step, and a report rendered there would hold that frame; so a
move joins the move before it, and a frame says where the scroller went
rather than every step.

Rest is said once per movement, and only when the offset moved. While the
user holds the scroller - a live scroll, a finger down - it cannot rest. A
hold that ran its throw out itself, as a desktop's live scroll does, rests
as it ends; a finger let go leaves the scroller to throw on by itself, and
that, like a movement nobody held, rests once the offset has stood still for
`restAfter` of the frame clock's time. A hold that catches a throw carries
its movement on, so it still rests once. A moving scroller keeps the frames
coming, so the quiet is counted in the display's own time and a hand-wound
clock reproduces every rest.

## What the user does with a finger

What the user does to a view with a finger, a pen or the mouse becomes the
element's events by one rule on every host (`MountedElement.hearing`,
`hear`): a view listens for taps where a handler hears them, for the pointer,
for a press dragged where a pan, a swipe or a state a pan carries asks - one
pointer's alone - and for a pinch. A tap answers each time a quick run
reaches the count asked for, and at once for a press assistive technology
made; a long press answers once, as the platform's own comes ([a long
press](#a-long-press)); the pointer says where it is, but not as it enters or leaves; a press
dragged moves the states it carries by how far it has come from where they
stood as it began, in one user's transaction, and is a swipe as it ends far
enough ([a swipe](#a-swipe)); a pinch says each step's scale since the last
and where, as shares of the view (`PinchSteps`). A host's toolkit hears the
input and says it as `HeardInput`.

## A press as a button takes it

A view that hears taps is pressed as a button is, on every host
(`ButtonPress`, `HeardInput.press`): the press lights it - its `.pressed`
control state - while it stands over the view, puts it out as it leaves and
lights it again as it comes back; let go over the view it taps, let go away
it taps nothing. A scroll that takes the touch, the view's own drag and a long
press take the press: the view goes out and nothing taps. So does a hand over a
layout once it moves the run or holds a view (`HandReading.claimed`,
`holdsView`) - the layout's own press and those of every view it holds, once
a touch: a swipe across a run of cards opens none, and a press standing still
under the hand taps. A finger's press on a view standing in what it may still
begin to scroll - a scroller, a collection, a layout a hand moves - lights the
view only once it has stood a moment (`ButtonPress.scrollerWait`, iOS's wait
before a list's row hears a touch), paced by the frames: a scroll beginning
before lights nothing, and a quick tap lights the view as it lets go and taps.
A mouse's or a pen's press lights it at once. A finger stands over a
view a finger's breadth beyond its edge (`ButtonPress.fingerBreadth`), a
mouse or a pen within it. A host tells the press's phases where it stands -
its toolkit's own press, the platform taking it away as `cancelled` - and the
host layer decides the rest. A single tap is the press's; a run of taps
(`onTapped(count:)` past one) keeps the platform's own count, a double tap
being no button's gesture.

## A finger hovers over nothing

A mouse or a pen comes over a view, moves over it - hovering, and held down until
it lets go - and leaves it; a finger presses and lets go. The platforms made for the finger tell it so - UIKit's
hover and Android's hover events come from a pointer that hovers alone - and
`.hovered` promises it: a pointer hovering - a mouse, a trackpad's, a pen
held above the screen - and never a touch alone. A browser and WinUI
tell a finger's touch as a pointer coming over the view, and a finger that
slides off a view and lifts elsewhere may leave it entered for good. So the
host layer drops a finger's entering, moving over and leaving
(`HeardInput.pointer(_:_:byFinger:)`); its press and its letting go stay. A
host tells every step of a press, its moves among them, and says whether a finger
makes it: UIKit by its touch's type, Android by the event's tool, WinUI and the Web
by the pointer's kind.

A move to where the pointer last moved to over a view is no move. GTK tells
one after each layout under a still pointer, and a body its own move lays out
again - a count of its builds beside where the pointer is - heard it a
hundred times a second, the pointer standing still. So the host layer drops
a move to the point where the pointer last was over the view (`pointerMovedTo`) - moved,
pressed or let go there - until it leaves or comes over the view again: a pen's next
stroke, pressed elsewhere, is heard from its first move.

## A disabled branch

A view the tree disables keeps its place and still stands in the way of a
press, but answers none; on a layout the whole branch in it answers none
(`MountedElement.isEffectivelyEnabled`). The rule is the host layer's, once:
`hear` lets nothing begin on a view in a disabled branch, and what began
there ends there, at the first step heard after - a press goes out; a drag,
a pinch, a turn and the hand under way hear their end as cancelled, whatever
the platform said, so none becomes a swipe or a throw; a pointer over the
view leaves it; a drag between views ends or leaves - each the same road the
platform's own cancel takes (`ending(of:)`), none taken, and none heard
again should the branch be enabled before it ends
([a hand taken away](interaction.md#a-hand-taken-away)). A view's `isEnabled` reaches its control as
`presented(_:)` gives it, false wherever a view holding it is disabled. When
a layout's `isEnabled` changes - described anew, or turned by the state it is
bound to as a frame lands it - every element in it presents its own again
(`enablementTurned`), so a native control in the branch is disabled and
enabled with it. A view an identity scope keeps with no branch showing it stands
in the scope's parking place, which is hidden and not disabled: no hand reaches
what is hidden, one already down on it is heard cancelled, at its next step or
the next frame a waiting press asks for (`isInReach`, which asks of a split's
panel shut to nothing too), while a field told there that it is disabled gives up the
keyboard for good, and a sheet its view still shows would answer nothing. So it
has the scope's enablement and direction there, as any view has its parent's,
and a kept view going from one parent to another is told them where they are
others (`inheritedBeforeMove`). The end of its move offers the keyboard back by
another question (`isShownThroughout`): a panel opening in the same message is
still shut as its split was last laid out. And what the hand begins on a control - a click, a press
(`MountedElement.send`, `handBeginnings`) - reaches no handler from a view no
input reaches, whatever its toolkit said; a release always does, ending a press
begun before the branch turned, so the control is never left pressed. A host reads a view's members through `presented`, never
the element's own value. A bar's action and a menu's item stand in no view,
so a host reads `isEffectivelyEnabled` for them: one declared in a disabled
branch is out of reach with it, and comes back as the branch is enabled.

## A view drawn at no size

A view drawn at no size - its own scale, or the scale of an element holding
it, nought or no number - is under no hand: nothing of it can be pointed at,
and no point of it answers a point of the hand
(`MountedElement.isDrawnAtASize`). It is no target, as a view in a disabled
branch is none (`isTarget`): `hear` lets nothing begin on it, and what began
before it shrank ends at the first step heard after, as cancelled. A toolkit
that still hands such a view its input - one finding its views by their
frames, not by what is drawn - is answered here, once for every host.

## A press dragged

A host whose toolkit tells a press and its moves, and no drag of its own,
tells a drag by one rule (`DragRecognition`): the press is a drag once it
has moved MORE than the platform's distance from where it went down - along
either axis where the platform measures a rectangle, Windows and GTK, or any
way where it measures a radius, Android; the browser gives none, so the Web
takes a radius of its own - four points for a mouse or a pen, ten for a
finger ([its input](../platforms/web/input.md#a-press-dragged-and-a-pinch)).
It starts there, at nothing, and then each move is the drag's, measured from
where the press went down, until the press lets go and it completes, or the
platform takes the press away and it is cancelled. Where it went down, the
drag's `from`, is in the view's own points: a host measuring the moves in a
window's, which a view the drag moves does not move, hands the view's point
beside them (`pressed(at:inView:)`). A press that never became a drag ends
with nothing. A platform's distance is taken in DIPs; the toolkit
holds the pointer once the press is a drag, which the host asks for as the
rule says so.

## A gesture taken away

A host that takes a platform's gesture away by itself, while the platform's
recognizer goes on with it - AppKit's, its view flattened under it ([a view
drawn away from its frame](../platforms/appkit/input.md#a-view-drawn-away-from-its-frame))
- tells the element its end, as cancelled, where one was told under way, and
then nothing more of it (`ToldGesture`): the platform's further steps and its
end go no further, though the view is drawn whole again before the end, so an
element never hears a gesture go on after its end. One taken away as it
begins tells nothing at all. The platform's own end closes the taking, and so
does its next beginning: the next gesture is told whole, or with no beginning
where the platform tells none, as a trackpad's pinch may come ([a pinch from
its start](../types/gestures.md#a-pinch-from-its-start)).

## A gesture's velocity

How fast a gesture goes is read by one rule on every host
(`GestureVelocity`): what it moved over the last tenth of a second
(`HandReading.reading`), divided by the time between its first move there and
now, a display frame at least (`HandReading.frame`), so moves a busy thread
glued into one step read no faster than a frame allows, and a gesture that
stood still for a tenth reads nought. The hand over a layout lifts at that
velocity where its platform tells none; a pan, a pinch and two fingers turning
report it on every step, their moves read off the frame clock as the host
layer hears them - a pan's from its totals, a pinch's from its spread, a
rotation's from its steps ([the reports](../types/gestures.md#a-gestures-velocity)).

## A long press

A long press is told by the platform's own - a recognizer, a long click, a
holding event, a timer the Web's relay keeps - after the time the view says
(`longPressDuration`), or the platform's own where it says none. Its rule is
the host layer's, once (`DragRecognition.wasLongPressed`): a long press comes before
the drag's threshold, so a press that became a drag is none, and a long press
drags nothing after, however far it moves, and its release is no
tap. One waiting as its view goes out of sight, or sets out to, is none
(`acceptsContact`), whatever the toolkit's timer tells. A host whose toolkit tells taps and drags of its own keeps the long
press apart from them by the toolkit's means: a recognizer that is not heard
with the view's tap and pan, a click the relay takes.

## The hand over a layout

An element whose interaction program moves a value by a hand hears the hand
itself (`Hearing.hand`; `handWay`, one way or - a pan - every way): a press
dragged - a finger or a pointer - a trackpad's two fingers and a wheel, each
as the platform tells it, said as `HeardInput.hand` or `.wheel`.
`HandReading` makes them one stream - a beginning, each move of what is
under the hand, and a lift with its speed - alike on every host. Where the platform tells no speed at
the lift, the moves of its last tenth of a second say it. A wheel tells no
beginning and no lift: its first notch opens a gesture, and a frame finding
it still for 150 ms lets it go with no throw (the runtime's frames pace every
open wheel, and hold the clock while one is open). A trackpad that reaches a
host as a wheel - a page's, with the system's momentum in it; Windows'
through a virtual machine - says its lift by its pace: its steps of the last
four frames summed over that window, as steps come late, glued together or
uneven, and one alone says nothing. Three steps in a row each slower than
the last, each of eight points at least, are the momentum - a slow hand
makes none, its steps of a few points slowing and quickening by chance, and
a pause lets it go - so the wheel is let go there with the speed its moves
say. The momentum after it is swallowed until a step against it, the wheel
half as fast again as the momentum at its slowest with a step of eight
points at least - a hand pushing again - or a gap of more than six frames, a
hand that stopped it and moves again. A wheel the platform says turns notch by
notch is no stream: it is said as notches (`HeardInput.notch`), a fine
wheel's parts adding up to whole ones (`HandReading.notches`), each a step
of the value to its next snap. What the hand says is kept
for the next frame and said at its start, before the cycle - its moves since
the last frame as one (`FramedHands`): a toolkit telling the hand faster than
the display draws, 120 times a second or in a burst a busy thread held back,
moves the run once a frame. A layout claims a hand
whose first move is more along its axis than across it; the rest is left to
whatever holds the layout, a page's scroller. Where the toolkit tells fingers
and no pan of its own - Android's touches, WinUI's pointers, the browser's -
the host layer reads them as that hand (`HandRecognition`): the first finger
down begins it where it went down in the view, the fingers' middle moving it
(`FingersMiddle`); its first move past the platform's distance - Android's
slop all round, WinUI's drag rectangle and the browser's four points along
either axis (`DragRecognition.Distance`) - asks the layout; a hand taken says
every move after; the last finger up ends it, taken or not. What the hand does to the value -
the hold, the move with it, a throw to the snap nearest its end - is the
sessions' ([the hand over a value](interaction.md)).

A view the hand takes by itself (`HostDrag`, its interaction's) gives the
hand another owner, by one rule every host shares: a first move along the
way its values go is the values'; else the view itself is taken as its drag
begins - at once by any move, directional by a first move its one axis
leads, and by a press standing still `HandReading.longPress` - 500 ms, the long
press the platforms share closely enough - then whichever way it goes. A
first move nothing takes is left to whatever stands behind the view. A host
says where a press went down (`HeardInput.hand`'s `point`) and every move
and lift as it does for a value, and its end always - a press that held a
view and never moved still lets it go; it decides nothing more. The long press is
found by the frames, since nothing moves: a press waiting for it holds the
clock (`HandReading.wantsFrames`), as an open wheel does. The view's hand is
the view's own drag ([interaction.md](interaction.md#a-views-own-press-and-drag)),
told again each hold it stands still.

## Two fingers over a layout

An element whose interaction program moves a value by a magnification or a
rotation hears two fingers itself (`Hearing.pinches`, `Hearing.rotations`):
a pinch and a rotation, each as
the platform tells it - its own gesture where the toolkit has one, two
pointers where it tells only pointers (`TwoFingers`: how far apart they
stand and which way the line between them turns, clockwise in a view whose
y grows down, the short way round). `FingersReading` makes the two one stream:
begun with the first, ended with the last -
a move with no beginning heard begins it, a cancel of the last cancels it -
each move a scale and degrees since the last, said at the next frame's
start as one, and as the fingers lift their speed, read from the last
tenth of a second: the scale's logarithm across, the degrees down.

The rule for gestures at once is one, every host's: the hand and the two
fingers move together. While two fingers spread and turn, the hand - a pan,
a scroll - goes on with their middle (`FingersMiddle`): each finger's step
moves it by that step over how many fingers are down, and a finger landing
or lifting moves it nowhere, so fingers turning about their middle hold the
run still and moving together carry it. A toolkit whose pan already follows
the fingers' middle (UIKit's) is that rule; a host reading pointers one by
one reads them so. A view held by itself keeps the hand: the fingers say
nothing while it does.

## A wheel turned as a pinch

A platform that hears no gesture of a trackpad's pinch for an application
tells it as a wheel turned with Control - Windows does, a browser does, and
a Mac's trackpad reaches a Parallels guest of Windows so - and a mouse's
wheel with Control zooms on the Windows and GNOME desktops. Where a view
hears a pinch, a host tells such a turn as `HeardInput.wheelPinch`, its
scale in the platform's units - a notch a tenth (`WheelPinch.notch`), a
browser's pixels as the browser makes them (`exp(-down / 100)`) - and the
host layer makes it a pinch (`WheelPinch`): begun with its first turn, each
turn a step, and let go by the frames once the wheel has stood still
`HandReading.pause`, as a wheel tells no lift. A Mac takes no Control and
wheel for a pinch: there Control and the wheel zoom the whole screen.

## Two fingers from one pointer

A mouse turns and spreads what two fingers do: a press dragged with ⌥/Alt
over a view that hears a pinch or a rotation is TWO FINGERS, the press and its
mirror about the view's middle, as the iOS Simulator makes them - round the
middle a turn, toward or away from it a spread, both at once. A host tells
the press with Alt as `HeardInput.mirrored(phase, at:, middle:)` - where the
press stands and the view's middle, in its points - and the host layer reads
the two (`MirroredFingers`, by `TwoFingers`) and tells their steps as a
pinch's and a rotation's, so they go on as the one stream two fingers are
(`FingersReading`): thrown on as they lift, the hand standing still, as their
middle does. The press is the fingers' alone - a layout's hand leaves it, a
press without Alt goes on as before. Where no trackpad tells a rotation -
any mouse, and Chrome and Firefox on a Mac, which tell a trackpad's pinch as
a wheel and its turn as nothing - this is the rotation's road. Each host
reads Alt as its toolkit holds it: AppKit's event's ⌥ (a recognizer a pan
waits on), WinUI's pointer's key modifiers (the relay's `mirrored`), GTK's
controller state (`GDK_ALT_MASK`, a drag of its own claimed or denied at its
start), the Web's pointer event's `altKey`.

## A run of taps

Where the platform's toolkit counts a run of taps - AppKit's click count,
UIKit's tap recognizer, GTK's presses, a browser's `detail` - the host takes
its count. Where it counts none, the relay tells each tap with its time on
the pointer's clock and where it landed, and the host layer counts the run
(`TapRun`): a tap carries the run on where it comes within the platform's
double tap of the last - Android's double-tap timeout and slop, Windows'
double-click time and a radius of half its double-click width - and starts
one otherwise, so two quick taps
far apart are two single taps on both. Only time going forward carries a run
on: a native clock's milliseconds wrap - GTK's past 2^32, WinUI's relay's past
2^31 - and a tap told after the turn starts a run. A press that tapped
nothing - let go off the view, or taken away - breaks the run
(`tappedNothing`): where the relay counts, the click such a press makes is no
tap's, and the next tap starts a run.

A pointer's run is its window's, as a desktop counts a double click: AppKit's
click count and a browser's `detail` are the window's already, and WinUI and
GTK count it by the window too - the window's own element keeps its last tap
(`placeInRun(ofTapAt:time:measured:)`), so the run ends with the window, and
each tap brings the double click as the platform measures it then, a setting
changed while the window stands holding from the next tap. WinUI feeds it the
point its relay tells, GTK where the pointer let go on the window and when, in
place of its click gesture's own count, which is each widget's alone. A run begun on one view
goes on where its next click lands on another, so a double click whose first
click moved a layout opens nothing the second lands on. On WinUI and GTK only
a view counting runs feeds the window's run: a click on a button is no part of
it, where AppKit's click count and a browser's `detail` hold every click. A
touch's taps stay each view's own, as UIKit's and Android's are: WinUI's relay
says a finger tapped, and the view counts its own run; a touchscreen's tap on
GTK tells no pointer on the window, and its click gesture's count stands. A
phone's browser clicks each tap with a `detail` of one, so the Web counts a
finger's run on the view - the press told a finger pressed - within UIKit's
double tap, 350 ms and 45 points.

A view taking a tap a run (`ViewContract.takesOneTapPerRun`) - the holder of an
item a layout opens - hears the first tap of each run and no other, so a
double-click opens its item once. The host counts the run after the fact, from
the click it is told: the first click taps at once, and nothing waits to learn
whether a second comes. A host counting a pointer's clicks so realizes it
(`Registry.everyElementTakesOneTapPerRun`) and tells the view's taps by their
runs alone (`MountedElement.countsTapRuns`): its press taps nothing of its own,
and one ending with no tap - let go away, held, taken by a hand - takes the
tap the host tells after it, which a browser's click follows even a drag
ending on the view. A host of touch leaves it: a touch's tap starts its own
run, and every press of the view taps, as every tap opens a list's item.

## The focus

Where the toolkit tells each view as it takes the focus or loses it - Android,
GTK, WinUI, the browser - the view tells its element at once. Where it tells
only that the focus moved - AppKit's first responder, UIKit's - the host lets
every element following its focus hear where the focus is now in one pass
(`MountedElement.reportFocus(in:holds:)`), the sheet an arrangement keeps
apart from its pages with them, once the move has settled: the
host says only whether the focus stands in an element's view, and an element
told already hears nothing again.

A field holding the focus gives it up as it stands hidden - its own
visibility taken away, or a view's above it - and hears it going: AppKit's
first responder leaves a hidden view, Android clears a gone view's focus, GTK
and WinUI move it on, the browser takes it from what it no longer draws, and
UIKit's host gives it up after the pass that hid it
([a field shown nowhere](../platforms/uikit/pages.md#a-field-shown-nowhere)).
One case holds it on every host (`FocusElementFamily`, a field whose holder
stands hidden).

## A swipe

A host whose toolkit tells it a press and how far it has moved, and no swipe,
tells a swipe by one rule (`ScreenDirection.swiped`): the press went the one
way it moved most - across when it moved at least as far across as down - if
that movement reaches the view's threshold and the view listens for that way.
A way it does not listen for is no swipe, even where the press also moved far
along the other axis: the dominant way decides, never a second one.

## A drag between views

A view offers a drag where it carries `dragText` and `isDraggable` does not
say false, and takes one where `allowsDrop` holds
(`DragAndDropOffer`): what travels is fixed before the drag starts, as a native
drag needs its payload at once. A toolkit tells a drag over a view in its
own way - again and again while it moves, a leave after a drop on some, a
leave for each child on others - so the element hears it through one rule
(`DragOver`): over once as a drag comes, left as it goes without being
let go and never after a drop, dropped with its words as it is let go. The
view dragged hears its drag start, and end once wherever it ended. A host
that realizes it declares `everyElementDragsAndDrops`.

What a drag was offered with stands until it ends (`MountedElement.ownDrag`),
whatever the application says meanwhile: a source that turns itself off as it is
dragged, or gives itself other words, would have its host take the native source
away, and the end with it. What was said is offered once the drag ended. A drag
no longer its view's own - the view disabled, its value given to no surface around
it any more, or moved out of the one it set out in - ends at once, cancelled
(`cancelUnownedDrag`), and an end the toolkit tells later is heard no second time.

## Files dropped on a view

A view takes files dragged from the system where `droppedFileTypes` is
written: the kinds it lists, any file where it lists none (`DragAndDropOffer`).
A toolkit seldom says a dragged file's name before the drop, so a drag of
files is taken over any view taking files, and the drop decides
(`DragAndDropOffer.taken`): the files of its kinds - by their names' extensions -
are heard, in order; a drop holding none of them is heard by nobody. A
dropped file is a `ChosenFile`, read and launched as one opened, its address
the platform's own. A host that realizes it declares
`everyElementTakesDroppedFiles`.

## The environment

What a host reads of the machine it stands on reaches the core in typed
reports. `HostUserLocale` carries one optional `LanguageTag`, one optional
`TimeZoneName`, the clock, week, measures and writing direction, and the
user's languages as `[LanguageTag]`, most wanted first. Native adapters read
and normalize their platform's strings once; the core assigns these values
directly. An unavailable tag or zone is nil. An invalid tag remains a
`LanguageTag` whose `isValid` is false.

The Android and WinUI relays supply six words: the full tag, zone, a 24-hour
clock, the week's first day from Sunday's 0, metric measures and a language
written right to left, then the preferred languages. `HostUserLocale(words:)`
decodes that report. Decimal weekday text is truncated toward zero; an
unavailable, unrepresentable or unknown weekday is Sunday. Every adapter
preserves its platform's preference order (Apple's preferred languages,
GLib's locale names, Android's locale list, Windows's profile languages), so
a localization following the system reaches the first language its catalog
speaks.

The network is its access and a set of bits for its connections, a battery
is present or not, charging, on mains
or full, and a screen as landscape where it stands at least as wide as it is
tall, turned by quarters from its natural orientation - none on one that
turns with nothing - and the user's accessibility settings as four facts:
less motion, more contrast, a screen reader running, the scale of words; one a
platform cannot tell stays as the system draws by default, off, and a scale
of 1. When any of it changes, one step
follows on every host (`HostRuntime.environmentChanged`): the core is told
what stands now, the tree follows the language's direction, and one turn
renders what it all changed. A report that repeats what stands - and
platforms repeat themselves often, a network monitor several times a frame -
changes nothing and takes no turn: a turn between frames would move
whatever moves once more.

## The theme in force

An application may hold a theme of its own (`application.theme`), and
its act shows every window in it with the toolkit's own call. The theme the
core resolves color pairs against is then the theme in force, the same on
every host (`HostTheme`): the application's while it holds one, the
system's while it follows the system. A host reports the system's theme as
its toolkit tells it, and the host layer passes on the theme in force - so a
toolkit that tells the system's alone, a browser's media query, reports the
application's all the same, and one that tells its own effective look agrees
with it.

## The accent in force

An application may hold an accent of its own (`application.accentColor`),
which its act hands the toolkit. A platform whose user chooses no accent - the
Web, UIKit, GNOME before libadwaita 1.6 - draws its controls in it and says it
took it; one whose user chose one - AppKit, WinUI, Android, GNOME 47 on -
keeps the user's and says it did not. The accent the core resolves
`Color.accent` against is then the accent in force, the same on every host
(`HostAccent`): the application's where its platform took it, else the one
the platform reports - so a platform's later report leaves the application's
in force. The core hands on a pair's half in force, again as the theme turns.

## The language a branch is written in

An element holds the language the core says on it or on the nearest element
above it (`spokenLanguage`); none where no element says one, and the
platform's own stands. A toolkit that keeps a language per view and hands it
to no view inside - UIKit's `accessibilityLanguage`, a Mac text's words - is
given `spokenLanguage` on every view, and again on `followingLanguage` as an
element's own changes: the element and everything under it saying none of
its own. A toolkit that hands a view's language to the views inside - the
Web's `lang`, WinUI's `Language` - is given `languageOnItsView`: an element's
own; the one it holds where that comes through an element with no view (a
window, a sheet), or where its view stands apart from the views above it (a
popover's, a sheet's page); none where its view's parent holds it already.

## The application's phase

A toolkit tells what each window does - whether it stands in the background,
minimized or hidden, and whether it is activated - and whether the whole
application is hidden, and every host
tells it on alike (`SessionPhases`, `HostRuntime.windowStateChanged`);
whether a scene hides a window is the host layer's (`hidesWhenInactive`).
What it tells settles a turn later, with whatever else it tells in the same
one: a toolkit tells a window deactivated before it tells another activated,
and the two are one move, in which the application stays in use.

- The application is in use while one of its windows is activated, seen
  nowhere while it is hidden or none of its windows stands on the screen,
  else showing behind another application.
- The scene in front is the one whose window was activated last. Only
  another window's activation moves it; the application going behind another
  moves it nowhere. Of the windows staying when one goes, the one activated
  last is the one the user comes back to (`activatedLast`), for a host whose
  toolkit leaves that choice to it.
- A scene is activated while one of its windows is, stopped while every
  window of it is off the screen - the application hidden among the causes -
  else deactivated.
- A window is stopped while it is off the screen - minimized, hidden with
  the application, or hidden by its scene - else activated or deactivated.
  One that stands again is activated or deactivated: coming back is no phase.
- A window that hides while another scene is in front
  (`hidesWhenInactive`) stands hidden while one is, and none hides before a
  scene first came to the front. A window that floats (`floatsOnTop`)
  floats while the application is in front, and sinks with it.

The core hears the phase, then each scene and window what moved for it -
what leaves first, then what is activated - each rendered before the next,
and the windows stand again where the scene in front or the floating moved.
They are heard in their turn, as a window's being made is, so a toolkit
telling a state in the middle of one - a window activated as the host shows
it - waits for it to end. What stands already tells nothing: a lifecycle is
a state, not a count of the toolkit's callbacks. As the application ends,
every window hears that it is going.

## A window the user closes

A window the user closes hears that it is going, then its scene hears that
it closed, carrying the window's key - each rendered before the next
(`HostRuntime.userClosed`). The scene forgets the window and its session, and
ends with its last. A window the tree closes tells its scene nothing: the
tree already knows. Either way its page hears it disappears before it is
destroyed ([a page that leaves the tree](pages.md#a-page-that-leaves-the-tree)).

## A window asked before it closes

A page may answer whether its window closes
([a close that is asked](../core/scenes.md#a-close-that-is-asked)). A host
hears its toolkit's request to close a window before the window goes - the
close button, the system's Back - and hands it to
`HostRuntime.userAsksToClose(_:)`, which answers what the toolkit does:

- **true** - nothing in the window hears `windowCloseRequested`. The toolkit
  closes the window as it would, and the host says `userClosed` as before.
- **false** - a page or an arrangement of the window is asked. The host keeps
  the window open, and the rule sends the window's `closeRequested` to the
  core, which asks. Once its pages agree the scene drops the window and the
  tree closes it; a refusal changes nothing.

A window that closes once its pages agreed hears that it is going first, so
its page is told what the page of a window its user closed is told, in the
same order (`WindowCloseRequestTests`).

`HostRuntime.isAskedToClose(_:)` says whether a window is asked - what a host
reads where its toolkit's question has to be registered only while one stands.
A page that comes to be asked, or no longer is, touches the window's chrome,
so such a host reads it on the renders that say so and walks the window on no
other. The close the tree performs for a consent passes the host's
hook unasked: the host knows the tree is closing the window.

Where a toolkit closes a window with no way to keep it - a scene swiped away,
a browser's tab - there is no request to hand over: the host says
`userClosed`, and the member stands as `–` with that reason.

## Acts

An act the application calls is answered on every host the same way: with
a reply carrying its values, or a failure carrying the reason - a caller
waiting on it throws that, and one nobody waits on goes to the host's log - so
no caller waits on an act nobody performs. An act on a view names it by
its first argument, the element's own id or its number; one naming none, or
none on screen, fails with that reason (`MountedTree.element(for:)`). One performer
does this for every host (`HostActPerformer`): it reads each act, keeps the
questions in line, answers and fails; a host gives it its toolkit's part
(`ActToolkit`) - its name and its log, the clock and the zones, a question
shown, a word to the screen reader, the theme shown, the focus and the
on-screen keyboard, a value kept, the acts its own controls answer and those
the application registered - and nothing more.

## An act is for the view its caller saw

An act sent through a handle says the generation of the last render its caller had seen (`HostActCall.seen`). A
turn renders before it performs its acts, so between the call and the act a message may make another view in the
same place - another kind of view under the same name, a branch flipped. `MountedTree.element(for:)` finds the element
the act names and refuses it where a later message made it: the caller saw the view before. The call fails with
that reason, and the next call through the handle the new view wears reaches it. A view the render only changed -
enabled, given other words - is the view the caller saw, and takes the act. A view that left is no longer among
what its parent holds, kept on screen as it leaves or not, so the act finds none. An act saying no generation -
one no handle sent - names a place alone.

One rule holds for every host and every act that names a view, the library's and an application's alike; an
application's own act is handed its control as it begins, the element found again by its number
([An application's own acts](#an-applications-own-acts)).

## An application's own acts

An act the application performs itself on its host - one no control stands
behind, or one on an element of its own - is registered by its member
and performed the same way on every host (`RegisteredActs`): handed the values
its contract declares, one on an element also the control of the element its
first argument names, and answered once it returns, or failed with why - a call
carrying other values than its act declares, an element the host shows
otherwise, or what the performer threw. An act on an element finds it as
the call arrives, so one naming nothing fails at once, and is handed its
control as it begins - the element found again by its number, the control
read then - so the queue holds no control meanwhile, and an element that left
in between, or stands replaced, fails the act rather than reach a control the
tree dropped. What a host adds is its toolkit's: the control it hands an
act on an element.

## Questions for the user

A question - an alert, a confirmation, a choice of actions, a prompt - is
read from its act the same way on every host (`HostQuestion`): its title and
message, the accepting caption, the cancelling one - every question but an
alert offers one; where the application names none they are the library's
own words in the system's language - sent by the core with the act, or for an
act that came without them read by the layer (`HostBoundary.questionWords`) -
a choice's actions and the place of
its dangerous one, a prompt's placeholder, bound, purpose and starting words.
Its buttons are the host layer's too (`HostQuestion.buttons`), each a caption
and what pressing it answers (`QuestionButton`: accept, cancel, an action's
place), so a host draws them in its own order and look and a driver presses
one by what it does, never by its words. It answers as its kind does: a
confirmation yes or no, a choice the place of the action chosen, a prompt its
words where the user accepted - cut to its bound, by characters - and nothing
where not, an alert nothing. A question the toolkit could not show - another
dialog standing where it would - fails its call with the toolkit's reason:
the toolkit answers a `Result`, as a file dialog does, and a failure is never
read as the user saying no. Questions show one at a
time in the order asked, each under a ticket of its own across the process
(`QuestionQueue`), so an answer after its runtime has gone answers nothing
of another's.

A question or a file dialog stands over the window its act names - its
scene's key and its own, found once in the host layer (`AskedWindow`); the
window the user is in where it names none - and goes with it: once that
window is no longer open, the host layer answers it as the user dismissing it
does - a confirmation not accepted, nothing chosen - and the next asks over
its own window (`HostActPerformer.windowsOpen`), which every host tells after
its windows change. One whose window closed while it waited is answered so
when its turn comes. The keyboard is taken down in the window named, and a
window closed holds none. Its caller almost always stood in that window too and went with it;
a question standing over a window gone would otherwise hold every later
question behind it, and an answer its dialog gives later counts for
nothing.

## Sharing

A share sheet waits its turn among the questions and the file dialogs, one at
a time, over the window it is offered from. Its answer is a `ShareResult`.
If the window goes away before an answer, the result is `.unconfirmed`
(`HostShare`). A toolkit with no share sheet answers the act's failure at
once. A host's test holds the sheet unshown and answers it as the user would,
so its driver proves the words and the address offered, never a sheet's look.

## Files

A file dialog is read from its act alike on every host (`HostFileDialog`):
one file to open, several, or a place to save, the kinds it offers, a
save's contents and its name. A save's name ends in an extension of its
kinds: where it ends in none, the first kind's first is added - unless it
is empty, which the platform names. A host that writes a save's file itself
before the user places it names an empty one by the library's word for a
file named nothing, in the system's language (`name(untitled:)`,
`FileWords.untitled`), its extension added alike. A platform that takes the kind a save
writes as one extension reads it from the name, else from the first kind
(`savedExtension`). A dialog that filters by extension
alone shows every kind's, in order, each once. A file dialog waits its turn
among the questions, one showing at a time, so a question never stands
over a dialog the user is still in, or under one. A host performing files
hands its `FileToolkit` to its performer beside its `ActToolkit`, and
declares `HostActs.files`; a host without one fails every act for files by
name. A file read and a launch answer when the platform does, never in the
turn that asked.

## A link chosen

A link is a button holding an address (`ButtonForm.address`), in a link's
form or a button's. The address is the host layer's, not its native
control's: the control raises its click alone, and the host layer opens the
address (`MountedElement.send`, `HostActPerformer.open(link:)`) as a launch
opens one - in the application the system gives it, with no caller to answer -
before the link's own handlers run. One rule opens every host's link, so a
toolkit control able to open an address itself is handed none, or its own
opening is taken; a host that launches nothing opens nothing. A test reads
what a host launched from the host's own record (`launched`).

An address opens only where it names its scheme - `https:`, `mailto:`,
`tel:` - one rule (`HostAddress.namesItsScheme`) for a link chosen on a page
(`ButtonForm.address`), for one chosen in a menu or on a bar, and for
`application.launch` (the act `launchAddress`, answered false with the
toolkit never asked). An empty address names none. The trap is each
platform's own refusal: every toolkit refuses such an address in its own way,
and one recorded it as launched before refusing; the host layer decides it
before any toolkit is asked.

## A link opened

A link the application is asked to open - its scheme the head's - goes to one
window by one rule (`LinkInbox`): the window the platform names, where a page
or an arrangement of it hears links; else the one activated last where one
does; else the first. Every page and arrangement of that window that hears
links hears it, the outermost first. A link that comes before any window has
one hearing links - a start the link made, a window still on its way - waits,
in order, and the first turn after one stands gives it (`HostRuntime.openLink`).
Where the application goes on with its last window closed - on a Mac, and in a
browser's page, which stands empty then - a window opens for the link first
(`openLinksInAWindow`).

## Starting

Every host starts in one order (`HostRuntime.start`): what it realizes; the
environment it stands on - the device, the display, the theme, the
application's facts; the values the platform kept, read only once the device
is told, as reading their keys makes the application, which is made knowing
the device; the language's direction, so the tree stands in it from its first
window; the windows - the scenes kept, or the platform's first window; then
the turns - a doorbell, the run loop's, the page's entries. A host gives each
step in its toolkit's terms, and a later start in the same process - Android's
next activity, WinUI's next launch - reads no kept values again.

Before that order, a host whose UI thread is not Apple's main thread - on
Android, GTK, WinUI and the Web - claims the thread it starts on as the UI
thread (`CoreLink.claimUIThread`).

## Kept values

Every host keeps a value as its words, by one rule (`KeptValueWord`): a save
carries no kind, so a value is written as the words of its own kind - true or
false, a number (a whole one whole), words - and read back as the kind of the
key that reads it, which the core asks for by name and kind through the
reader the host gives it as it starts (`CoreLink.readsKept`). An absent entry
returns nil. Words the reader cannot decode return `.nothing`, so the state
can report an unreadable entry without exposing its contents or saving a
replacement.

An integer crosses as a number through 2^53 in magnitude and as decimal
digits beyond it. The store holds the digits in either case. An enum over
`Int` uses the same path. The reader also accepts an integral decimal or
exponent form, moving the point on the digits before checking the local
`Int` range. A fraction that would round to an integer is still a fraction.
Values already rounded by a previous writer have lost that precision.
The rule for numbers on motion channels is independent. The words stand in the platform's own store where it has one -
the preferences on a Mac, on iOS and on Android, read through the
application's context, which outlives every activity.

A host whose platform keeps no store an application can use keeps them in a
file of its own, and one codec says what the file holds (`KeptValuesText`): a
line a key, its name and its words apart by a tab - a tab, a line's end and a
backslash in either escaped, code point by code point, so a combining mark
after one stays apart from its escape - the keys in order, so the same values write the
same file. Where the file stands and how it is read and written is the
host's. The Web keeps the codec's text whole, under one key, in the browser's
storage for its site.

## The platform's first window

Every platform window comes through one road (`HostRuntime.connectWindow`):
the platform's first - the window launch opens takes it - a new one of no
kind, or one it kept. A host connects its first window as it starts, a kept
one or a new one, so the window launch opens is the platform's first and
*File ▸ New* makes one more (core/scenes.md, What the platform hands over). A
host whose windows come after its start - iOS connects its scenes then -
holds its turns until the first comes (`Pump.waitsForFirstWindow`), so the
scene a kept window opens is built with what it kept, never its default first.

## Kept scenes

A host whose platform restores no windows keeps the application's scenes for
its next start itself (`SceneKeeper`), in a store of its own whose text one
codec writes (`KeptScenes`): a line for each scene, then a line for each of
its kept values - by key, in order, the value's kind a letter before its
words - then a line for each of its windows, with its kind and the text of
the value it was opened for where it has them. At the start each window kept
connects before the first render, as its kind for its value, with its
scene's values, which land where the scene opens with it; a window of a kind
no scene declares now is kept no more, and where none comes back the window
launch opens comes. The scenes are kept again whenever the text they write
changes - a scene's value the application keeps, a window opened or closed,
a scene ended - but not once no scene stands: the last scene's end is the
application's, and the next start finds the scenes as they stood before it.

## Restored windows

A platform that restores windows itself - AppKit's restorable state, iOS's
scene sessions - hands each back with what the window kept of itself, its
record (`KeptWindow`): the window's identity, its kind, the text of its
value and the values its scene keeps - every window carries them, since any
may be the one that opens its scene again. One text holds the record, written
by the host layer for every such platform, so a record reads back the same on
each.

Each window restored comes in the moment it comes, as its kind for its value
(`RestoredWindows.accept`): its scene's values land where the scene opens
with it, before its first build, and the host keeps them for the scene
(`SceneValues`, which mirrors the core: a scene standing keeps its own). A
window of a kind no scene declares now, or whose value no longer reads, is
refused, and the host lets it go. A window accepted waits for the window
element it opened, which takes it by its kind and value
(`RestoredWindows.take`) - a kind is one scene's, so it names the scene.

## Typed words

A field holds its words in its case: the program's are written so, and what
a user types is turned into it, then cut past the field's bound to its first
characters that fit, as the contract counts characters (`InputWordsArithmetic.held`,
`InputWordsArithmetic.cut`), and written back as the program's - but not while an
input method still composes them: changed under it, the composition is lost,
so they stand as typed until it commits them (`composing`), which each host
reads from its toolkit's marked text or composing span; a toolkit that asks
before it inserts takes what goes in, in the case and within the bound, in
the same terms (`InputWordsArithmetic.fitting`). A caret and a selection the tree
puts, in characters, reach a toolkit in the units it counts in - UTF-16
units (`InputWordsArithmetic.utf16Selection`) or Unicode scalars
(`InputWordsArithmetic.scalarSelection`, GTK's) - as the units those characters take,
so a character of several units - an emoji, a letter and its mark - is never
split; each end is kept within the words before any arithmetic, as a number
a program hands may be any, and a start past the words selects nothing at
their end. A picker is given its options where they changed, and
its selection only where the tree changed it or the options (`PickerOptions`):
the user's own selection is never argued with.

## A selection told

A field's selection is one value, `TextSelection`: where it starts and how
many characters it holds, counted as a reader counts them. A host's toolkit
counts in its own units, so the selection crosses by the host layer's
arithmetic both ways (`InputWordsArithmetic.utf16Selection`,
`characterSelection(utf16Start:length:in:)`, their scalar twins): an end
inside a character takes the character whole, and each end is held within
the words before any arithmetic (`heldSelection`), as a program hands any
number - `count: .max` selects to the end.

Every toolkit says its selection moved for more than its user's hand: as
the program writes it, as typing moves the caret, on each keystroke of a
composition. `SelectionReports` decides what of that the tree hears, the
same for every host:

```text
  the program writes the selection        told no more; the toolkit saying it back tells nothing
  the user moves it, the words standing   told, held to the words, once
  typing moves the caret                  nothing until the field told its words; then the selection after them
  a composition under way                 nothing - its words are told, no caret in them; what stands as it ends is told, once
```

So a state bound to the selection hears the words' write first and the
selection after it, in one user transaction, and an application's own write
never returns as a user's. The trap is telling the selection the moment the
toolkit says it: mid-typing it stands in words the tree has not heard yet,
and held to the old words it would say a caret one short.

While an input method composes, the field tells its words as they are typed
but no selection, by either road (`wordsTold(_:selection:composing:)`,
`moved`): the caret inside marked words is the method's, and a state bound
to the selection keeps the caret it had. The words are still recorded, so a
commit that keeps the marked words as they stand - no words change - tells
the caret after them as the toolkit says it moved, and one that gives the
composition up, words and caret back, tells nothing. GTK's preedit stands
outside its buffer, so the words a GTK field tells are never composed ones.

## What typing is given

What a field's keyboard and the platform's checking of its words do is read
once from what the tree says (`InputTraits`): spell checking, prediction -
correction goes with it - and the input purpose, which picks the keys a
screen keyboard offers and where capitals go. Plain words are taken as typed:
no capitals, no checking, no correction, no prediction - a login, a code a
user types or a scanner enters. An address takes no capitals; text starts
its sentences in them; the default leaves the platform its own. What the
words are - an address, a number, a link, and signing in's three: a name, a
new password, a one-time code in digits alone - is what the platform fills
them in from (`InputTraits.content`): a name it keeps, a strong password it
makes and keeps, a code it received. Each host tells its toolkit these in its
own terms - a keyboard type and a content type, input flags and autofill
hints, an `autocomplete` token, the text checking a desktop does as the user
types. GNOME and WinUI keep nothing to fill a field in from: their fields
take the keys and the checking alone.

## A field hiding its words

A text field hides its words in the platform's secure field and is a text
field again once they show; a search field never hides them. Whether its words
are hidden may follow a state the host carries, so a host whose toolkit hides
words only in a control of its own swaps the control in place - the element,
its mount and its handle kept, the words and the keyboard carried over - and a
toolkit that hides them in the same control sets it there. Neither switch is
the user's edit: it reports no change of the words and no submission.

## A value in a range

A value a control holds inside a range - a slider's, a stepper's, a progress
bar's - follows one arithmetic on every host (`RangeArithmetic`): the range's
ends stand in order whichever the tree gave first, each within half the reach
of a 32-bit float - so the span is a number to every toolkit: UIKit's slider
counts in floats, and a slider whose span is none draws its thumb at NaN,
which stops the application - and where it gives none
they are the control's kind's - from 0 to a slider's 1, a share, or a
stepper's 100, a count (`RangeArithmetic.ends`, which every host's
registration reads through `ElementValues.ends`); a value past an end stands
at that end, one that is no number at the lower (`RangeArithmetic.clamped`,
which a host's stepper, slider, grid shade and list offset take rather than
their own `min(max(...))` - `RuntimeArchitectureTests` reads their sources);
a step that does not move, or none given, is 1; a share of work past an end stands at that
end, one that is no number at the start; a slider's key moves a hundredth of its range and a page a
tenth; a stepped number is written with as many decimals as its step,
its ends and its value take, so each reads exactly, and no more than six;
and a stepper's step moves only away from the range's end it stands at
(`RangeArithmetic.stepsWay`), its button of that way standing disabled where
the host draws the buttons itself. Where it does, one step moves a whole step
from the value and stops at the range's end (`RangeArithmetic.step(from:)`).
A step lands on the decimals of its step and the value it left
(`RangeArithmetic.landed`): a tenth from 0.2 is 0.3, not what binary arithmetic
adds up to, on every host - a native stepper's report is held there too, and a
number the user typed with more decimals keeps them.

Such a control is written, as its value and its ends apply, by one rule
(`ElementValues.written`): the tree's value where the tree changed the value
or an end, else the value the control shows, so a hand on the thumb or the
buttons is never argued with. A range that moves takes the tree's value
again: the control stood clamped at the old range's end - a state's value
outside it, or one traveling to the value written with the range - and a
range widened over that value shows it rather than the end it stood at.

A stepper shows its steps alone (`ElementValues.shownStep`,
`RangeArithmetic.stepped`). Its presentation is discrete; the channel a state
carries its value on is not. So it shows a step of where its value is headed
- the destination and every step from it within the range - the nearest to
where the channel stands, between there and the destination: never a value
between two steps, one behind where the movement set out, or one past where it
lands; at rest, its value itself. The destination comes with the channel
(`ElementValues.destination`).

## A day and a time

A picker holds a day and a time by one arithmetic on every host
(`CalendarArithmetic`): a day not in the Gregorian calendar - February 31st,
a thirteenth month, a year outside 1 to 9999, which every toolkit's calendar
holds - is refused, and the picker goes on showing the day it had; a zone's
distance from UTC asked on such a day fails with the day (`HostActs.noDay`); a day past the range stands at its end, the range's ends in order
whichever the tree gave first; and a time is its hours, minutes and seconds
added up from midnight around the day, so 25:99 shows as 02:39.

The day asked for and the range are held apart (`HeldDay`): the day shown is
worked out of both, so a range narrowed over the day and widened again shows
the day the state holds, not the end it was pushed to. The user's choice is
asked for as the tree's day is. A toolkit whose own calendar moves its day into a
new range and says so says it as the program writes, and it asks for nothing. An
open calendar that reads its range as it opens closes as the range moves:
Android's would go on offering a day the state no longer takes.

What a picker shows - its list, its calendar, its clock - is opened and
closed by the program and by the user, and only the user's are heard
(`PickerOpening`): the program asks, and the toolkit's next opening or
closing is the echo of that request; the user's closing of what the program
opened is the user's, and heard.

A calendar or a clock that keeps the user's choice until they confirm it took
the choice for the value it was opened for (`PickedValue`: the state the
picker is tied to, and how many times that began anew). Once the picker shows
another - another state's, or another model's - the choice is nobody's, on the
same day as well, where no value moves to say so: the host closes the calendar
as the user would, and whoever hears whether it is open hears this too.

## The log

What a host says for whoever reads its log rather than its screen is one
line a message, begun by `StateUI` and the host's name (`HostLog`), written
where its platform's developers read: Apple's hosts to the system's log and to
standard error (`SystemLog`), WinUI to the debugger's output and to standard
error, GTK to GLib's log, Android to logcat, the Web to the browser's console,
where its standard error goes. Standard error is written as it comes, so a line
stands before whatever went wrong next. From its start (`HostRuntime.start`) a
host's log also hears every complaint the application routes nowhere
(`HostLog.hearComplaints`) - an application's own route stays first.

## Core link

A runtime calls the running core through `CoreLink` alone: a render, a cycle,
an event, an act call and its answer, a user's report, the application's and
the scene's reports, the kept values and the way a turn is posted. The line is the
typed `HostBoundary` SPI. The lane codecs - a channel's lanes read from its
image and written back, a placement run - are arithmetic on values the runtime
already holds, and stay the SPI's.

## Names

An element's name is its stem: `Animator`, `StateChannels`, `PatchIntake`. The
host layer uses the stem; a host prefixes its toolkit to what only it has
(`AppKitFrameClock`). A native subclass keeps its toolkit's class word
(`AppKitScrollView`). Some words are reserved: an **engine** is only
application frame code, a **channel** only a state's, an **animation** one
animated value, a **cycle** only the display cycle, a **report** only a value
the host hands the core with who wrote it - the user, a measurement, an
animation's frame, the program's stop - and an **act** a call the application
makes on a control through its handle or of its application's tier. [The
glossary](../glossary.md) maps every StateUI term to the common one.

## A private value dragged inside a surface

A `LocalDrag<Value>` is one area's identity. Its source holds the Swift value and its surrounding
ZStack receives it. Only the area number crosses in the patch. A source inside another area's
surface starts no local session. The source and receiver can belong to one window alone.

The native drag carries a private format and the source's image. Every toolkit knows where in the
window the pointer is, and the source says that alone (`HeardInput.valueDragged`): nothing is worked
out from where the source stands, so a card a press gives way under, one moved by `.translationX` or
a picture reaching past its frame is dropped under the pointer. The trap: a point rebuilt from the
source's frame and its place in the view counted each of those moves twice on one host or another.
The host subtracts the receiving surface's corner for every report, including after layout or
scrolling - where its toolkit draws it (`NativeElement.cornerAsDrawn`, `drawnFrame`). AppKit's
conversion leaves a layer's drawing out, so there the frame, which counts no transform, is moved as
the surface and everything it is drawn in are. A turn or a scale of the surface is not undone.
The host pairs the source's beginning with the receiver's in one user transaction. A lift accepted inside the surface ends the drag once.
Cancellation, a source leaving or a lift outside clears the receiver's preview.

### One owner of a surface's drop

A surface carries one area number and one handler of its drop, so one owner decides what a lift
does. `onLocalDrop(in:proposing:preview:perform:)` is written over `onLocalDropUpdated(in:_:)`, and
either declared again on the same ZStack replaces the earlier one: its area, its preview and its
perform. The earlier owner hears nothing, so it can leave no preview standing, and two performs
can never follow one lift. The library says so (`UNSUPPORTED_CONTEXT`), as it says of any modifier
left out where it was declared. A decision needs no watcher beside it: its proposal hears every
move and the lift; a cancellation only clears its refusal and its preview, asking the proposal
nothing. Each area takes a ZStack of its own around its sources, since a source's drag goes to the
nearest surface around it and only where that surface is of its own area.

The mounted surface keeps its drop owner. Replacing the area, removing its drop or removing
the surface ends the previous owner's drag during teardown. The same end operation clears
the carried value, the refusal and the preview on cancellation or release. A new binding in
the same area receives the next proposal after the previous binding is cleared. The lift
compares its decision with the last proposal even if the binding has changed.

Each preview claim keeps its clearing action with the area. A shared table holds only the
latest writer's token for each binding location. A claim can clear the value only while
its token matches, so a late cancellation leaves another area's proposal intact.

### A refusal shown by the platform

Where the surface's proposal refuses the value at the point it is dragged to, the platform's own
drag shows it: the surface answers its drag with no operation - GTK's, the browser's and WinUI's
no-drop cursor, UIKit's forbidden mark; AppKit draws a move and no operation alike during the drag,
and a release over a refusal slides the picture back to its source. The proposal runs in the core, so the
answer reaches the host as a member of the surface, `ZStackContract.localDropRefused`, carried by
a state the drag area owns and read by no body: one turn after the move. A surface hearing the
drag alone, with no proposal, takes every value (`LocalDropAnswer.refuses`). Moves go on being
told under a refusal: they come from the same callback that answers, or from the source. Where a
toolkit asks the surface only as the drag moves - GTK - a refusal shown stale stands until the
next move, not one turn.

The end follows what the platform says, by one rule (`LocalDropAnswer.end`): a drop the platform
made is a release, decided at the point; no drop is a cancel - unless the host can tell its user
let go, which AppKit can by the event that ended the drag (a mouse-up; an Escape is a key). So a
release over a point whose refusal is shown a turn stale is decided by the point on AppKit, and
cancelled where the host cannot tell a release from a cancel - UIKit, GTK, the Web, WinUI: the drop
is lost and the user drops again, never a cancel performed. Android marks no refusal: a touch drag
shows its shadow alone.
