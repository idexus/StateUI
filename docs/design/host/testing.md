# An application's tests

`StateUITesting` is what an application's tests import to show a page and use
it as its user does: a window found by what automation knows a view by, acts a
user makes, and reads of what a view holds. It stands on the host layer's
driving - a driver (`HostDriver`) and the acts it does - which every host's
conformance suite drives its toolkit through, so what a test does on a window
is what a host's driver does on its toolkit. It links no conformance suite.

## A window with no toolkit

Ending an application resets its motion law. A test window ends the
previous registration before setting its own law, even on the first
launch. The driver registers the application with that law in place.

A stack, on one line or wrapping, a grid and a `ZStack` place their children by the
host layer's arithmetic, as every host does. An inset chain stands its views by its one operation
(`insetChainPlaces`), and an arrangement its insets and its pages by another
(`arrangementPlaces`). A declaration among a view's children - a
word of the scroll edge, a toolbar's group - takes no place and no gap.

A `TestWindow` uses StateUI's core and the host layer without a platform
toolkit. A layout program measures its children through the same
`TestPlacement` that sizes the rest of the tree. Before the first placement,
each container already measures its descendants using the window's
`TestLayout` measurements and the proposed size. A leaf without a supplied
measurement has no intrinsic size. The page hears it is shown as a
host's window tells it (`ShownWindow`), so what it does on appearing
is done as the window opens; and a user's act is the report a
host makes of it - a click the button's `clicked`, words typed the field's
`textChanged` with its words, a switch turned its `toggled` with the value
it turned to, a tap the host layer's hearing of one - by the view, or the
nearest view around it hearing taps, as a toolkit hands a click up to the view
listening for it, and none past a control. The window acts as the
user can, no further: an act the window cannot make of a view - one its
contract does not take - fails naming the view, and so does one the user
cannot make, on a view in a disabled branch or words into a read-only field,
saying why; words typed are held as the field holds them, in its case and to
its bound, by the host layer's one rule (`InputWordsArithmetic.held`); a slider's
thumb let go past an end stands at that end, and one at no number is no
slide (`RangeArithmetic.clamped`); a stepper takes
a step its buttons take (`RangeArithmetic.step`), none past an end; a day is
one its calendar offers and a time one a clock shows (`CalendarArithmetic`);
a color keeps its opacity only where the picker chooses it
(`ColorChoiceArithmetic.reported`); and the keyboard moved to a view leaves the last,
each element following the focus told where it now is, as a host tells it.
A question or a
file the page asks for is answered by the window's script where its
configuration gives one (`TestResponses`), else as a host answers an act it
cannot perform. One window stands at a time, as the core runs one application; a new
window closes the last (`HostDriver.close`), whose views are found no more.

Its views stand where the host layer places them, as a host's do. A
stack's and a ZStack's children travel to their places on the window's
clock (`TravelingPlaces`): what a patch moved under its layout's law, else
the application's; what a resized room moved arrives at once, and so does a
child given its first place. A child on its way lays out what it holds at
the size it is bound for, and what it holds moves with it. A layout's program
places its children, and every other view its child, at once. A view stands
at a place in its holder's coordinates, and its corner in the window is
worked out as it is read, so a frame read on the way is where it stands. A
view whose frame the page reads says where it stands on the display's
frames, as a host's does (`FrameFollowers`): a place on its way, which no
arrangement of the window follows, and the place it lands at. In the
parent's space a frame is that place in its holder. The window runs no
entry: a view joining a layout stands at its place, with no fade, no
declared transition and no shared presentation coming to it.

## Closing a window

`TestWindow.close()` begins one teardown and waits for it. The renderer lets
go of the application and its tree, cancels the runs owned by that tree and
starts its disappearing and destroying handlers. The driver's window closes
and its controls leave. Replacing a window and releasing the last window
begin the same teardown; an explicit close can await it. A window records
the application registration it started, so its late cleanup cannot close
a later window, even when the tests reuse one driver.

The wait follows that teardown's tasks, including cancelled owned runs and
lifecycle work, rather than a global count of runs. Unrelated work does not
hold it. A second close waits for the same teardown. The wait fails after
ten seconds if cleanup has not finished, and respects cancellation of the
waiting task; neither failure opens the closed window again. Deinitializing
a window begins cleanup but cannot wait for asynchronous handlers. Tests
that inspect their effects call `close()` explicitly.

A driver keeps draining its toolkit and the UI thread's jobs after closure
while the test waits, without rendering another page. A closed host offers
no controls or new host acts to the handlers: an awaited host act fails
with `StateUIError.notPerformed`, and one with no waiter is diagnosed and
left out. Cleanup that needs those must finish before the host is closed.

## A close asked for

`TestWindow.requestClose()` asks as the window's user does and answers whether
the window closed, so it waits for the pages' answer. The asking runs no
handler of its own between the pages' answers - its tasks hop from one to the
next - so neither the runs begun since the request nor a quiet turn say it is
over: an answer that takes a few turns of the UI thread came after the request
returned, and the request said the window stayed (a run on Linux and under
the thread sanitizer showed it). The core counts each asking from the request
to the close or the refusal (`HostBoundary.closeBeingAsked`), and the request
waits until none is under way: in a window a clock winds by flushing, with no
time passing - an answer that waits for time fails the request by name rather
than answering that the window stayed - and in one that runs its own frames by
settling within the patience. The count belongs to a standing scene, so a
question left by a window closed holds no later window's request.

## The acts a window offers

A test's window offers the acts it does and no others: its own `UserAction`, the
part of the driver's acts that the window performs with no toolkit. An act the
window cannot do is no name to write, rather than a failure at run time; a
host's driver does every act of the driver's, which the window's map onto.
A test makes an act by its name - `.activate`, `.type("Ada")` - and never
takes one apart: `UserAction` is a value whose acts are its static members,
equal where they do the same, so an act the window comes to offer changes no
test. The list the window itself goes through whole is the value's own kind,
closed inside the module: a new act fails to build until the window names it,
maps it onto the driver's and `UserActionTests` does it to a view.
A choice is made by the words the user sees - a picker's options - which the
window finds once among them and hands the driver as their place; words the
picker does not offer, or offers twice, fail naming them.

## A view found as automation finds it

A test finds a view by its `accessibilityIdentifier` - the handle automation
finds it by, stable across renders - or by the handle the page pins on it
(`Control.places`, read at each use). A
found view is a query, not a mounted element: it is found again each time it
is used, so it stays the same view while the page builds again around it,
and a view no view is - or one two views are - is a failure naming it, never
a guess.

## An act and its work

An act is done once its work is: the runs it began - the handlers it raised,
the work they began through a gate - to the last one's end, then the frames
they asked for, a second of them on the window's own clock, the UI thread's
work run between the steps. Every run is numbered as it begins and knows the
run it descends from (`HandlerRun.origin`, runs.md), so the window waits on
the runs descending from one begun after the mark it took before the act
(`HostBoundary.runsUnderWay(since:)`) and on nothing descending from a run
begun before - a service the page began as it appeared runs on, and the work
it starts while the act runs is its own: neither holds the act. The handlers
an act raises descend from no run of the test's, whatever task the test acts
from - a task through a gate too - as every handler the host begins (runs.md,
`Renderer.start`). A run the
act began still under way after the window's patience, ten
seconds, fails the act, naming how many stand: a wait is bounded, and a run
meant to outlive its act belongs to the page's appearing. The window's own
start waits a second of frames alone. `motionLaw: .none` makes a change show at
once, where a test reads what it changed with no frames of motion between;
the default motion animates as the application's does.

## A handler that throws

An act fails by what its own work threw. The core keeps what a handler threw
and nobody caught with the origin of the run it threw in (`HandlerFailures`,
from `Renderer.report`), once a test's window asked
(`HostBoundary.keepHandlerFailures()`); an application's own process never
asks and keeps none. The window takes what the runs descending from one
begun after its mark threw (`HostBoundary.takeHandlerFailures(since:)`) -
the same runs the act's wait counts - and fails as a test fails, naming the
act:

```text
  perform(_:)           the mark before the act     fails once its work is done
  send(_:)              the mark before the first   the flush or the advance
                        act sent                    that ran the handler fails
```

So an action that throws fails its act - a `CancellationError` excepted - as does a handler the action's write
raised; a question the window's configuration does not answer - `confirm`, an
alert - throws in the action asking it, and fails the act the same way, the
refusal naming the act asked for; a script's mismatch fails the act with the
action's errors taken in the same step, said together. Each error is said once, and the native driver’s global record drops earlier failures when read. The page's own work - its
appearing, a service it began, its farewell - descends from no act: its
error fails no opening, no act and no closing, and a later window hears
nothing of an earlier one's. A host's window (`TestWindow(driver:)`) keeps
the rule through `performNow(_:)`.

The toolkitless driver runs inside its window’s `WindowDiagnostics` task
local. Its handlers inherit that record, including teardown work. Taking
the failures since a step’s mark leaves earlier errors available to
`checkForUnhandledErrors()`. The renderer reports uncaught handler errors to that same window as
`Complaint.Code.handlerFailed`, including errors during teardown; a `CancellationError` ends its run quietly and
is reported nowhere (`Renderer.report`).
The complaint buffer sees each report before
global logging removes duplicates. Detached work outside the window’s
tasks has no window to report to. Explicit close checks expected replies,
outstanding handler errors and unacknowledged coded complaints after
teardown. Each expectation consumes one index in the window's history.
`HANDLER_FAILED` is checked through the handler queue alone so an error
already reported by an action is never reported by close as well.

## A clock wound by hand

A window given a `TestClock` runs no frame of its own. Debounced handlers
and tickers started under its diagnostics share the ordered delay queue.
Closing the window cancels pending delays before another window can reuse
the clock. The clock is the
application's face of the one time source a driver's frames already read -
the host layer's clock a conformance case winds (`HostDriver.start(clock:)`)
- so there is no second clock: `advance(by:step:)` moves that source and runs
a display frame at each step, a last, shorter one for what is left, and
never back. The window mounts its page moving no time. A window
without a driver of its own places its views again at each display frame, so
a frame travels with the size and margin it is given, and a child a change
moved within its stack travels with the clock.

```text
  send(_:)        the act is done to the view; nothing is waited for
  flush()         the work ready runs and its patch lands, at the present time
  advance(by:)    time moves a step, a frame at it, the work it raised, and again
```

`flush()` turns the runtime while a turn has anything to do
(`HostBoundary.wantsTurn`) or a resumed handler has not run yet
(`HostBoundary.resumesWaiting`), and stops after two quiet turns. It runs
no display frame, so a movement begun stands where it began and an engine
asking for its next frame waits for the clock; work that keeps coming at
one time fails the flush after a thousand turns. A frame is flushed before
and after, so what an act raised is on the page when its time comes and
what the frame raised - a movement's end, the handler waiting on it - has
run when `advance` returns.

The same window record carries a test clock's delay function. Debounce waits
in its normal cancellable gate. Before advancing, the clock flushes sent
input. It visits pending deadlines in time and registration order, flushing
each before the next, then runs the scheduled display frame. Application
sleeps remain independent.

One clock winds one window: a second window on a clock whose window stands
is refused, where an ordinary new window closes the last. A clock whose
window closed advances nothing and says so, and closing waits for the
page's lifecycle work alone - it moves no time to see an animation out.
`perform(_:)` waits by running frames, so in a window wound by hand it
refuses and names `send(_:)`. The trap is reading time off the wall: a
window with a clock never does, and a test of it never sleeps.

## A wake still landing

A handler resumed does not run at once: its task is queued again and runs in
its own turn, which on a busy machine comes many turns of the test later. The
library counts each handler it resumes until it runs again
(`HostBoundary.resumesWaiting`), and the clock counts the sleepers it wakes the
same way - at a deadline, as a later input cancels one, as the window closes -
lowering the count first thing as each runs (`TestClock.wakesPending`). A
flush is not at rest while either count stands, so an advance returns with
every debounced handler and every tick it woke already run. A turn spent
waiting for a resume to land is not work that keeps coming with no time
passing: the flush's bound of turns leaves it out, and ten seconds bound it
instead, after which the flush fails, saying a handler resumed never ran
again.

A test's own double stands outside both counts. Where a page waits on a
continuation the test resumes - a door it opens - the act itself opens the
door and waits for what stood there, so `perform(_:)` waits for the work:
`HandlerFailureTests.testAnErrorOfThePagesServiceFailsNoAct`, whose door opens
late on purpose, so reading too early fails on a quiet machine too.

## A press in phases

`pressDown(at:)`, `drag(to:)`, `lift` and `cancelPress` are one press
told as a host's toolkit tells it: down, its moves, let go or taken away.
With no toolkit the window reads them by the host layer's own recognition -
a drag (`DragRecognition`), the hand over a layout (`HandRecognition`) - with
no distance to pass first, so the first move is the drag's. What the view
listens for (`MountedElement.hearing`) says what a press becomes:

```text
  pressDown   the pointer's press; the hand's beginning over a layout
  drag        the pointer's move; a pan's start and its moves; the hand's moves
  lift        the pan's and the hand's end, the pointer's release; never
              moved, the view's tap or a button's click
  cancel      the pan's and the hand's end as cancelled; no release, no tap
```

A point is the view's own, in the rectangle its layout put it in: a
transform the drag itself changes moves no point, which is what every
host's driver measures in. A pan's speed is the host layer's
(`GestureVelocity`) from the frame clock, so on a clock wound by hand a test
gives the hand its speed by the time it lets pass between two moves. One
press stands at a time, a move and a lift are a press's own view's, and a
view that listens for no press takes none - each a failure naming the
view. A host's driver takes the first three through its toolkit's input;
a press taken away is the window's alone until a host's driver can tell
its toolkit one.

A view carrying a value to its surface (`dragValue(_:in:)`,
`MountedElement.localDropTarget`) goes down though it listens for no press,
and let go where it went down it is still the view's click. Moved from there
it is the drag of the value, which a host begins where the view and its
surface stand. A window with no `TestLayout` places no view, so it refuses
the move - a failure naming the view, its surface and the frames missing -
and ends the press as cancelled: the lift after it finds no press, and clicks
nothing. One with a `TestLayout` places its views and carries the drag: let
go on its surface the drag lands, beyond it the host cancels it
(`LocalDropAnswer.lands`), and `TestElement.drag(to:at:)` says which.

## What a view presents

`TestElement.presentation()` reads how the view stands now as the host
layer worked it out: its opacity, how its transform draws it
(`MountedElement.drawingTransform` - `scale` over `scaleX` and `scaleY`),
whether the hand reaches it, and how assistive technology meets it. A
property a movement carries reads where the movement has got to, while the
state holds where it is going. The window's views take every movement
the host layer can animate (`ToolkitlessView.animates`), so a property described anew
under a motion stands where it has got to as well, and a movement's waiter is
answered on the frame that ends it. It is no proof of a platform's pixels: a
host's own tests and the conformance cases prove those.

A `TestViewID` is the view's place, the keys from the window's
root down, and `generation` the mounting standing there. A view taken off
the page presents nothing under its id; one the page names with `.id(_:)`
shown again answers under the same id with another generation, and any
other is a new view with a new id - the differ's rule, not the window's
([identity](../core/identity-and-diffing.md)).

## A list's rows

A list in a window with no toolkit holds its rows as a platform's
collection does (`TestCollection`): it fills its room from the first row
shown, each row standing at what it measures, taken by the host layer's
rule for a cell (`ItemHolders.contentSize`) - its own height, or the
measure a test gives its identifier (`TestLayout.measure`). A row is
measured once it is built, so the first pass stands every row at the
estimate and the next at its measure; the window's turns settle it. A row
that measures nought - a text no measure sizes, as the model has no
fonts - stands at the room the items last took, the estimate before any,
so a list of many still shows a few: and a frame read in such a row says
it stands at an estimate and what would measure it, rather than handing
an invented size on. Cells are reused: one still showing a row keeps it,
one whose row left is given a row coming into view, and the rest end
showing - the host layer's `hold` lets a cell's last entry go.

The entries stand in rows as the host layer sets a collection with no
sections out (`ItemsSpans`, `TestRows`): a list's spacing before each row,
a grid's columns side by side - as many as hold its narrowest width - each
entry as wide as its columns, a header or a footer across them all. A row
is as tall as its tallest entry. A program's scroll goes through the host
layer as a host's does (`ItemHolders.scroll(to:alignment:answering:)`):
each pass stands the item where its alignment says
(`ScrollAlignment.place`), from the rows' measures and the estimate of
those not built, the window starting at the first row wholly past that
place, and the caller resumes once a cell shows the item (`laidOut`).
With a `TestLayout`, only the assigned frame gives a list room. A list
without a place or with a zero dimension releases its cells. It still
processes entry changes and cancels a scroll whose target disappears.
A pending scroll keeps its first row and offset until the list has room
or the request is cancelled. Without a `TestLayout`, the requested
dimensions supply the viewport. The scroll axis still needs a length.
An unspecified cross dimension lets the window build rows without
assigning frames.
For `.nearest`, every measurement pass uses the first row and offset from
before the request, including passes that wait for a cell to be built.

A click on a passive part of a row gives the list the keyboard. The window
passes the row's identity and the click count to `ItemHolders.userTapped`.
The nearest control or tap handler keeps its own input. Headers and footers
are outside the set of items.
A focused list handles bare keys through `ItemHolders.userPressed` before
the window tries its shortcuts. When the selection moves beyond the visible
items, the window lays out the new rows before the test reads them.
Keyboard reveal and visibility reports both require positive overlap between
the item's frame and the uncovered viewport. A cell held for measurement
can lie entirely outside it.

## What a view holds

A read names a contract member - `TextElementContract.text`,
`ToggleElementContract.isOn` - and answers the member's own type: what the view
holds as the window shows it, the branch's `isEnabled` included, and nil
where it holds none.

## The same test on every host

A window stands on a driver: with no toolkit the window's own, on a host its
conformance driver, which acts on the toolkit's controls and reads them back.
Each host's suite walks a window through its driver (`TestWindowWalk`) - a
click counted, words typed and a switch turned reaching their states, a view
found by its handle - so a test reads alike on every host and with no toolkit. A
host's suite runs its tests in its own loop, on its UI thread, so the walk
acts and settles there: the driver's steps turn the host's loop, and the
work an act began runs in them.
