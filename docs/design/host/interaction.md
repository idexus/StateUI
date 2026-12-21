# The hand over a value

What the user's hand does to a number of a state is the host layer's, once
for every host: the hold, the move under the hand, the rest it is bound
for, the throw. A view says what the hand moves
([views/interaction.md](../views/interaction.md)); the core hands that to
the host as plain values (`HostInteraction`); the host's toolkit
tells the hand; and the sessions (`HandHolds`) write the state's
channel. The core runs none of it.

```text
  toolkit ── a press dragged, a trackpad, a wheel, two fingers
     │
  HandReading / FingersReading / HandRecognition    one stream a gesture,
     │                                              said at a frame's start
  HandHolds ── one hand a number
     │   InteractionAxis        one number's ends, snaps, turn, release
     │   InteractionArithmetic  the numbers every value goes by
     ▼
  StateChannels.hold / release ── the lane under the hand, then sent on
     │
     ├── every control wearing the state draws the same frame
     └── the core hears a report, origin `.user`:
           a value that moved   the channel's sample, the layout's arithmetic
           a destination moved  the state is written: its readers are asked
```

## The hold

A number a hand holds lives in its state's channel
([motion.md](motion.md#a-lane-a-hand-holds)): its lane stands where the
hand holds it, with no speed, and is bound for where it would rest let go
there. So the value under the hand is the channel's sample - what a layout's
arithmetic, an engine sampling the state and every control wearing the
state read alike - and the state's own value is the rest: with snaps, the
snap nearest, written only as the hand passes halfway between two; with
none, the value itself inside its range, written as the hand moves, as a
slider's is.

The hand takes a number where the last frame showed it - not where its run
would stand by now - so what the user pressed stays under the hand; a run
under way stops there for that lane, and the lanes beside it travel on. One
hand holds a number: across every view and window, a second hand on a number
another holds moves nothing of it (`HandHolds.take`), and takes it
once the first lets go. A view that leaves the tree lets go of what its hand
held.

What the hand says is said at a frame's start (`FramedHands`), so the lane
moves once a frame however often the toolkit tells the hand, and the frame
that hears a move draws it. What a toolkit tells as no number - a move that
is not finite, a scale of nought - moves nothing.

## One number

`InteractionAxis` is one value of the program with the arithmetic of where
it may stand: its ends - an infinity for none - its snaps, its turn where it
comes round, which way it grows, and its release. Snaps are a list, lowest
first - one turn's where the number comes round, repeated a turn on and
back about where it stands - or every multiple of a step, worked out about
where it stands and never listed, so a number with no range has snaps with
no end. Of two snaps as near, the one the hand was going toward is taken,
the lower for a hand standing still.

A magnification is worked on by its logarithm (`toHand`, `fromHand`): the
fingers' spread adds to it, its ends give past them, a snap is nearest and a
throw carries by the logarithm, so spreading and pinching act alike.

## The arithmetic

`InteractionArithmetic` holds the numbers every value goes by, with no
runtime behind them:

```text
  overreach  0.75   the most a value gives past an end, in its units
  throwing   50     how fast a hand lets go to throw, points a second
  shortest   80     the shortest a throw slows in, milliseconds
  settled    0.5    how near its rest a value is there already, points
  notch      100    how far a wheel's notch moves a value with no snaps
```

A magnification's unit of logarithm counts as a hundred points, and a
rotation's unit as its degrees, by which either is judged thrown or settled.

## Past an end

Past an end of a number that does not come round, the number gives less and
less, back as forth (`given`, `pulled`): half as far as the hand at first,
never three quarters of a unit past the end, so no hand carries everything
away - a unit of the value, so a value a point a unit gives under a point. The two are each other's inverse, so a hand coming back the way it
went brings the number back onto the end where it left it. A number that
comes round has no end; a number with no range gives nothing.

## The unit

How far the hand travels for one unit of a number is the input's
`InteractionUnit`:

```text
  .points(n)        n points
  .containerLength  the element's own length along the hand's way
  .frontItem        as far as the element's layout draws its front view
                    for a unit there (`HostLayoutProgram.frontItemUnit`)
```

The length is read at each move, never kept, so a window grown under the
hand keeps a page a screen. The front view is asked of the element's layout
program, whose arithmetic alone knows it
([views/layout.md](../views/layout.md#the-hand)); an element
running none has no such unit, and neither does a room not measured yet -
the hand moves nothing of it then, and throws nothing.

## A swipe

A swiping hand (`.swipe`) moves a number one snap at most, either way from
the snap nearest where it took it (`reach(about:)`), however far it goes: a
trackpad's flick is some 1500 points of the platform's own speeding up, and
a scroll of cards would be through a deck in one. Held past its reach the
number stands on the snap there; let go thrown, it rests on the next of its
three snaps the throw's way; let go still, on the nearest of them.

Its unit is measured once, as the hand takes the number, as the layout
would rest on the snap it took it at, and kept while the hand holds it: a
view that goes out quickly and slows would otherwise quicken the hand as it
slows. A wheel's notch swipes alike - one snap from where the number rests -
and the notches that come while it travels wait for it.

## Two fingers

Two fingers move every number a magnification or a rotation moves, at once,
beside the hand their middle carries ([runtime.md](runtime.md#two-fingers-over-a-layout)):
a magnification by the logarithm of how far they spread, a rotation a unit
every `degreesPerUnit` they turn, clockwise on. Let go, they go on together.
A view held by itself keeps the hand, and the fingers move nothing.

## Letting go

Every number a gesture lets go at once is resolved together
(`HandHolds.letGo`), a run a state:

```text
  release        where it rests                       how it goes on
  .projected(m)  where the throw would end, the snap  thrown, or approaching
                 nearest there                        where too slow to throw
  .nearest(m)    the snap nearest where it was left   approaching under m
  .stay          the nearest allowed value            there at once
```

A throw carries the hand's speed on by the release's motion - eased, the
speed for its length over how steeply its curve sets out; a glide or a
spring, as `cubicOut` of its length does - inside the range of a number
that does not come round. A hand slower than `throwing` throws nothing. A
number with no snaps rests where its throw ends.

The numbers let go at once set out together as one run of their state's
channel, each from where the hand left it at its hand's speed, under one
law whatever order they were declared in: a throw's where one is thrown,
else the approach of the longest way, which the others arrive within. A
number that stays, or stands on its rest already, is put there at once, so
it travels nowhere while the others do. The channel says the run as the
user's: the state is written where each number rests before any moves.

A hand taken away is no letting go
([a hand taken away](#a-hand-taken-away)).

## Coming onto where it rests

A number let go comes onto the next snap - the one nearest, or the next a
slow throw reaches, none between - no slower than its state's motion moves
a unit (`InteractionAxis.continuation(_:to:under:)`). Let go still, thrown back, or by a hand
whose throw would reach that snap later than the motion at a unit a length,
it approaches under the release's motion - `.nearest`'s own, else the
state's - over as much of the motion's length as the way left is of a unit,
the whole of it at most (`InteractionArithmetic.share`): 0.4 left of 300 ms is
120 ms on the motion's curve; a spring's response is cut alike and sets out
at the hand's speed toward the snap. A whole motion for a short way would
crawl, and a slow throw would drift onto it; and a value a point a unit - a
panel - comes onto a snap sixty points off in the motion's own length, as a
write of the program would send it, never sixty of them.

A throw that gets there sooner sets out at the hand's speed and keeps its
release's motion: a spring settles there as springs do; an eased motion
goes on as a glide no longer than twice its length, so it sets out at the
hand's speed exactly and slows onto the snap - a motion of fixed length
would cover a long throw faster than the hand let go of it; a glide flies
as itself, its `longest` the longest. The two meet where they take the same
time, so a quicker hand never lands later, and a throw never goes back
against the hand.

## A wheel's notch

A wheel turned notch by notch is no hand: a notch moves a number no
distance, but steps it to the next snap the way it turned, from where the
number is going - so notches turned faster than it travels step on from
there - under its state's own motion, keeping the speed it has. A number
that comes round is stepped a turn on past its last snap; one that does not
is held to its ends. A number with no snaps is moved as a hand going a
hundred points would move it, inside its range. A number a hand holds keeps
it.

## A write of the program

A write of the program naming a lane a hand holds meets the hand by the
value's `programWrites`. The channel compares the lanes the write names, not
the state: a write of another number of the same state leaves the hand its
own, and both travel beside each other.

```text
  .interrupt     the lane written is the program's, traveling from under
                 the hand; what the gesture says of it until it ends moves
                 nothing, and the next gesture moves it again; the
                 gesture's other numbers stay under the hand
  .deferLatest   the hand keeps the lane: the state is going where the
                 program sent it at once, the lane stays under the hand and
                 names no rest over it; let go - or taken away - it travels
                 where the program sent it last, under the state's own
                 motion, and that write's waiter is answered by that run
```

A gesture is one hand's, or two fingers': a hold remembers which took it.
A write takes exactly the lanes it writes, from whichever gesture holds
them - two fingers spreading and turning a light table turn on while the
program sends the zoom, the hand panning it holds on, and two fingers that
held nothing move their own number from their first report - and what a
write took is forgotten as the gesture that held it begins or is over, so
the sessions keep nothing of a view no hand is on.

A state whose value is another model's now is no write the hand may wait for
(`HostStateChange.renewed`): every lane a hand holds of it is taken, under
either policy - the gesture began on a model the state no longer holds, and
what it says until it ends moves nothing of the new one
(core/state.md#an-observable-model).

## A state an engine animates

A state an engine of the application animates is one movement, the
engine's ([an engine that animates](../core/channels.md#an-engine-that-animates)),
and the core takes no report of the user's for it - so no hand moves it. A
view's program naming one of its numbers is refused for that number, and
said once (`HandHolds.axes`): the hand, the wheel and two fingers
take the program's other states as ever. An engine taking a state over as
its law crosses takes every lane a hand holds of it, under either policy, as
a renewed value does (`StateChannels.receive`), and ends what the host
walked of it where it stands - a movement a waiting hand held back is
answered `.superseded`, as a run the engine takes is
(`StateChannel.yieldToTheEngine`); what the gesture says until it ends moves
nothing of it.

## A hand taken away

A gesture ends two ways: the hand lets go, or it is taken away - and a
taking is no letting go. Who takes it decides how a number it held goes on:

```text
  who takes it                         the number held
  the platform - its cancel, a         let go with no speed: no throw, onto the rest
  capture lost, its window gone        it was bound for, by its release's approach
  a write of the program               the numbers written are the program's; the hand
                                       holds its others on
  an engine taking its state over      every number of that state is the engine's; the
                                       hand holds its others on
  its program described again          a number it moves no longer goes where it was bound
  its element leaving the tree         what its hand held goes where it was bound
```

The platform's taking still has the view's program to resolve a rest by
(`HandHolds.letGo`, the velocity nought whatever the hand had). A
write of the program and an engine send on the numbers they take
themselves. A program described again and an element leaving have no
program to resolve a rest by any more, so the number goes where its channel
says it was bound, under its state's own motion (`cancel`). A hand that waits
for the program (`.deferLatest`) goes where the program sent the number,
taken away as let go.

What a view holds of its own ends alike, whoever takes it: a press's effect
lets go; a view the hand carried comes back to its place with no speed and
is never dismissed, however far it was taken; a pan tells `cancelled` and
is no swipe; a pinch and a turn end with no speed; a button's press goes
out and taps nothing.

A taking is told once. An end of nothing under way says nothing, so a
platform telling a cancel and a lost capture of one touch ends it once, and
an end with no beginning is none. A run taken away while the platform's
goes on - its view stopped being a target on the way
([a disabled branch](runtime.md#a-disabled-branch),
[a view drawn at no size](runtime.md#a-view-drawn-at-no-size)) - ends at
the first step heard after, and is marked (`MountedElement.takenAway`, a
`HeardGesture` each): nothing more of it is heard, though the view be a
target again, until the run's own end or the next beginning closes the
mark. A program's write marks the hand the same way in the sessions
(`lost`).

The trap is a cancel read as a release with the hand's speed. A system
gesture taking the touch in the middle of a swipe would throw the run on,
or dismiss a card the user never let go.

## One gesture taking another's touch

Which gesture a touch becomes is each platform's recognizers' to decide;
what follows of the decision is the same on every host:

- A pan beginning on a view takes its press: the press goes out, and its
  lift over the view taps nothing.
- A hand taking the touch over a layout - once it moves the run, or holds a
  view - takes every press under way in the views it holds
  (`takePresses`): a button's goes out, and a view's own press lets its
  effect go where it last stood (`FramedPress.takenAway`), the rest of
  that press being nobody's. A press on the very element the hand is over
  keeps its effect: the two are one touch on one view.
- A native scroller taking the touch is the platform's cancel of the
  press, by the same road.
- A view's own press and its drag go on together, each over its own
  numbers of the view's presentation - the press's `values`, the drag's
  move - so a press shrinks a view the hand carries, and one of the two
  taken away leaves the other.
- A number is one hand's ([the hold](#the-hold)): another view's hand on
  it moves nothing, and a hand on another number of the same state moves
  its own.
- A view a layout places that the hand already holds by itself - its long
  press came - keeps the hand: the layout claims none of its moves, even
  one along its own way (`placesAHeldView`). The trap: a toolkit that shows
  a layout the touches of its views first (Android's listener, the Web's
  bubbling) tells the layout the first move; claimed there along its way, it
  turned nothing and took the touch from the held icon, which stood lifted
  under a hand that had gone. A toolkit that gives a touch to one of two
  pans as it begins (UIKit, AppKit) asks the same rule whose the first move
  is (`takesHand(first:)`): a layout's pan that began by its own way took
  the touch, and the held view's pan, failed, heard neither its moves nor
  its lift - the icon stood lifted, and the layout, placing a held view,
  turned no more.

## The ways a hand takes from the page

A platform whose page pans a touch by itself is told ahead, before any move,
which ways it must leave to the view: the Web's `touch-action`. The host
layer says them once, `handTakesWay`: the ways the element's numbers move,
and those of its own drag where it begins by its first move - at once or
directionally. A long press's drag adds none: the page pans the touch until
the press has stood its time, as a list of such rows scrolls.

The trap is a drag left out. A card taken up and down by its own
directional drag, inside a run turned across, said no way of its own, and
the Web let the page pan it up and down: a fast page refused the pan in time,
but Safari on an iPhone with no JIT began its own pan first, cancelled the
touch, and the card never moved.

## A view's own press and drag

What the hand does to a view itself - its press's offset, its drag's hold -
is one thing kept on the view's element, `HandOffsetSprings`, and read by
whoever places the view:

```text
  a layout program places it     LayoutProgramPresentation lays it over the
                                 child's place
  nothing of the kind does       the element lays it over its own transform
                                 (MountedElement.drawingTransform)
```

Over a place, a press's offset moves the child's target: a child of no body
stands there at once, and a body following its layout is carried by that
move as by any other of its place, so it lags behind the press and springs
back with no motion added for it. A hold is exact: the child is shown as it
was when the hand took it, its middle moved as far as the hand has gone,
whatever its place does meanwhile - a new order, the layout's parameters
traveling - and ranked over every other child, the others ranked anew
where that would pass the highest rank an integer holds. Let go, a body
sets out from where it was shown at the hand's speed; a child of no body is
at its place at once; a hand taken away gives it no speed.

The element is told the hand took it by its drag, and let it go, by
`ViewContract.heldChanged` - `true` as the drag takes it, after the long press
where it begins so; `false` once as it is lifted, taken away or thrown, or as
its drag leaves it under the hand, the lift then telling nothing more - only
where it hears it, which a declared `.dragging` state does. A view that comes
to hear it while the hand holds it - its Dragging declared mid-drag - is told
`true` as the message that made it so applies; one that heard it already, by
an author's `.onEvent`, sees no new listener and is told nothing until the
next drag ([views/styles.md](../views/styles.md#what-the-user-does)). The hand's moves between tell
nothing (`toldHeld`). What an element tells as a message applies waits for the
message's end, as every handler raised then does (`MountedTree.raise`).
A view disabled while held shows its Disabled state, which comes first, and
the hand ends at its next step, cancelled: a view that is no target hears no
more of what began on it ([a disabled branch](runtime.md#a-disabled-branch)).

Over its own transform the offset is the outer layer - the view's own move
turned and scaled by it - and a frame that changed it draws the view by the
property every host already presents on a frame (`presentFrame`), so no
host draws a press of its own.

A press is told as often as the toolkit tells it and asked of its effect
once a frame, of where it last stood (`FramedPress`): how far it has gone
since it went down, and how fast, by the reading every gesture's speed is
read by. An element answering a press listens for `Hearing.presses`, which
a host hears as it hears a tap's press and tells with no tap.

A drag is recognized by the element's own hand (`HandReading`, the view's
`HostDrag`): its values' way claims a first move first, then the view's own
drag by how it begins - at once any move, directional one its axis leads, a
long press by the frames once the press stood its time. What it does not
take is left to whatever stands behind the view.

A drag that begins takes the press it began from, as a pan does
(`dragTakesThePress`): the view held under the hand is let go with no tap -
neither the tap its press would make nor one its toolkit tells after it -
whether it moved or not. A view lifted by a long press and let go where it
stood is put down, not opened. The press's own effect goes on with the drag;
only its tap is taken, until the next press begins.

A trackpad's fingers are a hand too, resting where the pointer stands: the
host gives that point as the hand begins (`onTrackpad`), and a view's own
drag takes them by their first move along it, as it takes a press - a card
pushed up by two fingers follows them, and their lift throws it as a press's
lift does. Resting fingers are no press: they hold no long press, however
long they rest, and a view lifted by a long press waits for a press. A
page that tells the fingers as a wheel - the Web's, a stream of steps with
no beginning or end - tells where the pointer stands with each step: the
first along the view's drag holds the view (`HandReading.wheel`), the steps
carry it, and the wheel standing still, or its momentum fading, lets it go
as a lift - the momentum after it swallowed, a push after that a wheel of
its own, whose first step says again whose it is. That momentum is the
window's to swallow, not the view's (`HostRuntime.wheelMomentum`): a card
thrown away leaves the next one under the pointer, which the momentum
would else take and throw too - a deck closing card after card. Its steps
are read at their own times (`HeardInput.wheel(_:point:at:)`, the platform's
time where it tells one): the card's leaving keeps the page busy, the steps
behind it are heard late, and read at their arrival they stood a gap apart
that ended the momentum, the next card taken by what was still its throw.

## A press with a spring of its own

A press that says a spring (`HostPress.spring` - the elastic press's) is not
drawn where its effect answers but on its way there (`HandOffset`): what
the effect answers is where the view is bound, and what is laid over the
view is a body behind it - the solver every layout's children move by,
carried by each move of the answer, stepped on the frames the hand's pace
holds open until it rests. The frame a press goes down shows the view as it
was; a lift binds it for its place, and it comes back the same way. Under
less motion, and for a press with no spring, the answer is what is drawn.

A view the hand held and no layout program places comes back by the same
solver: let go, it sets out from where the hand left it at the hand's speed
on the body it is - the one it says itself, else its layout's for every
child - and is at its place at once where it is none.

## Where the hand is measured

A view the hand takes moves under it, and so does a view drawn by the state
its hand moves. A toolkit that told the hand's moves in that view's own
space would tell less and less as the view came after the hand - the view
trailing the finger, never under it. So a hand is measured in a space it
does not move (`MountedElement.handSpace`): the view of the layout whose
program places the view, else the view above it. Every host reads its
recognizer there - how far the hand has gone, and how fast it lifts - and
the first move that decides whose the hand is.

## A layout's view in the hand

A custom layout stands each of its views in a holder, which its program
places and which lets input through to the view. The view is what the user
presses and what says the press and the drag, so the host reads the two as
one: an element standing first in such a holder is placed by the holder's
layout, at the holder's place among its children (`programPlacing`). Its
press's offset and its drag's hold are laid over the holder's place; the
layout's two fingers stand still while one of its views is held; and where
the layout listens (`itemDragUpdated`) it is told of the hand - its phase,
where it is in the layout's room, its speed, how long it has stood still,
and which view.

Where the hand is, is where the holder stood as the hand took it and where
the press stands in the view, measured from the view's other edge where the
run is mirrored - as the layout's arithmetic reads its room - and gone only
as far as the view's drag takes it: a view taken up and down is told with no
way across, and its speed that way alone. What the layout makes of it - the
item the view is over - goes the way the view went. The view under the hand
is the host's to show.

## A view thrown away

A drag that says a dismissal lets its view go in one of two ways. At the
lift the host layer asks its rule (`MountedElement.dismissed(by:gone:velocity:)`):
of the ways the rule names, the one the view went furthest - how far it
stands from where the hand took it, plus what the rule's law carries a throw
at the hand's speed - and whether that passes the threshold. Both are read
along the drag's orientations as the user sees them, so a layout mirrored right to
left is thrown the way the hand went. A view short of it is let go as any
dragged view is.

```text
   dragging ──lift, past the rule──▶ dismissing ──wholly out──▶ awaiting handlers
      ▲                                  │                           │
      └────────── a press ───────────────┘            every run ended, the view
            (caught where it stands,                   still standing ──▶ returning
             nothing told)                             the view removed ──▶ finished
```

Dismissing is one finite operation on the view's own presentation
(`DismissalFlight`, its effect `.outside(direction)`): the view goes on
from where the hand left it at the hand's speed, its way out no slower than
the room's length in the law's time, until none of it stands in the room -
its layout's room for a view a program places, else the room of what holds
it, each read off the frame its host reports (`readsOwnFrame` is true for a
view saying a dismissal and for what holds one), or the room of the nearest
view above that cuts what it holds where that one draws beyond its own
([out of sight](motion.md#out-of-sight)). A layout's view is measured
from its place at rest, not from where it is shown under the hand. A room
nothing laid out gives no pace, and the operation ends once the law's time
has run twice: it always ends. The element stays active and keeps its place
in its layout; a press on it catches it where it stands, the operation ends
interrupted, and nothing is told - moved, the hand has the view from there;
lifted still, the view goes back.

Out, the element raises `ViewContract.dismissed` - the way it went and the
hand's speed - and a layout's view also tells its layout
(`LayoutContract.itemDismissed`, with its place among the layout's
views). Each is dispatched with `ended:`
([an event that says when its runs ended](../core/runs.md#an-event-that-says-when-its-runs-ended)),
and the element waits for both: it hears nothing meanwhile and asks no
frame. A handler that removes what the view shows takes the element out of
the tree, and that is the end - nothing is shown leaving a second time.
Where every run has ended and the element still stands - no handler, a gate
that let the event go, an error, a handler that kept the item - the view
comes back to its place: by its layout's bodies, or as a body of its own.

## A program described again

A program is compared as the values it is: described again alike, nothing
is told and nothing under a hand moves. One that changed is told whole, and
the sessions keep what it still moves: a number the program moves no longer,
or by another input, is let go as a hand taken away, once - the others stay
under the hand, whatever else of them changed, a range or snaps read anew
at the next move.
