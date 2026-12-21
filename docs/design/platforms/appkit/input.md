# Input on AppKit

How the AppKit half meets the user's hand: which view a click reaches, where
the keyboard focus is, and how a scroller's movement reaches the core. The
platform owns each gesture; the host only says what StateUI needs to know.

## Hit testing

AppKit finds the deepest native view under a point through `hitTest(_:)`.
StateUI's input transparency is decided there, by `AppKitPanelView`, the
surface every StateUI container stands on. A transparent layout removes its
whole subtree from the search; with cascading off, it removes only itself and
keeps its interactive children reachable.

A native control - a button, a field, a slider - is no such surface, and
AppKit holds no flag on a view that takes it out of the search. So a control
that ignores input is kept in a weak set, and the layout holding it, finding a
point inside it, passes over it to what stands behind it: its other children,
or the layout itself.

An element that answers a tap is pressed by assistive technology too: its
press action runs the same handler a click runs, so VoiceOver and automation
reach it through the native accessibility press rather than a synthetic
click.

## A view drawn away from its frame

AppKit finds a view, and converts an event's place, by frames alone: a
layer's transform - what StateUI draws a view's translation, rotation and
scale with ([a view under a transform](views.md#a-view-under-a-transform)) -
moves what the user sees and nothing of where AppKit looks. StateUI's own
surfaces and recognizers look where the view is drawn, by the drawing's own
matrix undone (`AppKitDrawnGeometry`, `HostMatrix.unapplied`): a layout finds
each subview drawn away from its frame by taking the point where it lands in
the subview, undoing the drawing there and handing `hitTest` the point the
frame alone maps there (`undrawn`); every recognizer of StateUI's reads an
event's place down from the window's content, each drawing on the way undone
in turn (`drawnPoint(fromWindow:)`), so a press, a drag, the hand, two
fingers and the pointer meet the view where it stands drawn, and a drag's
distance is measured there too. The layers' own geometry is not asked: AppKit
flips no layer's geometry for a flipped view, so a layer's conversions count
in a space the view does not. A view drawn as it lies costs nothing of this.
What AppKit tracks by itself keeps its frame: a native control drawn away
from it - a button translated or turned - is found where it is drawn, then
follows its click by its frame, which is the toolkit's; a drag's speed is the
toolkit's reading too. A drawing that flattens the view - a scale of zero on
an axis, a plane turned edge-on - has no inverse: no point of the window
lands in the view, `undrawn` and `drawnPoint(fromWindow:)` answer nil, and
the view is not under the pointer. A layout passes over it as it finds what
is hit, a press begun on it ends as cancelled, a drag, a pinch, a rotation,
two fingers and the hand - dragged or held still - are taken away, a click of
a run of taps and a long press tell nothing, the pointer is told to have left
and nothing more, and a native button's own tracking counts its press
outside. AppKit's own recognizer goes on with a gesture taken away, and
nothing more of it is told, though the view is drawn whole again before it
ends ([a gesture taken away](../../host/runtime.md#a-gesture-taken-away)).
The frame alone never stands in for a drawing that has no inverse.
A recognizer of AppKit's own - a drag, the hand, a pinch, a rotation, a long press -
reads what AppKit tells, its state and its place in the window, and hands it
to the part that decides (`recognized(_:at:)`), which a test drives: AppKit
follows such a recognizer's state only through the events a shown window
hands it.

## A disabled view

A control the tree disables, or one in a disabled branch, is an `NSControl`
with `isEnabled` off, as `presented(_:)` gives it. A view that is no control
keeps its place and takes the press, but the host layer hears nothing of the
hand in it; it tells assistive technology it answers nothing
(`setAccessibilityEnabled(false)`), what the driver reads back.

## The first click

An element that answers a tap takes the first click into an inactive window,
as a native control does, so a row opens wherever it is clicked rather than
only on its text. An element that answers nothing leaves that click to
activate the window.

## Focus

The keyboard focus is the platform's. It moves on a click, a Tab, a Return
and whenever AppKit takes it away, so StateUI never mirrors it as state. The
host needs two answers, and asks the window for both at the moment they
matter:

- which view inside an element takes the keyboard: the element's view where it
  does, or the first view within it that does - a text field's own field, not
  the box it stands in;
- whether a window's first responder is inside an element. A text field's
  field editor is a separate view the window lends the field, so it counts as
  the field it edits.

Tab and Shift-Tab go from view to view in the order they stand on screen. A
window and a sheet work that loop out themselves
(`autorecalculatesKeyViewLoop`): StateUI's views are made and placed long
after the window, and a window keeping the loop it was given leaves a field
alone in its own - Tab then selects the field's words instead of moving on.

## A slider and its keys

An arrow key moves a slider's thumb a hundredth of its range and Page Up or
Page Down a tenth, as on every host (`RangeArithmetic.sliderSteps`). AppKit's
own slider moves a twentieth for an arrow and goes to an end for a page key,
and holds no step to set, so the host's slider answers the responder's own
actions - `moveRight:`, `moveUp:`, `pageUp:` and their opposites, which the
slider's key handling sends - and says each move as the user's. A horizontal
arrow follows the direction the layout reads in.

## Scrolling

The scrolling is the platform's, and the host layer's `UserScroll` says
where a movement went and when it is over
([a scroller's movement](../../host/runtime.md#a-scrollers-movement)). AppKit
tells it a live scroll's beginning and end - the end with its momentum run
out, so the movement rests there - and every move of the clip view.

```text
  AppKit moves the clip view            (inside its own frame step)
        |
        v
  UserScroll.userMoved                  joins the move before it: one move
        |                               per frame, from where it began
        v
  the display's next frame              frame(now:) hands the reports over:
        |                               moved(from:to:), then rested
        v
  the scroll view's element             the offset state and the events
```

A wheel's click is a movement no live scroll brackets, and rests once the
offset has stood still.

The offset is written to the scroller only where the tree moved it: the
user's own scrolling comes back as the state it wrote, and putting the clip
view back where it already stands would interrupt the platform's scroll
mid-gesture.

## What the user does

What the user does with the pointer and the trackpad AppKit's own recognizers
hear, and each tells the host layer what it heard - never an event: a click
with its place in a quick run of clicks, a press dragged with its phase and
how far it has come, a pinch's step, a rotation's, a press dragged with ⌥ as
two fingers mirrored about the middle (`MirroredFingers`), the pointer's
coming, moving, pressing, letting go and leaving - each measured from the view's top left, as every
host measures it. Which of them an element listens for, how many clicks make
its tap, the states a drag carries and whether a drag that ended was a swipe
are the host layer's (`MountedElement.hearing`, `hear`), and so is the one
pointer a drag is heard from: an element asking a pan of more gets no drag
recognizer.

## The pointer watched

The pointer's coming, moving, pressing and leaving are watched by a
recognizer on the element's view (`AppKitPointerRecognizer`), which tells
the host layer each and recognizes nothing: it stays possible through a
press. A recognizer that begins takes the press from every other one, and
AppKit then drops what another holds back - a dragged view's pan holds a
press until it knows it is no drag, so a native button below it, in a split
whose dividers watch the pointer, lost its click (`AppKitDrawnInputTests`,
`testWatchingThePointerLeavesANativeButtonItsClick`).

A frontmost window can remain inactive and non-key. The tests first
check the same button under an AppKit pan alone. A click needs the button
action. A drag needs the native pan to begin at the tested distance,
since a window can deliver a click even when it drops movement. If the
native event is missing in a non-key window, the test reports a skip with
the window and hit target. After that check, missing input under a
StateUI recognizer fails the test.

## A press dragged

AppKit's pan recognizer tells how far the press came on the window, which
the view the drag moves does not move, and the host hands that on as the
drag's totals; the press's beginning, its `from`, is where it went down in
the view's own points, where the view is drawn. The trap: totals read as two
points of the view, where it is drawn now, are divided by every scale above
it - a view its handler draws at 0.4 hears a press that came 300 points as
750, gives that to its translation, and runs from the press faster the
smaller it is drawn; and the host layer, which knows the view by what it was
told, sets a shared presentation out from where the view never stood.

## A press as a button takes it

A view that hears taps follows its press with a recognizer of its own
(`AppKitPressRecognizer`): from `mouseDown` to `mouseUp`, each phase told with
where the pointer stands in the view, while it recognizes nothing and so keeps
no other gesture from the press; the host layer lights the view and taps it by
its rule ([a press as a button takes it](../../host/runtime.md#a-press-as-a-button-takes-it)).
A press begun on a control inside that a click works - a button, a field -
or on a view hearing its own taps is that one's; one on a text's words or a
picture, which AppKit makes controls though they only show, is the view's, and
one on the parts of a view that is a control is its own. AppKit's click recognizer stays for a run of taps alone, counting it
by the event's `clickCount` - and for a view taking a tap a run, whose first click it tells as the press lets go.

## A long press

A long press is AppKit's press recognizer, waiting the view's time or AppKit's own.
Recognized, it keeps the press from the view's click and drag recognizers, as
AppKit lets one recognizer of a view have a press: a long press is no click.

## The hand over a layout

A view whose interaction moves a value by a hand hears the hand through a
reader of its own (`AppKitHandReader`), whatever its class: a pointer
dragged, by a pan recognizer on the view whose moves and lift speed it hands
on; a trackpad's or a Magic Mouse's fingers, scroll events each with a
`phase`, a step of the gesture - the system's momentum after the lift
(`momentumPhase`) swallowed, as the host layer throws the value itself; and
a wheel's notches, events with no phase and no precise deltas, told as
notches - each a step of the value to its next snap. A scroll gesture
begins where the pointer stands over the view (`pointer(of:)`, an event
told over no window giving its place on the screen), so a view's own drag
takes the fingers by their first move as it takes a press
([a trackpad's fingers](../../host/interaction.md#a-views-own-press-and-drag)).

AppKit begins one drag of a press and no second beside it, so a pointer's
drag begins by the host layer's rule, as a scroll's first move does: the
recognizer is its own delegate, and asked whether to begin it answers
whether the view's hand takes the press's first move (`AppKitHandReader.begins`,
`MountedElement.takesHand(first:)`) - the way its values go, the way its own
drag begins, any way where it holds the view, none while a view its layout
places holds the hand by itself. AppKit asks before the drag has a
translation, so the first move is read off the press: where it went down
and where the pointer stands. A move the view leaves is told to it all the
same, and is the hand's of what holds the view - whose drag waits for the
drags of the views inside it to fail (`shouldRequireFailure(of:)`), the
innermost that takes the press having it. So a card pulled up is the
card's, a move across it turns the run it stands in, and an icon held is
dragged over boards that stay.

The trap is a drag that begins at any move. A view with a drag of its own
then begins it for a move it does not take, AppKit begins no other, and the
run under the view never turns.

The drag's moves, its first one and its lift's speed are read in the view
the host layer names for the hand (`handSpace`,
[where the hand is measured](../../host/interaction.md#where-the-hand-is-measured));
where the press went down, in the view itself. Read in the view, a held icon
drawn 1.18 times its size heard the hand's 245 points as 208 and, let go at
once, landed a place short of the hand.

AppKit hands a scroll event to the view under the pointer, which a view of
AppKit's own class cannot be taught to offer to a hand, so the host takes
scroll events before they are dispatched (`AppKitHandScroll`, a local
monitor) and offers each to the hands from the view under the pointer up. A
gesture's beginning goes to every one of them; its steps and its momentum to
the innermost that takes them, so a run turned sideways inside one turned
down each takes its own way; a wheel with no phase to the innermost that
takes it. A scroller standing between the pointer and a hand keeps the event
- the innermost wins, hand or scroller - and what a scroller of the host's
leaves, a move across its axis, it offers to the hands above it before the
scroller that holds it. An event no hand takes is dispatched as AppKit does.

The first move of a gesture decides whose it is, as for a one-axis scroller
(scrolling, above): more along the hand's way than across, the hand's, and a
scroll it does not take goes on to whatever holds the view - a page's
scroller. AppKit tells no speed at a trackpad's lift, so the host layer reads
it from the last moves.

## A drag between views

A view that can be dragged holds a pan recognizer of its own: once the press
has moved past the drag's distance - four points any way
(`AppKitDragSource.distance`), the pan seeing none of the moves inside it -
it begins AppKit's dragging session,
carrying the view's words as a string, its picture the view as it shows -
where it stands on glass or a blur, which a picture of the view draws as
nothing (white, its words lost on it), on the window's ground in that
backdrop's outline, what it holds drawn over it - and lets the press go to
the session; the session tells the view it started
and, wherever it ended, that it ended. A view taking drops registers
nothing itself - a layout replaces its subviews as it arranges them, and a
control is AppKit's own class. The window's root takes every drag that
carries words - the content view a window and a sheet stand on alike - and
finds the view under it as AppKit finds a destination: its hit test, then that view's
ancestors, among the views whose elements take drops, read from the tree
each time the drag moves - a view coming under the drag, one replacing
another in its place, takes it - and the one it is over known weakly: one
leaving under the drag is let go of, and the drag's end tells it nothing. The view under the drag hears it come and go, and the drop with its
words; the host layer's rule makes over once and no leave after a drop. The
root takes files dragged from the system too: a drag holding file addresses
finds a view taking files, and its drop hands over each file's path.

The trap is a native control in a view that can be dragged - a bar's button
in a panel's header. The pan holds the press back until it knows it is no
drag, and began at its first moved point: a click whose hand moved a point
was the drag's, and the button heard nothing. Inside the distance the press
stays the control's (`AppKitDrawnInputTests`,
`testAClickMovedAPointInADraggedViewIsTheButtons`).

### A refused drop let go

A local surface whose proposal refuses the value answers AppKit's drag with
no operation. AppKit draws a move and no operation alike while the drag goes
on - no badge either way - so the refusal shows as the drag is let go: the
picture slides back to its source rather than vanishing. The session then ends with no operation for a release and for
an Escape alike; the event that ended it tells them apart -
`NSApp.currentEvent` is the mouse-up of a release and the Escape's key-down
of a cancel, even where the hand lets go a few milliseconds after the key.
The pressed mouse buttons are no sign: read then, they are already up. A
release counts only over the part's own surface - this window in front at
that point of the screen (`NSWindow.windowNumber(at:)`) and the nearest
surface under it the one holding the part - and goes to the host layer's
rule as a release, decided by the point. The trap is a window covering the
surface: the point stands in the surface's room, and a mouse-up there would
perform a drop the user let go over another application.

## Where a view stands

A view whose frame the tree reads is followed by the host layer
(`FrameFollowers`): AppKit tells it only that something moved - the view, or
any ancestor up to its window's content, watched through their frame and
bounds notifications, a scroller's clip among them - and the host layer asks
each follower on the display's next frame, in the order they were made, as one
of the user's transactions. The view says its place in its parent, its corner
in its window and from the window's content, each from the top left. It says
nothing while it stands in no window or before it is laid out, by the host
layer's rule (`MountedElement.isLaidOut`, [where a view
stands](../../host/runtime.md#where-a-view-stands)): a view that joins a shown
page meets a display frame before its layout, and its first report is where it
is laid out.

