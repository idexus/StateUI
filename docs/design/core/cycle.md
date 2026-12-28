# The cycle

Reactive path 2 runs without a render. A carried state lives on an image of
plain bytes that both sides rewrite; once per display frame the host runs a
cycle in the core, the application's engines work over one snapshot, and what
moved crosses back as typed values each way. No build, no diff, no message:
this is why a value nobody could afford to render on can be followed frame by
frame.

```text
  host frame (now, ms)
    |
    |  HostBoundary.report                          the user's changes, by lane
    v
  CycleBoard.cycle(now:reducesMotion:)
    1 READ      every write waiting since the last cycle is latched into the image
    2 WORK OUT  the engines with a reason run, in order, over that one picture
    3 WRITE     the image is published; what moved is marked dirty
    |
    |  HostCycleResult.changes                     ascending state numbers
    v
  host writes the moved values onto its controls
```

## The board

A `CycleBoard` holds one cycle: the images of its states (weakly - a state
belongs to its view) and its engines in running order. There is one board,
on the display's own frame - one clock, one cycle; an engine names no clock,
as there is no other to name.

The board is the UI thread's, as everything it serves is: a handler's write,
the host's report and an engine's arithmetic come one after another on that
thread, so none can tear another and nothing stands behind a lock. The host's
doorbell posts a turn and reads nothing; the turn reads the board on the UI
thread.

An engine is a value in the board's list, not an object the cycle holds beside
it. The cycle takes the engine's closure and its last run out of the list,
runs the closure, and notes what it answered by the engine's number: the
closure reads and writes states, and an engine it disarms or arms moves the
list under it.

The list holds one entry a number, and the cycle finds an engine by its
number. An engine armed under a number the board still holds takes that
entry's place - a differ begun afresh numbers from one again - since an
entry left under the same number would never be found, never run, and stay
armed for ever, the board asking for a cycle with nothing to do.

## Three copies of a value

```text
  image       what the cycle running now works on
  published   the last completed cycle's - what everything outside a cycle reads
  pending     a write made while no cycle runs, waiting to be latched
```

The image is the cycle's alone, from its latch to its publish. A read during
the cycle answers the image, so every engine in one cycle sees one picture. A
read between cycles answers the newest thing this side knows - a pending
write, or else the published copy - so a handler that writes a value and reads
it back gets what it wrote, while the next cycle runs over the picture it
latched. Running the same cycle twice over the same image answers the same
bytes.

A state the host does not carry is read live. On the one thread that runs
handlers and engines alike that is the same picture, and it is what makes
following any state cost nothing extra.

## Where a write lands

A write during a cycle - an engine's, as nothing else runs then - goes into
the image and marks its changed lanes dirty, so the engines after it see it.
Any other write lands between cycles, in the pending slot, and asks the host for
a turn: a write from a task that resumed on the UI thread - after a sleep, or a
post's job (state.md#posting) - or from an application's own callback
has no event, render or act after it to start a cycle, and nothing else would
tell the host it is there.

Each write bumps the value's stamp, even where the bytes are what they already
were: an engine following a value a finger is holding still is entitled to hear
every report. `forcing` marks lanes dirty that a write means even where the bytes
did not move, such as a fresh destination and waiter (channels.md).

Lanes are compared bit for bit, not by number: a value carries what a platform
reported and what arithmetic worked out, where `-0.0` is not `0.0` and a NaN is
itself, and this comparison decides whether anything crosses. Dirty bit n is
lane n; bit 63 means "lane 63 and every lane past it".

## What the host reports

A host's write names the lanes it wrote. Those lanes are laid into the image
and their dirty bits cleared: a lane the host wrote is one the host already has,
and reading it back out would tell the platform what it just said, every frame.

A report made while no cycle runs is the picture as it is told. With no write
waiting it is laid into the image and the published copy together - between
cycles the two are one picture - so a registration made before the next cycle
reads what the host said, and nothing is left for a cycle to latch. Where a
write waits, the report is laid beside it in the pending slot, and the write's
cycle latches both. A report is therefore no reason for a cycle
(`ReportBetweenCyclesTests`).

A report speaks about lanes and never about shape. The shape is the value's
declaration's, so only the named lanes both sides have are laid; a shorter or
longer report leaves the rest of the image standing. Replacing the image would
throw away every lane the report says nothing about - a channel's law, its
waiter, its stop count - and every later write would cross as a whole new
value, which the host reads as a jump. A report naming every lane may change
the value's length, as a text does.

A Swift host reports a channel by its groups of lanes (`HostChannelLaneGroups`): a frame is
value and velocity; aiming, stopping and landing add the destination. The
storage hears the report once the board holds it; a value or a destination
the state refuses (state.md, kept state) it puts back, and the next cycle
hands the host the put-back as any write - a frame of value and velocity is
no new destination and is never refused.

Every report says who made it, a `WriteOrigin`: the user on a control, the
platform measuring, the host's animation, the program's stop. It is said by
whoever reports and never worked out from which lanes moved: the user's alone
runs a conversion's way back (channels.md, the way back). A channel's report
names the frame's time too, and the whole of it - value, destination, speed -
is kept as the channel's sample (channels.md, the sample).

A channel's report leaves every lane written since the host last read it. The
host speaks of the movement it was handed: a travel landing in the frame after a
handler sent the state elsewhere reports the old destination, and a frame
reports a value the program has since snapped away from. Laid, the report would
undo the write and clear its dirty bit, so the host would never hear it - the
state would read the old destination while the control stood clamped at a new
range's end. The write stands, the next cycle hands it over, and the travel
goes on from where the host landed. A text, a plain value or a gesture lays
what it reports.

A state an engine animates takes no report. The host was handed the engine's
frame as a destination under no law (channels.md, the law on the image), so it
lands there and says so: laid, that landing would put the frame over the
destination the author wrote and a still speed over the engine's, and the
engine, reading both back, would stop where it stands.

## The per-frame read

What crosses to the host is what a cycle finished, never the image a cycle is
working on. The per-frame read answers every state with dirty lanes, in
ascending state number - the order is what makes two runs of one cycle write
the same bytes - and clears the bits it answers. A state with no number has
no reader, so its bits are cleared unanswered: left standing, they would keep
the cycle awake and hold the display's clock for good. A read of one state whole
clears nothing: a registration needs the value and where it is going both.
Every read goes through `CarriedImage.crossing()`, which resolves an inherited
law (channels.md).

## A command's own crossing

Writes made between two cycles merge: one pending copy, one mask, and so one
change a state for the host - the last motion written and the last waiter. A
plain write wants exactly that. A command does not. Two movements sent in one
turn to two numbers of one state each name their lanes, their motion and
their waiter, and a stop followed by a movement are two acts in an order.

So a command closes its crossing (`CycleBoard.seal`): what was written to the
image since it was last closed becomes a snapshot of its bytes with the lanes
it named, kept in order on the image (`CarriedImage.sealed`). The executor
seals before a command's first lay, so an earlier plain write crosses by
itself, and after a movement's last, so a later one does. A stop needs none
after it: what follows it travels on from where it stopped either way. The
per-frame read answers a state's sealed
crossings first, in the order they were closed, then what is left - each with
its motion resolved on its own bytes (`crossing(of:)`) - and the host takes
them one after another, each as it takes any change.

A state's crossings are numbered as they close (`CarriedImage.nextCrossing`),
and the host is told each one's number with it (`HostStateChange.crossing`):
one number of a state may cross more than once in a turn, and whoever waits
for what it sent knows which of them brings it
([a change and what it started](channels.md#a-change-and-what-it-started)).

A report from the host leaves standing every lane written and not yet read,
in whatever crossing it waits (`CarriedImage.unread`).

With several movements alive on one image its one completion lane names the
last alone. The image keeps the waiters booked on it (`waiters`), so a
channel that closes answers each of them `.detached`.

The trap is a sort that reorders a state's crossings: the read sorts by the
state's number and then by the order closed (`CommandsInOneTurnCycleTests`).

## A start is a gap

The first cycle, and any cycle after a silence longer than
`EngineCycle.mostElapsedSeconds` (a tenth of a second), is a start. An application that was
asleep has a pile of reports and no elapsed time anybody can act on, and an
engine handed a gap of minutes would move whatever it moves through the wall.
The start moves every engine's clock to now, and an engine with a reason to
run - a write made while nothing was cycling, a render that armed it - runs
over what the start latched, told nought. Its answer is not left to the
frame after: a layout's run of the views a render put in is drawn with them.

A cycle's time never goes back - a drain told a moment before the last frame
keeps the frame's - so it is the time of one clock: the runtime's. A runtime
brings its clock (`HostBoundary.clockStarted`), and the board's time starts
over on it, the next cycle a start; a second runtime in one process, as a
test makes one a case, would otherwise find the board ahead of its clock and
every engine standing still until it caught up.

## Engines

An engine is the application's arithmetic run on the host's frames, written
with `.engine(following:)`, `.engine(tracking:)` or `.engine(animating:)`: the
only code of the application the display cycle runs. What it may
do is narrow on purpose - read states, write states, and say whether it has
more to do. It may not await, ask the host for anything or touch a control,
because it runs inside the frame the platform is drawing. The closure captures
the view by value, so everything it reads that can move is a state and
everything else is a copy of what the render saw; anything it must remember
between cycles lives in a `@State`.

```text
  EngineCycle    the instant, and how long since THIS engine ran (at most 100 ms)
  EngineAnswer   .again - run next cycle, whatever is written; holds the clock
                 .wait  - nothing more until a followed state is written
```

The answer is about work, not movement: an engine counting how long a room has
held still has more to do and moves nothing. Nothing bounds how long an engine
answers `.again`, and one that keeps the display awake for a picture that is not
changing spends battery on nothing.

## What wakes an engine

A write to a state named in `following:` or `tracking:` is the only reason to run, whoever
made it: a handler, a control reporting, another engine. A
state read inside the run and named nowhere wakes nothing - the engine runs
outside every render, so such a read is recorded nowhere, and writing that
state rebuilds nothing and arms nothing. A value the arithmetic needs is
followed, or read in the body and handed over as a local.

What is named says which change wakes it. `$x` names the state: a write of its
destination, an equal one included, and never a frame of where the host shows
it. `.engine(sampling: $x)` follows where it is shown: a sample that changed,
came or went (the state's `PresentationWatch`), and never a destination
written. An engine sampling a state is a consumer of the state's channel while
its element stands (channels.md, a channel's life), and every sample it is
handed in one run is of one frame.

An engine's own write to a state it follows is no reason either: where
everything it follows stands is noted after the run (`EngineEntry.ran`), so
what it changed itself is what it has already seen. The same holds for a
state it samples, whose sample is the host's word and comes after the run.
The image keeps, for the frame, which axes of a host-animated state each engine
wrote (`CarriedImage.writers`, by the engine whose run it is,
`FrameArithmetic.engine`). A sample the host says anew is that engine's own
making, for each thing the engine follows, where every axis that thing asks
of and that changed is one the engine wrote (`CycleBoard.answered`): it is
noted as seen for that engine alone, whichever report of the frame it is - a
movement ended first and the one begun after are both answers to the write
that sent the state elsewhere.

```text
  a watch            the state's own watch asks of every axis, a field's of its
                     one: two engines each sampling and writing its own axis are
                     both answered by one report of the two, each on its own
  another's axis     for an engine following the whole state, an answer that
                     also carries an axis another wrote is no echo: it is stirred
  the later writer   a write takes the changed axes from their earlier writers.
                     An engine owns the axes it writes. A handler's write leaves
                     them unowned, so its answer wakes every interested engine
  the user's hand    said by the user, a report is nobody's echo
  not yet seen       an engine that had not seen the sample before the answer
                     keeps its reason: the answer hides nothing older
  a handler          begun inside an engine's run it writes as itself
  a later frame      its time arriving forgets the writers of the one before
                     (`frame(at:)`): the landing of a movement an engine began,
                     said as the next frame begins and before its cycle, stirs it
  a wide state       each changed value, destination or speed identifies its axis
                     before the image folds its dirty bits. Where axes themselves
                     share the last bit, they are awaited together and unowned
  taken back         a way back refused puts the image back with what it kept
```

An engine records the frame number when its run returns. An engine that
answers `.again` on that frame reads a fresh render's closure on the next
frame. A sampler put off for an answer keeps its turn in the current frame,
including the first frame after a silence resets its elapsed time
(`EngineEchoTests`, `ScrolledFrameCycleTests`).

A render that describes the view again arms the engine once with the new
closure (`rearm`).

```text
  stamp      every write of the state counts, this side's and the host's, equal
             bytes included; on a channel image a write of the destination -
             a frame of value and speed moves the sample's revision instead
  seen       each followed state's stamp as the engine last ran
  stirred    any followed stamp differs from what was seen -> run
  armed      a render described the view since the last run -> run
  awake      the last answer was .again -> run
  asked      armed or stirred, or a write waiting -> a turn runs the cycle at once;
             awake alone waits for the display's frame
```

A turn - a handler run, a page's call answered - runs the cycle only where it
was asked for: a write or an engine armed or stirred is the user's change, and
the followers move on the user's frame. An engine going on of its own is
served by the display's frames alone; a turn running it too would work a frame
out for every input event - 120 a second on a tablet - beside the screen's
own.

A host's report is no write waiting. What a frame's channels answer the
cycle's own writes - a state an engine wrote, landed at once - leaves the board
asking for nothing, so the turn after a frame runs no cycle: a frame is worked
out once, on the display's time, and no engine runs between two frames
(`FrameOrderCycleTests`).

A state's stamp is its storage's own write count plus its image's, because a
value has two homes in its life: the storage, and the image once the host
carries it.

A render that names different states to follow forgets the stamps, so the next
cycle runs over the new list; one naming the same states leaves them, or every
render would be a reason to run.

## Engine order

A cycle runs in this order: the writes are latched and the conversions'
graph carries them to what is derived (channels.md, the graph of
destinations); the readings whose window ended are taken; the animators run -
the engines of `.engine(animating:)` - each on what the frame before left, and
the samples they offer are published together; then every other engine; then
the graph again, for what the engines wrote, and the cycle's picture is
published.

Within each group engines run in ascending priority, ties in the order they
were first registered, so one that reads what another wrote in the same cycle
says a higher number. Each engine of an element is paired with its
predecessor by the order the modifiers appear in, so an `.engine` under an
`if` changes the count, and every engine of that element starts over
(identity-and-diffing.md).

## A frame settles

A cycle's own writes may be a reason for another run: a state one engine
wrote, which another samples or follows and which ran earlier in the order;
what the host's channels answered those writes, told to the core as the cycle
ends. Left for a turn, that reason would work a frame out between two frames
of the display - every animation stepped at a time no frame is shown at.

So the frame settles in rounds (`CycleBoard.cycle(settling:)`), which the
host layer asks for while the core has a reason
([a frame settles](../host/runtime.md#a-frame-settles)):

```text
  the frame's instant   a round runs at the time the frame's cycle ran at, and is
                        told the frame's own count
  what was asked        what was written is latched, the conversions settle, and an
                        engine armed or stirred runs
  one going on          an engine whose answer was `.again` ran on this frame and
                        has the next coming: what stirred it is noted, and it reads
                        it there - it is never run twice on one frame
  published             what a round wrote crosses to the host as a cycle's does
```

An engine that follows what a later one wrote therefore runs in a round of
the same frame, and a chain of engines each sampling what the one before
wrote takes a round a link (`SettlingRoundTests`).

An engine comes in two forms told apart by their label: `.engine(following:)`,
which answers nothing and runs on the cycle after a followed state is written,
however many writes came between, and `.engine(tracking:)`, which answers an
`EngineAnswer` and keeps tracking while it says `.again`.
Swift cannot rank two parameter-pack overloads against each other for a
multi-statement closure; two labels leave it nothing to rank, so both take a
pack. The plain form asks for one state at least - an engine that never
answers and follows nothing would never run again - and the tracking form may
track none.

## State numbers

The host quotes a carried state by a number. It is issued the first time
anything asks - the differ asks as it registers a driven property - and kept on
the image, so it survives every rebuild. Properties are walked in name order,
so numbers follow the walk and two runs of one tree number alike, which is what
lets a test name a state by its number. Numbers start at one. The renderer's
table of numbers holds each image weakly, and an image takes its number out
of the table as it goes. What the board calls on an image after a host write
(`told`) holds the image unowned: holding it strongly, the image would hold
itself, and no carried state would ever go.

The tests share one renderer across a whole run, so they put the numbering back
to a fresh process's before each test that names one; nothing a running interface could
survive, since a value whose number is forgotten while the host still quotes it
would be told about somebody else's movement.

A host's test that writes a patch by hand names its states from the top of the
range down (`handMadeState`), never from one. The core in that process still
holds the application an earlier test set, and the first render the test's host
asks for numbers that application's states anew: a hand-made number among them
would take that state's values onto the test's tree.

## The image

A value lies on the image as little-endian bit patterns, eight bytes a lane, or
as a text's own length and UTF-8 (`ImageBytes`), written by hand because the
library takes nothing of Foundation but `Date`. Lanes are copied whole, as they lie in memory -
little-endian on every platform StateUI runs on, which the compiler checks - so
a layout's run of placements, written every frame, costs a copy rather than a
loop over each byte; a write lays the bytes it worked out once.

## The ticker

`Ticker` is a repeating timer built on `Task.sleep`. Nothing turns a run loop on
Android or Windows, so no timer here hangs off one; `MainActor`'s jobs reach the
UI thread everywhere, and a resume wakes the host (concurrency.md). It is not
named `Timer`, which would clash with the type of that name in an application
that imports Foundation.

The window's diagnostics supply the deadline clock and wait function in tests.
Capture the first deadline synchronously at start. Each subsequent deadline
advances from its predecessor, so the time spent in the callback counts toward
the interval. The test clock advances through each intervening deadline.

```text
  sleep to a deadline        not for a length: each resume is a few ms late,
                             and sleeping for the interval adds every one up
  one run token              start() on a running ticker does nothing; stop()
                             ends the run, and the next start() opens a new
                             one whose token the old loop no longer holds, so
                             returning to a page never leaves two loops
                             counting
  each property a state      `ticks`, `isRunning`, `limit` and the interval
                             are `@State`s of the ticker, so a tick
                             rebuilds the views that read the count and no
                             other, and a run superseded writes none of them
  one thread                 the count, the running flag and the run change
                             together on the UI thread, and a tick's render is
                             asked there
  the last tick stops first  before its closure runs, so the closure can start
                             the next round - start() on a running ticker does
                             nothing, and a stop written after would undo it
  held only through a tick   the loop keeps the ticker weakly while it sleeps,
                             so a ticker ends with whoever holds it - a view's
                             `@State` - with no stop written for it
```

Its values are separate `@State`s - the interval, the limit, the count and the
running flag - so a body reading the count is built again by a tick, and one
reading the flag alone only as the ticker starts or stops. A tick moves the
count, the last one clears the flag too, and `start`, `stop` and `reset` write
both in one turn, so a reader sees the count and the flag of one moment.

A lap that took longer than a whole interval would leave the deadline so far
behind that the missed laps all come due at once, so the next deadline is
measured from now. The test is a whole interval, not merely "the deadline has
passed": a sleep overshoots by the platform's floor, and clamping on that hands
the overshoot to the next lap, one lateness per tick. The interval's floor is a
millisecond: zero or less would never reach ahead of the clock, and the loop
would tick as fast as the UI thread could carry it.
