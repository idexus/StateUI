# Motion in the runtime

How a runtime animates: one animator advances every animation, one channel per
bound state feeds every control tied to it, and the animations a patch
describes are keyed by element and property. The timing laws are the core's,
`MotionLawArithmetic`; [the runtime](runtime.md) draws where these elements sit in a
frame. Of a moving value's three owners
([architecture](../architecture.md#a-moving-value-has-three-owners)) this is
the second: where a value stands on a frame, its speed and its runs are owned
here and nowhere else.

## One animator

A value is animated by `Animator` alone. Every running animation is an
`Animation`: where each lane began, where it is going, its starting speed, its
timing and when it began. An animation is pure: its position is
`MotionLawArithmetic` at the time handed in, so a hand-wound clock reproduces every
frame. One advance moves every animation in `AnimationTarget` order - states
by number, then described properties by element and property, then layout
places by element - so two runs of the same frame write in the same order. An
animation that arrives leaves the animator, and where the user asks for less
motion every animation arrives at once, at its destination.

## State channels

A host-carried `@State` has one channel, whatever number of controls are bound
to it. No control keeps its own copy of the animated value, so every bound
control stands at the same value and turns toward a new destination with the
same speed on the same frame. A control that joins mid-animation joins at the
value where the channel stands.

The channel is its consumers' together: every control showing the state, and
every element sampling it with no property (`HostPatch.consumed`).
A state with no consumer has no channel - a value read for it is the state's
own. When the last consumer lets go the channel goes at once, its runs with
it, and says nothing: the core counted the same consumers and answers whoever
awaited a movement `.detached`. The count is settled as a message is applied
whole (`StateChannels.settle`, at the outermost `MountedTree.apply`), so a
consumer that leaves one element for another in one message keeps the channel
where it stands.

A run's waiter is answered once, with how the run ended
(`HostMotionResult`): it traveled there; it was put there at once - there
already, under a motion that does not animate, with less motion asked for; a
newer destination, a written value or the user's hand took its lanes; a stop
ended it. When the user takes the value on a control that reports it, the
animation stops where the user holds it and its waiter hears `.superseded`.
Every report the channel makes says who moved it: the user's take, the
program's stop, the animation otherwise.

## A channel lane by lane

A channel travels in runs: the lanes one change sent on together, each run an
animation of its own in the animator (`AnimationTarget.state(_:run:)`) with
the waiter that change brought. A change names its lanes by their dirty bits,
so a write of some lanes - a new destination, a value written, a speed -
takes those lanes out of the runs they travel in, where they stand, and
leaves the rest of each run going on its own clock: a phase of two axes
turned by the hand while the program moves its zoom keeps both movements
whole. A run cut short answers its waiter once and travels on with the
lanes it keeps, its animation narrowed to them; the laws work lane by lane,
so narrowing changes no frame. A stop or a user's take of the whole channel
ends every run; one of a single lane - an axis's stop, a hand holding one
lane - ends only that lane's part, the rest going on. A write of every lane is one run, as a whole value's write is, and the channel
says itself once a frame however many runs moved.

## A lane a hand holds

A hand over a value holds a lane of its state's channel
(`StateChannel.hold`, [the hand over a value](interaction.md)): the lane
leaves the run it traveled in - which goes on with the lanes it keeps - and
stands where the hand holds it, with no speed, bound for where it would rest.
The channel says it as the user's: a frame where only the value moved, the
whole position where the destination did, so the state is written a snap
at a time and never a frame at a time. Let go (`release`), the lanes set
out from where the hand left them, each at its speed, as one run under the
law the release gives, said as the user's too; a lane let go with no hold
before it - a wheel's notch - leaves its run there.

A write of the program naming a held lane asks whoever holds it to let go
first (`StateChannels.interrupts`), and then lands as on any lane, traveling
from under the hand. A lane whose hand waits is kept instead: the channel
holds what the program sent it (`deferred`) - where, under which motion, and
that write's waiter, a record a lane - and shows it as the destination. A
later write of a lane replaces its record, and the write it took the lane
from is answered at once, as a run cut short is: `.superseded`, or `.stopped`
where a stop let the lane go; the lanes that write keeps wait on, with nobody
left to answer. Once the
hand lets go, each write sets out under its own motion, the lanes of one
write together as one run that answers its waiter: two writes of two lanes
made in one turn part as they would on free lanes. A stop ends the runs of
the lanes no hand holds.

## A control on one lane

A property bound to a field that is an axis of a state of several numbers
wears one lane of that state's channel (`HostStateAttachment.lane`): a slider on
`$table.zoom` beside a layout on `$table` is a consumer of the layout's
channel, not of one of its own.

```text
  the channel                 known by the state whole: a property wearing a lane never
                              replaces the channel's own binding, and a channel a lane
                              opened first is opened whole
  what the property shows     that lane of the channel's value and of where it is going
                              (HostStateAttachment.worn(of:))
  the user's change           takes that lane alone where the user put it, as the user's:
                              the run it traveled in goes on with the lanes it keeps
  how fast it goes            that lane of the run it travels in
```

So a write of the field, a hand on it and the thumb showing it are one
movement, frame for frame, and a write of another field leaves the thumb
where it stands. No host reads a lane itself: each asks the element for the
property's value, and the element picks the lane.

## A stop

The program stops a state's movement by a change that raises the state's stop
counter. What else the change names says which lanes stop:

```text
  the counter alone                 every lane no hand holds stops where it stands now,
                                    and is bound for there
  the counter and lanes' values     those lanes alone stop, put where the change says they
                                    stand; every other lane travels on, and a hand keeps
                                    the lanes it holds
```

The core sends the second form: it stops a state where its views last stood,
after the state took that value, so the lanes land on what the state holds
and no other ([stopping](../core/channels.md#stopping)). A run a stop cuts
short answers its waiter `.stopped` once and goes on with the lanes it keeps.

A movement and a stop sent in one turn reach the host as two changes, in the
order sent ([a command's own crossing](../core/cycle.md#a-commands-own-crossing)):
a movement sent and then stopped begins and is stopped in the same frame,
where it set out, and a stop followed by a movement stops the first and sets
the second out. A movement waiting under a hand that defers the program's
writes has no run to cut: a stop of its lane answers it `.stopped`, and the
lane stays under the hand, which sends it where it will as it lets go.

## Described motion

A patch can describe how a property of an element moves to its new value.
`HostPatch.properties` stays the committed value; `DescribedMotions` owns only
the value drawn on the current frame, keyed by element and property. A new
animation of a property starts from where the running one stands, with its
speed.

A value moves as numeric lanes and only within one shape: a number, a list of
numbers of one length, a color, or a structure whose kind and parts stay the
same - a gradient moves its geometry, stops and colors, never its kind or
stop count. A brush property moves only between two colors or two well-formed
brushes of one shape; anything else snaps. A themed value never moves.

When exactly one end of a color change is fully transparent, the animator
keeps the visible end's RGB and moves only alpha. This applies to a color
channel and to each color in a property, including individual gradient stops.
When a fade interrupts a blend, the color on screen supplies RGB and its
previous RGB velocity is discarded. The property or channel still lands on
the exact declared value, including any RGB hidden by zero alpha. Two visible
endpoints retain ordinary component interpolation.

## Where a described change starts

A described change starts no animation, and the property is put at its target
at once, where no motion is said or the one said does not animate, where less
motion is asked for, where the property has no value to start from or stands
at the target already, where its toolkit does not animate it
(`NativeElement.animates`), and where nothing animates the one value to the
other (`DescribedMotions.receive`).

Where a property starts is `standingValue`: the value an animation of it
draws, else the toolkit's, else the tree's, else the value a property nothing
says stands at - no margin, no turn, a scale of one. A size nothing asked for
has none: its first concrete value is put there at once, and no zero is made
up for it to grow from.

## A change and what it started

A render may carry presentation changes
([the core's half](../core/channels.md#a-change-and-what-it-started)). The
host layer keeps one group for each (`PresentationChanges`, the tree's
`changes`), and no host adds to it:

```text
  before the patch    each change finds its view by its place, as it stands now
                      none, or one that left: `applied` answered false, `settled` `.notPresented`
                      else a group opens on that view's mount
                      a view the render brings - a handler of the render made the change there, or
                      the tree has nothing mounted yet - opens its group as it is made
  the patch applied   a property set moving on that mount or under it joins every open group
                      each element under it the patch says something of is remembered
  after the patch     the group takes the runs born since the render before, of the numbers its
                      writes sent and its view shows now
                      `applied` is answered; a group whose patch reached nothing settles at once
  a later patch       a number on its way that the view shows no more is let go of, and the group is
                      interrupted: whoever shows the state on carries it for itself
  the layout pass     a place that sets out, or the entry of a view given its first place, joins
                      the groups whose patch reached that element or the one holding it
  a frame ends        what arranged since the last is remembered no more
                      the second frame after the patch, nothing is
  a member ends       at rest: nothing said of it
                      otherwise - another destination for the same property, place or state, a stop,
                      its element released - the group is interrupted; an element released as its
                      exit ended ends as that exit did, at rest where it came to its end
  a view is dropped   declaring an exit nothing draws there, or one the budget takes none of in:
                      the open groups are interrupted, the movement born and ended in one step
  the last one ends   `settled` is answered, `.settled` or `.interrupted`, once the frame that
                      rests it is shown and its readings told, as a movement is - with the next
                      frame where anything reads a frame
```

A member is a described motion - a property the patch moved under the
view's motion, an entry's numbers and a kept exit's among them - or a place
on its way (`TravelingLayouts`), a run of a state's channel, or the way of one child
of a custom layout to the place its program puts it. Each tells its birth and its end
(`born`, `ended`), which is all a group hears. A kept exit's numbers are born as the
patch drops the view, so the view that left is waited for until its exit
lands ([a view kept as it leaves](tree.md#a-view-kept-as-it-leaves)); how
the exit ended is said before the element is released (`exitEnds`), so its
numbers end as it did and not as a view that merely left.

A place sets out in the toolkit's layout pass, after the patch is applied
and the group has answered `applied`. So a group keeps a layout window: the
elements its patch reached, each until the layout placing it has arranged.
What is born in a layout pass joins by that - the cause, not the time - so
an arrangement belongs to the patches that waited for it: a later patch's
pass moves nothing of an earlier change, and two patches one pass placed
both have its movements. The window is over once nothing is left to
arrange, or with the second display frame after the patch: a toolkit that
lays out after its frame's callback has done so by then
(`PresentationChanges.layoutWindow`). A group settles only once its window
is over, and holds the frame clock until then.

A state's write reaches its channel in the core's cycle, and a turn runs
the cycle before it renders: the run is born before the render that carries
the change. So the channels tell every run's birth and end
(`StateChannels.watching`), a group takes the runs of its numbers born since
the render before once its patch is applied, and one born later - of a channel
the render itself attached, or of what it sent - within the group's window. A state shown by no
view under the handle's is no part of the change, whoever wrote it.

A change says which numbers of a state its writes sent (`HostSentState.lanes`), the tree
which of them the view shows (`MountedTree.shownLanes(of:under:)`), and a run which travel
in it, so a group takes the runs of its own numbers alone, and in each keeps those of them
still traveling (`Group.runs`): another number of the same state goes its own way beside
them, whoever sent it - in the same run too, where two plain writes of one turn crossed
together. A run cut short ends for the numbers taken out of it, which interrupts the
change that sent them, and goes on for the others, which that change goes on waiting for.
A value the state had already sends nothing. The states converted from one a change writes
are sent with it.

What the view shows is asked once the patch is applied (`takeNumbers`, as the group
closes): a view the change brings shows its numbers then, and one it takes away shows them
no more, though another beside goes on showing them. What has yet to cross as the render
leaves - sent by its build, or by a handler it ran - goes by a run yet to come
(`HostSentState.lanesToCome`): the group waits for its birth, or for the channel's word that
it landed at once.

A layout's program moves views no run tells of: each goes to its place on its own way
([bodies](layout.md#bodies)), and may set out with no parameter moving, or go on past
their end. The group waits for the ways its change started, each a member of its own by
its number ([a way waited for](layout.md#a-way-waited-for)) - never for the layout whole,
nor for its parameters, which somebody else may keep moving:

- another description puts views elsewhere: as the program is asked, the layout says
  which (`PresentationChanges.described`). The changes whose patch described it, until it
  is asked once (`Group.descriptions`), wait for the way of each; one that waited for such
  a view's way before is interrupted, as by any movement sent elsewhere. A view the
  description leaves where it was going interrupts nobody. The same description built
  again, its motion having set out from another place, is no other, and neither is a room
  that moves beside it: a description is measured in the room the last frame stood in;
- numbers the change sent arrived - their run at its end, at once, by an engine, or as a
  hand let go: the views they carried along in each layout they run, or sent off by where
  their motion set out (`MountedElement.ways(sentBy:)`), come on behind, and are waited for,
  looked at once as the arrival is shown (`childrenFollow`). Those numbers sent on
  meanwhile by something else, and putting such a view elsewhere, interrupt the change as
  they would its run; a view they leave where it was going goes there;
- a view gone before it came to its place never comes: interrupted, but where the change's
  own description took it away. A layout in a room of
  nothing keeps its ways, which end in their own time.

A way ends as the part of its view's movement that was its own does, though the view's
place goes on: a view following a place that somebody else keeps moving is never at rest,
and a change that waited for it to stand would wait for ever.

The layout's own `settled` event is
told by its rest ([at rest](layout.md#at-rest)) and by nothing of a change: it is the
layout's, heard whether or not anybody made a change, and once however many did.

Two movements of a state have no run while they last. One an engine of the
application's makes crosses as a value each frame
([an engine that animates](../core/channels.md#an-engine-that-animates)): the group
notes the destination the engine was handed (`CoreLink.engineMovement(of:)`) and
waits until the engine finishes it - `finish()` says so, never a value that happens
to stand there - interrupted where it is sent elsewhere or stopped, or its engine
goes. It has no end the group is told of, and an engine stopped between frames may
leave no frame to come: so it is looked at whenever what is shown was read - after a
frame, a render and a turn's drain alike (`PresentationChanges.answer`) - and a change
waits for no frame that nothing holds the clock for.

The other a hand holds back: a program's write of a number it holds waits until the
hand lets go. The channel numbers each such write among its runs and tells what
becomes of it (`StateRunNews`): it waits, it goes on as a run, or it is over -
arrived as the hand let go, superseded by the next write, stopped, or its state shown
by nobody. So a group waits for each number of a state by itself, a free one arrived
or not, and takes the run the held one goes on as.

Where anything reads a frame, a change is answered with the frame after the one that
rested it (`PresentationChanges.deliver`): the last place or size is laid out by the
toolkit in a pass of its own, and the next frame finds it laid out and read on every host,
so what the handler that awaited the change reads stands where the change left it. A
frame alone answers there: a turn between the two may come before the toolkit's pass. The
pass itself is no sign to answer by: WinUI tells of one before it laid out what the frame
moved, a page of UIKit's before the views deeper in it are laid out.

What is born as a later patch is applied joins that patch's groups alone:
the movement a later write starts in place of a member is that write's own,
so new animations never prolong an old wait. A movement running since
before a change opened is no member of it.

The trap is finding the view after the patch. A change may remove the very
view it names; the group holds its mount from before.

## What travels

A host moves frame by frame only what its views present and whose values
travel: `TravelingProperties` names them, element type by element type - a
view's opacity, background, size and transform; a rectangle's corners; a
label's size and color of type; a layout's padding and spacing;
a shape's fill and stroke; a window's place. A host's element answers
`animates(_:)` from it, and the host layer then animates the value and hands
it each frame's. Every other pair arrives at once, rather than
keeping a motion alive that nothing shows: a host that answers no pair
animates nothing, however the tree asks.

What a moved value asks of the elements around it is the host layer's too
([one frame](runtime.md#one-frame)): a window's frame and the bar colors
its visible path declares are the window's chrome, which the host composes
again on the frames that move them (`WindowChrome.follows`).

## Layout motion

A layout works out where each child goes; `TravelingLayouts` decides where the
child stands on the way. Why an arrangement happens decides everything:

- A patch reached the layout since its last arrangement: it holds something
  different - a row inserted, a card grown - and its children animate to their
  new places, under the layout's own motion or else the application's. A child
  that joins enters ([a view that enters](#a-view-that-enters)).
- A bound member chose a child's place anew on a frame - its alignment, its
  cell (`MountedElement.placeChoiceProperties`), set as the state stands: the
  layout drawing the child holds something different, as a patch's would be,
  and the child travels there under the same motion. A direction a patch
  turned carries every layout under the turned one alike.
- No patch: the room itself is moving - a window resized, a sidebar dragged, a
  bound size on its own lane - and every child follows exactly, because a
  child that glides after the user's own hand is late on every frame. A
  layout whose own width changed is this case even with a patch: its width is
  its parent's to say. The language's direction turning lays the tree out
  where it now stands.
- A size moved by itself on a frame - under a hand, on its own way - and a patch
  came too, as a body reading that size has one beside every move of it: a child
  whose place moved along that side no further than the size did goes with it at
  once; what moved further, or stands elsewhere among the others - and what stands
  after one that does - the patch sent, and it travels, as does all of the other side.
  Reading a state never changes how the size bound to it moves a layout. The
  element tells every layout around it how far each side stands from where it was
  placed, nought where it came back
  (`MountedElement.carryLayouts`, `TravelingPlaces.carry`), up to one stating that
  side itself, for the next layout pass alone: WinUI and the Web leave out a layout
  whose children stand as they did, and say when a window's pass is over (`passEnded`).
  Asking such a layout to arrange instead is no road: WinUI ended the pass of a
  layout measuring its children as a layout cycle.
- The first arrangement arrives: the first thing anyone sees is the thing itself.

`TravelingPlaces` decides it once for every child as an arrangement begins;
a width that moved by more than half a point is a new width.

A size a child states for itself arrives while its place animates: a stated
size is either still or already animating on its own. What reads a frame
under the layout changes none of this: a reader of `\.layoutFrame` hears
where a child is going, once
([two rectangles](runtime.md#two-rectangles)). The same place asked for
again keeps its running animation, and a new place bends a running one from
where it has reached, at its speed. Layout motion holds each child's view
weakly: a view the tree dropped is not kept alive for its place. A child its
layout hides stops where it stood (`TravelingPlaces.hide`), and takes the
place it is shown at next at once: where it was last seen is no place to set
out from.

## A child that is a body

A child comes onto its place as its body says where it has one - its own
(`ViewContract.layoutBody`), else what its layout says for every child
(`LayoutElementContract.layoutBodies`); the element resolves it into what a layout
reads of it (`LayoutValues.body`), so every host, placing through
`TravelingPlaces`, places a body with no code of its own. Where neither
says one, the arrangement above stands.

```text
                      a patch moved its place          its place moved otherwise
  no body said        the layout's motion              arrives
  .none               arrives                          arrives
  .onChange(s)        travels on the spring s          arrives
  .followsLayout(s)   travels on the spring s          travels on the spring s
```

`TravelingLayouts.arrangement(of:said:resized:among:)` is the rule.
A body's spring is the child's law whatever the layout's own motion - a
layout told to move nothing still brings a body onto its place - and the
place travels by the one animation a place has (`AnimationTarget.placed`):
a new place bends it from where it has reached, at its speed, which is all
following a moving place is. A body answering a change arrives where its
layout's own width changed, as every child does; one following its place
travels then too. Less motion arrives.

An element running a layout program resolves a child's body the same way -
its own, its layout's, and a spring answering a change where the layout
says none ([bodies](layout.md#bodies)). Such a view is a body of that
layout alone: the holder the program places gives the view the holder's
own room, and reads no body of it - a body in both would spring twice.

The trap is two movers of one place: a body's spring beside the layout's
motion would each take the child part of the way. A child has one law for
its place, chosen once as it is placed.

## A place jumping as its room moves

A layout program's place follows its room at once as the room moves by
itself - but a place that jumps travels there, on its body's spring, from
where it was shown, as a change's would (`PlaceJump`,
`LayoutProgramPresentation.take(room:)`): one put further than the room
moved on that axis, past half a point - two fields side by side become one
under the other - and any place at all where the room moved by one big step,
past a hundred points on an axis in a frame - a window maximized or turned.
A hand dragging a window's edge moves its room a few points a frame, and the
places following it stand where they go. A room that did not move is no
jump: the program's parameters moving its places are their own motion.

A stack's, a grid's and a wrapping row's children keep the rule above - every
child follows its room exactly: a paragraph wrapping anew moves what stands
under it by a line on every step of a live resize, which no room's step
explains.

## A room the safe area turned

The content at an inset chain's end turns the same way where it, or a view
on its path, turns an edge it ignores (`MountedElement.ignoredEdgeTurned`):
the chain's first inset lays out again, and - only where the sides the content
runs under among those something stands on turn - the content and its rows
arrive with the clearance its scroller keeps. An edge nothing covers, one a
view on the path ignored already, or a turn back before the chain is placed
again moves nothing, and the chain's motion goes on as it would: a turn back
withdraws the arrival (`TravelingLayouts.underlapTurned`). Otherwise a chain's
holders travel as every layout does: each begins its arrangement and places in
the room it is bound for.

The content's place arrives because the depth its scroller keeps clear turns
at once: were the place to travel while the depth turned at once, the first
row would drop by the inset's depth and travel back. The turn is told as the
patch carrying it is applied, before its layout arranges, and waits for the
arrangement that places each view: neither another patch nor a toolkit's
report of a pass ends it. Android lays out a frame later, after the switch's
own patch; an iPad's split lays its panes out a pass after its page reports
one - a turn let go at either was gone before its places were taken. A view
gone takes its turn with it (`TravelingLayouts.remove(mount:)`).

A room - a page, a popover - whose content turns an edge it ignores lays out
again the same way, told by the host layer whatever the content is
(`MountedElement.ignoredEdgeTurned`): a stack asks its toolkit for a layout of
its own as its properties change, but a list, the platform's own view, asks
none, and stayed under the bars it was let out from.

## A sidebar sliding

A host whose toolkit moves a sidebar view's pane by itself - the detail beside it
laid out once at its end width - slides the sidebar on the runtime's frames
instead (`SidebarSlides`): how far it has come, 0 hidden and 1 shown, over
320 milliseconds - the Web's columns' time - slowing as it arrives either
way, the pane that wide each frame and the detail
taking every width between, as a sidebar beside its detail slides where the
toolkit lays out as it goes. The sidebar's page stands at its whole width, its
trailing edge at the pane's. A slide turned back bends from where it stands,
and with less motion it arrives at once. One frame moves a slide at most 50
milliseconds' way: a frame coming later - the first ones of a page measured
at new widths - slows the slide rather than skipping it. A split not placed
yet stands at once: a window opens with its sidebar where it is.

Where the toolkit slides the sidebar itself but gives the detail its end
width at once, the slide follows the toolkit's own motion and keeps its
time - never slowed, as the toolkit's sidebar is not - and the detail's
page stands as far from its edge as the sidebar has come. One split's slide
is a `SidebarSlide`: the width its column last stood at, where it is going,
and three steps a host fills in with its toolkit's calls - as it begins, at
each frame the pane's width and the page's, and where it rests. A toggle
asked while it slides turns it back from where it is going, not from where
the toolkit last stood. A split leaving the tree takes its slide with it:
the tree tells the runtime the element left, and the slide stops where it
stands, telling nothing more, whatever host showed it.

While a sidebar slides, the page beside it follows the slide live: every
box is laid out frame by frame where the room stands, as it always is, and
only a text is different. Its box grows from the one it stood in to the one
it will rest in with the slide's progress (`TravelingLayouts.roomProgress`,
`boundSize`) - never measured at the widths between, so a row grows smoothly
rather than by whole lines - and its words are laid out once, as the slide
sets out, in that resting box, framed in the growing box and cut by it
(`TravelingLayouts.bindWords(under:restingAt:)`); the words box shown differs
from the box the layout sees while the room travels, and is one with it at
rest, when the words are let go. A host finds the resting boxes as the slide
sets out by laying the page out once in the room it will rest in, and back in
its own before anything draws. That room is the split's as it stands now,
less what the sidebar's column took of it as it last stood shown or folded
(`DetailRoom`) - never the detail's own width remembered: a window resized
while the sidebar was folded leaves that behind, and the boxes would grow
toward a room the page never reaches. A bound text's box follows the
room's progress, which nothing a layout measured knows: each step of the
progress, and the words let go, tell each bound text and the layouts above
it to measure again - a size made at one progress answers for no other, and
a row kept at the height its caption had beside the sidebar would stand so
after the caption came back to one line. A button holding content stands no words: its
content's boxes follow the room as any. A sidebar sliding over the detail
changes none of the detail's room and binds nothing: a page that comes as it
slides away - a menu closing as it picks - has stood nowhere, and bound it
would grow from no box at all in a room no frame lays out again.

## Words on the way

A child that lays out words - a text, a button or a toggle (`NodeType.laidOutWords`,
`LayoutValues.words`) - has them laid out once while its place travels:
measured as its place sets out at the width it is bound for (`natural`),
they keep that size the whole way, standing in the box as the box stands
that frame by their anchor (`WordsOnTheWay`) - 0 at the box's start, a half
in its middle, 1 at its end, across and down; a text's by its alignment, the
start its reading's, a button's in the middle. New words show at once, laid
out where the box is bound. The box travels its own size, never widened for
its words. A box that is drawn - a button's, a text's ground - cuts what
stands past it; a text drawing no box stands its view at its words' frame
instead (`LayoutValues.cutsWords`), so its words stand whole while its box,
the place a layout reads, travels on. A size within half a point of
where it is bound takes it at once: one digit for another moves a text's box
less, and a box a hair short of its words, or a spring overshooting a
narrower one, would leave them standing in the box itself, where a toolkit
breaks them onto a line the box cuts. The anchor travels as two lanes
more of the place's animation, so an alignment changed under a law moves
the words from the old anchor to the new one while the box stands still. A
room that then moves by itself - a grid's columns or a padding traveling on
their own - takes the box at once, as it always does, and the words go on to
their anchor at the pace they set out at, measured again for each new box; a
patch saying no motion ends the turn. Words are measured standing by
themselves - their frame taken away for the read and handed back after it - as
a toolkit asked while they stand in a frame answers the frame's size, and a
box bent on its way, or a room moving by itself, would lay them out on the
frame's last lines.
The frame (`PlacedView.wordsFrame`) stands in the child's own coordinates
while it travels and is taken away at every end - an arrival, a rest, a
hide, a leave - when the child stands its words itself again. It is handed
with each place of the box on the way, even where it is the same, as what
it reaches past the box follows the box; nil is handed only over a frame,
so a child standing still is told nothing. While the frame stands, what the
words reach past the box stands in the view's own room around them - its
padding or insets - so a reading taken on the way sees it there; a test
about the room a view stands with reads it once the place lands.
Inside a block of several lines each line keeps the alignment it stands at
natively: an alignment changed moves the block, the lines' own places
jump.

A view whose words cannot stand in such a frame - a button's words beside
its picture, on GTK and the Web - lets it be: its words follow the box as it
travels, the box cutting them and asking no least of them meanwhile. A button holding content lays out no words: its content's boxes
follow the box as any. A label's words are all it draws (`LaidOutWords.bare`)
and give up width in a row short of room; a button's stand in a box of its
own (`.boxed`) and keep theirs.

The trap is a box held at its words' whole size while its place travels - a
toolkit sizing a control no smaller than its words, or a caption's least: the
box jumps to its end while only its corner travels. A framed view asks no
least of its own.

## A layout bound for a size

A child whose place travels is told where it is bound as it sets out
(`PlacedView.travels(to:)`), and that it is bound nowhere once it lands or
arrives. A layout bound for a size lays its children out at that size, its
own box traveling around them: a label filling it would otherwise break at
the widths the layout passes through.

## A view that enters

A layout tells every child it gives a first place how the child comes
(`TravelingLayouts.place`, a `LayoutEntry`), and the element decides what that
means for it, once for every host (`MountedElement.enter(_:as:presentsOpacity:)`):

```text
                    joining a layout already standing    appearing with its layout
  a transition      enters from its entry's effect       enters where it says initialAppearance
  none              fades in under the layout's law      is simply there
```

A child joins where a patch reached its layout as it stood
(`ArrangementMotion.joins`), and is told the law that layout's children animate
under - none where they arrive. One given its first place by any other
arrangement - its layout's first, a room that moved - appears with it. A
host asks `entersMoving(presentsOpacity:)` whether the element may come
moving at all, and hands the entry on with the view (`FadingView`).

An element of no transition fades in from nothing under the layout's law,
where that animates, its view presents opacity and no state owns it; an
opacity already on its way keeps its motion. One holding a view made with it
that sets out from its partner comes as it stands
([a shared presentation](#a-shared-presentation)).

The trap is a view leaving. Kept as it leaves, it is out of its layout's
motion, and a toolkit laying the kept view out again gives its children a
first place once more - as children joining, where the pass animates. Entered
then, a keyed view going along with its partner would fade in from nothing and
vanish at the start of its way: an app closing onto its icon was gone at once.
So only an active element enters; one leaving is drawn as it leaves
(`SharedPresentationsTests.testAViewLeavingEntersNoMore`).

An element declaring a transition
([a transition](../views/transitions.md#a-transition)) comes from its
entry's effect: each number the effect touches is stood where the effect
puts it and brought onto what the element declares.

```text
  opacity        what it declares, times the effect's
  translationX   what it declares, and the effect's move across
  translationY   what it declares, and the effect's move down
  scale          what it declares, times the effect's factor
```

Each goes by the road a property's own animation takes
(`receiveProperty`), so no host draws an entry by anything it did not draw
by already. The law is the element's own motion, else the application's
(`TravelingLayouts.law(of:)`) - never the layout's, which says how its children
change places. An effect out of its room moves the element as far as takes
it wholly out of sight ([out of sight](#out-of-sight)); a view no layout
placed has no room to stand out of, and moves by nothing that way. A
number a state drives is the state's, and one already on its way keeps its
way. Where nothing moves - no motion, or the user asked for
less - the element stands as declared.

A message that makes again what the tree showed - a complete one after a
drift, another root in the standing one's place - makes elements the user
already saw: the tree marks them as it makes them (`MountedTree.remakes`,
`MountedElement.isRemade`), and none enters by a transition. The first
message's are not made again: a transition saying `initialAppearance` enters
with the window's first page.

The trap is the layout's law deciding whether a child enters. A view with a
motion of its own, in an application that says none, would then never
enter; so the layout says only that the child joined, and under what law
its own children move, and the element reads its transition.

An entry is drawn where it sets out from the frame that gives the view its
first place. Each number it starts is presented at once - the opacity on the
view it enters on, the move and the scales by the element's own
`presentFrame` - in the toolkit's layout pass, not at the display's next
frame: that one comes after the toolkit has drawn this one, and the view
would stand a frame whole at its place first. A fade hid it; a move, a
scale or a shared presentation, which fades nothing, did not.

## Out of sight

A view going out of its room - by `.outside(_:)` as it comes or goes, or
thrown away - goes wholly out of what shows it: the nearest view at or above
the layout that placed it that draws nothing beyond its own rectangle - that
layout where it clips its content, else a scroller or a page above
(`MountedElement.placeInWhatShowsIt`, `standingInWhatShowsIt`). A layout says
its room as it begins an arrangement (`TravelingPlaces.begin(width:height:)`),
and layout motion keeps it with the child's place (`TravelingLayouts.placed`);
the layout's corner in what shows it, and that view's size, are read off the
frames the toolkit reports. Where the toolkit says no rectangle, the room is
the layout's.

The trap is a layout that draws beyond its room. A stack does not clip: a
view taken just past its edge stands in the margin around it, still seen,
and vanishes as its exit ends. So the room is the view that cuts what it
shows, and the move takes the view past that.

## A shared presentation

A view made with a transition id - its key - takes over from the one
view its patch dropped with that id on its page: the two are drawn from ONE
presentation, held by the host layer, which the one dropped was drawn as and
the one made lands as - where they are drawn, how fast that moves, their
corner ([the declaration](../views/transitions.md#a-shared-presentation)),
whatever kind of view either is. The host layer keeps the notes of one patch
and the presentations shared now (`SharedPresentations`, the tree's `shared`),
and no host adds to them:

```text
  a patch drops a child     every view wearing a key in it or under it is noted under its key
                            (`Presence`): the rectangle it is DRAWN in - its own transform in it,
                            the one its layout's program places it with, and every one above it
                            up to the scope - in its window, how fast that rectangle moves and
                            grows (`drawnVelocity`), and the corner it is drawn with
  a patch makes a view      wearing a key: noted
  its first place           one view dropped and one made under the key, in that patch, one window
                            and one page, the made one the only view of the scope wearing it
                            (`wearers`), and both rectangles known: the presentation
                            (`SharedPresentation`) the dropped one was drawn from, else a new one,
                            sends its ONE run - the rectangle drawn, as its middle and its size, in
                            the window - onto where the made one lands as drawn, under the made
                            one's motion, else the application's: from where it stands and as
                            fast as it goes where it already runs, else from the dropped one's
                            rectangle at its speed; the made one is drawn from it, and the
                            dropped one, kept for it, too (drawn by both, below); one still
                            leaving by its own exit ends at once
                            anything else: it enters as any view does, and a change that waits
                            for the patch is interrupted; where the key stood on more than
                            one view - two dropped, or one more wearing it now - the core says
                            the id once (`Complaints.sayRepeatedTransitionID`)
  every frame               the run's step draws every view drawn from it: each one's move and
                            scale onto the rectangle drawn, worked out against its own place and
                            what holds it, as they stood when it joined; its opacity and corner
  it lands                  the made one stands as it declares; the views that left are drawn no
                            more, and those kept for them are released
  two frames later          the notes are let go; a presentation whose made view left with no
                            partner of its own lands nowhere, and ends
```

Each key is its own: a patch dropping a row of tiles and making a grid of
them, a key on each, pairs every tile with its own, and each presentation runs
its own way.

The trap is two views moved alike. Moved each by its own run, from one place
at one speed, the two coincide only while nothing sends either on - a return
during the movement made each anew, and the speeds of two runs read back
through two views' transforms. Drawn from one run, the two are one by what they
read: a return sends the same run on onto the view coming back, from where it
is and as fast as it goes (`SharedPresentation.send`), and every view drawn from
it follows. Only the run's own landing ends it - one it was sent from ends
nothing.

The trap is a speed read off one number. A view is drawn moving by its own
numbers' runs and by those of every view holding it - a list thrown across
carries its thumbnail - so the speed a new presentation sets out at is carried
up through each transform to the scope; a view drawn from a presentation moves
as its run does.

A key is the scope and the number the id crosses as: the scope is the page
the view stands on (`presentationScope`) - on none, the top of what holds it -
so two pages showing one id are two keys. One commit is one patch - a view
made by an earlier patch is no partner of one a later patch drops. A view of
another kind replacing one of its id among the same siblings is a partner too:
the one it replaces is dropped and kept for it as any is.

Where the made view stands is worked out from what the tree knows as its
layout places it: the place its layout gave it, and each place a layout gave
what holds it, up to its scope or to the first view no layout's motion
placed, whose corner the toolkit says - and a view a layout program places
is one: its toolkit stands it where the program put it. Where that is not
known yet, nothing is guessed.

The trap is the first place of a view made with its custom layout. The
toolkit lays the new layout out before the display's frame asks its
program, and would stand each holder across the whole room: the view would
set out toward that room and be drawn squashed into it until the program
moved its holder. So the pass that lays the layout out asks its program
first ([placed in the pass](layout.md#placed-in-the-pass)),
and the view's first place is the item's: the card coming back from its
detail travels into the deck as the detail grew out of it. Only a program
that shows no place - a room of nothing - leaves a view made with it
unknown: it is no partner, enters by its own transition, and a waiting
change is interrupted.

The entry is the road every entry takes
([a view that enters](#a-view-that-enters)) - numbers set out from and
brought onto what the view declares - and the view kept for it is any view
kept as it leaves: no surface of its own, a host that draws a move and two
scales draws it. A return during the movement reads where the view now
leaving is drawn, and so goes on from there.

The trap is the leaving view's place. Its layout's rectangle is where it
would stand; a view half way through its own entry is drawn elsewhere, and
the partner must set out from what the user sees. A view drawn under what
holds it - an app the hand pulls up and shrinks by its own root - is drawn
there too: a host says each corner with no transform in it
([a corner in the window](runtime.md#a-corner-in-the-window),
`Rectangle.aTransformMovesWhatIsDrawnNotItsFrame` on every host), so the host
layer lays each holder's transform, up to the scope, over the rectangle, about
that holder's own pivot (`HostDrawingTransform.bounds(of:within:)`).

The trap is what holds the made view. A holder the same patch makes - the
row a thumbnail comes back in - joins a layout that stands, and would fade in
from nothing under the application's law: the view setting out inside it,
whole where its partner was drawn, would be drawn at none of its opacity,
the partner already gone. So a holder of a view that sets out from its
partner comes as it stands (`SharedPresentations.holdsAPartner`); a transition
it declares is its own still. A layout places a holder before what it holds,
so the holder is decided first, by what is known before the view is placed
- the one partner, drawn, in one window and page, no place unknown on the
way to the scope - the same rule that view's own entry asks first
(`partner(of:key:patch:)`). A view refused all the same - its place found
empty - leaves its holder unfaded, never faded over a view setting out. A
custom layout made with the view is placed before its own pass asks its
program, so nothing in it is known to set out yet: it fades in as it joins,
and the view kept for the partner draws the way over it meanwhile.

## A shared presentation drawn by both

Where what held the view dropped keeps a view that leaves, the two views of
a shared presentation are drawn as one on the way, the same on every host
(`SharedPresentation`, `MountedElement+SharedPresentation`):

```text
  a patch drops a child   holding a key, its holder keeping a view that leaves, no engine under it,
                          the window's budget holding: kept for its partner (`awaitsPartner`) - no
                          more the application's, each number it and each keyed view in it is drawn
                          with held where its last frame drew it, with its speed, a state's too
  the patch is applied    a kept view its patch made no partner for goes at once
  a partner's first       the keyed view it pairs with lends itself to the presentation (`lends`):
  place                   drawn from it as the partner is - each keyed view of the kept view in its
                          own presentation; the kept view stands where it is drawn, what else it
                          holds fades out there
  every frame             how far the run has got, read off the size that changes most, else the
                          middle; from it the opacity of the one in front, and each one's corner
  the partner leaves      the presentation is sent on to the view of its key made next - the one
                          that left is the one leaving now, those before it drawn no more
  the last lands          the kept view is released
  no partner in two       the kept view goes
  frames
```

The trap is what the kept view holds besides its keys. Taken along with a
keyed view, a caption under a picture would be drawn under the picture's two
scales - stretched - and carried over whatever stands on the way. So only the
keyed views are drawn from presentations, found by their mounts again while
they are, and what else
the kept view holds stands where it is drawn and fades out there under the
partner's motion. A view meant to travel whole - an app with its words -
wears the key itself.

The trap is letting go while the patch is applied. A view kept for a partner
the patch drops is not released then: what kept it would arrange its views,
the toolkit would lay out and place the views the patch makes before the patch
has noted the views it drops, and they would set out from nothing. Only a
presentation's landing, or the frames after the patch, release.

The two cross over near the smaller: a view growing out of a small one
comes in over the way's first part (0 to 0.45), one shrinking onto a small
one goes out over its last (0.55 to 1), two of one size in its middle (0.25
to 0.75), each by a smoothstep (`SharedPresentation.crossing(from:to:)`). Only the one
drawn in front - the larger - crosses; the one behind stands whole under it,
so the two never let through what stands under them. An app closing onto its
icon is the app nearly all the way and the icon only as it lands; an icon
opening is the app nearly at once.

The trap is a presentation sent on while the two cross. Each crossing counted
from the start would draw an app closed as it opens - a tenth of the way in,
half seen - whole at once, and only then fading. So as the run is sent on, each
of the two drawn keeps the share of its opacity it was drawn with, and crosses
from there onto its new end.

A view rounded by one corner - a rectangle's, a layout's rounded outline -
carries it: from the corner the leaving one is drawn with to the one the
entering one is drawn with as it lands, straight as the run goes. Each frame
its own corner is that over the scale it is drawn at, its own and that of
all that holds it up to the scope (`scaleInScope`): a view grown six times
is drawn with the presentation's corner, never six times its own.

The trap is the space a rectangle stands in. A host says each corner with no
transform in it, a layout program's placement is drawn over its child's own
transform, and what holds the entering view may be scaled - an icon enlarged
with its cell. So the presentation's rectangle stands in the window, as
drawn (`SharedPresentations.drawn`): where the leaving view is drawn, and where
the entering one lands as drawn; each view drawn from it reads it back with the
transforms of what holds it undone (`HostDrawingTransform.place(drawnAs:within:)`),
as its own transform is drawn under them.

The trap is the speed. A view the hand pulls is moved by its states'
channels: what it is drawn with is a state's lane, not the tree's animation.
Kept, it is no state's any more, so its numbers are read off the channels
before it is deactivated - where the last frame drew each and how fast
(`StateChannels.standing(_:)`), and the speed each keyed view is drawn
at is noted under its key as it is dropped. The kept view then stands, its own
runs cut short where the last frame drew them, and the presentation's run sets
out at that speed - the two drawn as one from the first frame: a throw goes on
as thrown.

The trap is the time a patch comes at. It comes between two frames, and a
short spring following the hand moves tens of points in that time. Held where
its run stands at the patch, a kept view no frame draws again would be held
where its toolkit never showed it; the keyed view drawn under it, read back
through that hold, would be drawn off by as much for the whole way - a step at
the start, an outline around the partner at the end. So what a kept view is
held at is what its toolkit shows (`KeptViewDrawingTests`).

The trap is the patch that moves what holds the view it drops. A patch takes
an element's own values before its children and sets them moving after: read
while the children are applied, a holder told to move a hundred points would
already stand there, and its keyed view, noted as it is dropped, would set out
from a place no frame drew. So while a patch changes a number of an element's
transform and has not set it moving, the element is drawn where that number
stood on the last frame (`MountedElement.stoodAt`,
`SharedPresentationsTests.testAViewSetsOutFromWhereItWasDrawnAsItsHolderMoves`).

## Drawn in front

A view setting out from its partner passes over what stands around it, so
it is drawn in front of it until it lands: in front of its siblings in each
layout holding it, up to its scope (`MountedElement.drawInFront`). In a
layout that does not layer its children - a stack - in front of them all;
in one that does - a grid, a ZStack, a custom layout - in front of those
that stood before it, while what came with it keeps the layers its author
gave them, so an app's surface stays under its own words. As the entry's
last number lands, or the view leaves first, each layout draws its children
in its own order again.

The host layer keeps who is in front (`TravelingLayouts.drawsInFront`) and tells
each layout to draw its children again (`NativeElement.orderChildren`); a
host draws them in the order `DrawingOrderArithmetic` gives
([drawing order](layout.md#drawing-order)), by its toolkit's own way of
ordering what it draws, with nothing placed again.

The trap is a holder made with the view. The rule that keeps an app's words
over its surface would, by "what stood before", keep a row of thumbnails
made with the one coming back over it; a stack is no layering, so there the
view is in front of every sibling.

The keyed view of a view kept for its partner goes along over what stands
around it too: it, and each layout holding it - the kept view among them - is
drawn in front up to the scope (`MountedElement.drawKeptInFront`) until it is
released. The two are drawn
as one, and the eye follows the larger - they cross over near the smaller -
so in the first layout holding both, the two ways up meeting there, the
larger alone is put in front: the other stands as it stood. The trap is an
app closing onto its icon, or a picture onto its thumbnail: the icon's
boards, the thumbnail's row, put in front as the view setting out in them,
would be drawn over the app or the picture kept beside them in the scope,
and it would shrink under every icon and every other thumbnail.

## Showing and hiding

An element's showing moves by one rule on every host (`MountedElement`'s
`crossVisibility`); the host hands it the view (`FadingView`) and
what closes the layout over it. A
change of visibility on an element already shown crosses under the
element's own motion or the application's: hidden, it fades out - standing
shown the while (`standsShown`), deaf to input (`ignoresInput`, which the
element presents as true and hands its view by `setIgnoresInput`) - and only
as the fade ends, landed or cut short, does it hide, hear again and its
layout close over it; shown again mid-fade, it comes back from the opacity it
stands at and hears again; shown from nothing, it fades in.
Where nothing moves - no motion, or the user asked for less - nothing
crosses, and the view simply shows or hides. A visibility a bound state
turns - `.isVisible($shown)`, written by a switch with no patch - crosses
the same way: a frame hands it to the element's native half as a described
change, never presenting it hidden at once.

Its layout closing over it is the change hiding it at once would be, though
no patch carries it: every layout from its own up to the page travels to its
new places (`configureLayoutMotion`) and measures again
(`invalidateMeasurements`). A layout that closed alone, its own size cached
by the layouts around it, left what stands below it where it stood - a gap
that stayed until another change, and then a jump.
