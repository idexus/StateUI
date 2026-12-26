# Input on UIKit

How the UIKit host hears what the user does to a view with a finger, a pen or
the pointer, and hands it to the host layer, which says what it means.

## Listening

A view listens only for what its element's handlers and channels ask to
hear: a gesture recognizer of UIKit's own for each kind - taps, the pointer,
a press dragged, a pinch, two fingers turning - added as the tree asks for it
and taken away as it stops asking. Its recognizers recognize together with every other, so a pan
inside a scroller and a tap on a button both still happen. Every view
StateUI shows takes touches, which a label and a picture of UIKit's do not
of themselves.

A tap is told with its place in its quick run of taps, as the touch counts
it; the host layer says the tap where a run reaches the count asked for. The
pointer is a hover's entering, moving and leaving, and a press - put down,
held however far it moves, lifted - told as it goes down and as it is let
go.

## A disabled view

A control the tree disables, or one in a disabled branch, is a `UIControl`
with `isEnabled` off, as `presented(_:)` gives it. A view that is no control
keeps its place and takes the touch, but the host layer hears nothing of the
hand in it; it carries the `.notEnabled` trait for VoiceOver, what the driver
reads back.

## A press dragged

The pan on an adjustable split divider takes precedence over the pan of each
enclosing scroll view. UIKit resolves the relationship when a touch starts
on that handle. A finger elsewhere can scroll the same page, including when
several splits share it.

UIKit recognizes a pan past its own distance; the host puts its press back
where it went down, on the window - which the view it moves does not move -
and in the view's own points, its drag's `from`, and hands the host layer the
press and every move, which it tells as a
drag's start, moves and end, and a swipe where the end went far enough. A
pan UIKit takes away ends the drag as cancelled. A pinch is told step by
step - its scale since the last and where it is, as shares of the view's
size - and a rotation by its degrees since the last; one UIKit takes away,
cancelled or failed, ends cancelled as a drag does, and the next begins
afresh.

A view's recognizers hear together, with one exception: a stack lets the user
swipe back from anywhere in its page, and that swipe would take a drag meant
for the view. A view listening for drags comes first: the stack's swipe waits
for its drag to fail, and the two never recognize together.

## A press as a button takes it

A view that hears taps follows its press with a recognizer of its own
(`UIKitPressRecognizer`), which recognizes nothing - so it keeps no other
gesture from the touch - and tells each phase where the touch stands; the host
layer lights the view and taps it by its rule
([a press as a button takes it](../../host/runtime.md#a-press-as-a-button-takes-it)).
A scroller's pan is not let recognize with it: as the scroll begins UIKit fails
the press, which is told taken away; so is a stack's swipe back. A touch
catching a scroller that still moves - slowing down from a throw, or springing
back from its edge a fraction of a point away, its pan already under way as
the touch falls - is the scroller's, as on every list of iOS: it stops it, and
the press never begins, the row neither lit nor tapped. A touch begun
on a control inside - a button, a field - or on a view hearing its own taps is
that one's, as UIKit keeps a control's touch from the gestures around it; one
on the parts of a view that is a control is its own. UIKit's tap recognizer
stays for a run of taps alone, which it counts by the touch's `tapCount`; a
view taking a tap a run it leaves to its press, every tap one, as a touch's tap
starts its own run.

## A long press

A long press is UIKit's long-press recognizer, waiting the view's time or
UIKit's own. It is the one recognizer of a view that is not heard with
others: with the view's tap and pan it is not recognized together, so a long
press is no tap and drags nothing, and a press dragged first is none.

## The hand over a layout

A layout a hand moves hears the hand by one pan (`UIKitListening`): a finger, and with `allowedScrollTypesMask` `.continuous` a
trackpad's two fingers, each step what moved under the hand since the last
and, at the lift, the speed UIKit reads. A wheel turned notch by notch is a
second pan, `.discrete` and touching nothing (`handNotched`): each of its
steps a notch the way it went, a step of the run to the next target. Both
begin only along the layout's axis - the first move, or the speed where a
trackpad tells no move yet - by the host layer's rule, recognize alone, and
a scroller holding the layout waits for them to fail, so a page scrolls by a
hand across the layout's axis.

The press is told as the finger goes down (`UIKitHandPanRecognizer`), before the pan
has begun or failed. A pan that fails - the first move across the axis, the
page's scroller taking the hand - is told no end of its touches: UIKit only
resets it. So the reset ends a press still standing, as taken away, and a
press ends once however its pan does: lifted, it is told its lift and nothing
at the reset that follows; moved as a drag, the pan's own end tells it
(`UIKitHandTests`).

The pan's moves and the speed of its lift are read in the view the host
layer names for the hand (`handSpace`,
[where the hand is measured](../../host/interaction.md#where-the-hand-is-measured)):
`translation(in:)` and `velocity(in:)` of a view that moves under the hand
- its transform, or its place - are the hand's less what the view has come
after it.

## A drag between views

A view's drag between views is UIKit's own pair of interactions on the view
itself, which asks no subclass and survives its layout. A view that can be
dragged holds a drag interaction - turned on, as an iPhone leaves it off -
whose item carries the view's words as a string; the session tells it the
drag began and, wherever it ended, that it ended. A view that takes drops
holds a drop interaction that takes a session carrying words: each update
says the drag is over it, an exit that it went, and a drop loads the words
and hands them over. The host layer's rule makes over once and no leave
after a drop. A view taking files takes a session of items that are no plain
words; each item's file, which UIKit lends only while it hands it over, is
copied to a folder of the application's own under the name the user knows.
Every item is asked for its file before `performDrop` returns: UIKit answers
only who asks within it, and a file asked for in a task begun there came too
late.
The view lifted for its drag is the view itself, as the system lifts it,
cut to its box's outline on nothing (`UIDragPreviewParameters`'
`visiblePath`, a clear background): a rounded source lifts with its own outline.

## The pull to refresh

A scroller and a list pull through UIKit's own `UIRefreshControl` on their scroll
view (`UIKitRefresh`) - a scroller's `UIScrollView`, a list's collection view.
The control stands on the scroll view while the element offers the pull, and goes
with it: a scroll view without one shows no pull. Its `valueChanged` is the
user's pull, which the host layer reports and answers whether the spinner stays;
where it does not, the control ends at once. A value of `isRefreshing` the
application writes begins or ends the control, which says nothing back:
`beginRefreshing` raises no `valueChanged`.
