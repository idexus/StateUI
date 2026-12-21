# Input on GTK

How the GTK host hears what the user does to an element with a finger, a pen
or the mouse - a tap, the pointer, a press dragged, a pinch, two fingers
turning, a press dragged with Alt as two fingers mirrored - and reports it
as the element's events ([a user's change](../../host/runtime.md#a-users-change)).
A control's own input - a button's click, a switch turned - is the control's,
and stays there ([controls](controls.md)).

## Listening

A view listens only for what its element's handlers and channels ask: taps
for a tap handler, the pointer for a pointer handler, a press dragged for a
pan, a swipe or a state a pan carries, a pinch or a turn for its handler.
Each kind is a GTK event controller on the view's widget - the pointer's two, a motion
controller and a drag gesture - added when the view starts listening for it
and removed when it stops, and every controller's signals name the view by
its number. A view that leaves the tree stops listening first, so its widget
holds none of them.

### A controller taken off

A controller a view stops listening for is taken off its widget once GTK has
ended the event it may be dispatching (`GTKControllers.takeOff`, at the next
idle of high priority), the widget and the controller held until then. The
trap: a pan's own release can drop its view - the home screen's app pulled up
closes - and GTK, still running the controllers of the widgets the release
bubbles through, marks a controller taken off in its list; a dispatch nested
in that one - a crossing GTK sends as the widget under the pointer goes -
sweeps the marked entries out of the list the outer run is walking, and the
outer run reads a freed controller (`SIGSEGV` in
`gtk_event_controller_get_propagation_phase`, or its assertion failing).

GTK hits a widget across its bounds, whatever it draws: a panel with nothing
between its children still takes a click there, so a row answers past its
words as well as on them. GTK tries a widget's children before the widget
itself, so a layout that lets input through - a panel whose own test of a
point holds none - passes a click beside its children on to what is under
it, while its children still take theirs. A view that ignores input takes
none, nor does anything in it.

## Taps

A single tap is the view's press, taken as a button takes one by the host
layer's rule ([a press as a button takes it](../../host/runtime.md#a-press-as-a-button-takes-it)):
a `GtkGestureDrag`, which knows no threshold, follows it from its fall to its
lift, each phase told with where it stands in the view; GTK cancelling the
gesture - a control under it claiming the sequence, a scroller around it
claiming a touch - is the press taken away. A view around one that begins its
press with the same event leaves it to that one, so a tappable row inside
another answers alone: the event is held until the next press, so no later
event can stand at its address and pass for it.

`GtkGestureClick` stays for a run of taps: its release of the primary button,
or of a finger, over the view, of a press that has not moved past GTK's drag
threshold. A pointer's run is its window's, counted by the host layer from
where it let go on the window and when, by the desktop's double-click time and
distance (`runtime.md`, a run of taps); a finger's is its widget's, GTK's own
count of the gesture. A view asking for `count` taps
answers each time the run reaches a multiple of it, and a view taking a tap a
run at its first release. GTK stops counting a press
as a click when it moves past the drag threshold, and also when it is held past
the double-click time, and it still tells the release after either. The host
takes the stop as a move only where the press now stands past the threshold
from where it went down, so a slow click is still a tap. The run's tap claims
its press, and GTK denies it to every view around the one tapped.

## A long press

A long press is `GtkGestureLongPress`'s press, claimed as a tap's is. GTK waits its
long-press time scaled by a factor it takes only between a half and two, so a
view's time is held to that range - a longer or shorter one stands at its end.
The long press is no tap as it lets go, and the host layer's rule keeps it
from becoming a drag.

## A view the press passes through

A view that ignores input is one GTK picks for no click or touch:
`gtk_widget_set_can_target` off, on whatever widget the element shows -
GTK's own picking then goes on to what stands behind it, and a layout off so
takes all in it out. One arm of the element puts it on every view.

## A disabled view

Every widget takes the enablement `presented(_:)` gives it as GTK's
sensitivity (`gtk_widget_set_sensitive`), which GTK passes on to what stands
in it as well; the host layer hears nothing of the hand in a disabled branch.

## Pressed by assistive technology

A panel carries one action, `panel.click`, enabled only while it listens for
taps. GTK offers a widget's enabled actions to assistive technology through
AT-SPI, and pressing it runs the tap handler once, whatever count the view
asks for - as a screen reader's press, and a test's, do.

## The pointer

The pointer's entering, moving and leaving are `GtkEventControllerMotion`'s,
in the view's coordinates. Its press and its release are a drag gesture of
any button, followed to its end however far it goes: pressed where it went
down, released where it was let go. That gesture stands in one group with a
pan's on the same view, so the pan claiming the press does not end the
pointer's.

## A press dragged

A press of the primary button, or a finger, becomes a drag by the host
layer's rule ([a press dragged](../../host/runtime.md#a-press-dragged)) once
it has moved past GTK's drag threshold along either axis - the distance
GTK's own click stops at, which also tells a press that moved from a tap. From there
the drag claims its press: GTK denies it to the tap on the same press and to
every view around the one dragged, so a view dragged inside another drags
alone. It is measured on the window, from each event's own position, where
the view it moves does not move the measure; where it went down in the view,
which a pan's `at` is measured from, is the start `drag-begin` gives. A drag
says its phases - began,
moved by how far since it began, ended or cancelled - and a pan's states move
by that from where they stood as it began. It ended when the last event it
followed let go of the press; otherwise it was cancelled. Ended, it is a
swipe by the host layer's rule ([a swipe](../../host/runtime.md#a-swipe)). A
pan that asks for more than one pointer is not recognized.

## A pinch

A view that listens for a pinch takes `GtkGestureZoom` - two fingers on a
touch screen, or a touchpad's pinch - and says each step's scale since the
last, and where, as shares of its size. The pinch claims its fingers as it
begins, which keeps a scroller around the view from panning with them.

## The keyboard's focus

A view whose element hears its focus change takes `GtkEventControllerFocus`,
and reports its `enter` as the keyboard coming and its `leave` as the
keyboard going. Both name the focus within the widget or any part of it: a
field's inner text widget taking the keyboard is the field taking it, and
the keyboard moving between a control's own parts tells nothing. A widget
GTK gives no keyboard focus - a label, a box, a picture - never takes it,
whoever asks, so its element hears nothing; the act that puts the keyboard
on it answers that it did not.


## The hand over a layout

A layout an engine moves hears the hand by two controllers (`GTKListening`):
a drag of any pointer, whose first move past the drag threshold says whose
it is - claimed for the layout, or denied, so a scrolled window holding it
takes it - its moves told since the last and its lift with the event's time,
from which the host layer reads its speed; and a scroll controller, a
touchpad's two fingers (`scroll-begin`, each step, `scroll-end`) told as the
hand and a wheel's notches (`GDK_SCROLL_UNIT_WHEEL`, parts of one for a fine
wheel) as notches, each a step of the run to the next target - every step
answering whether the layout took it. A touchpad's gesture begins where the
pointer stands: `scroll-begin`'s event says it on the window's surface, and
`inWidget(fromWindow:)` turns it into the view's points - the surface's own
edge (`gtk_native_get_surface_transform`) counted out, then
`gtk_widget_compute_point` - so a view's own drag takes the fingers as it
takes a press
([a view's own press and drag](../../host/interaction.md#a-views-own-press-and-drag)).
GTK 4 builds no event for a test, so the turn is proved on a window, not the
gesture; a guest's virtual mouse tells no `scroll-begin`.

The drag's offset is the widget's own - where the pointer stands in it now,
less where the press went down in it - and a widget the hand takes comes
after the pointer. So the offset is turned into the widget the host layer
names for the hand (`handSpace`,
[where the hand is measured](../../host/interaction.md#where-the-hand-is-measured)),
`gtk_widget_compute_point` of where the press went down and of where it
stands, and their difference is what the hand moved.

A press GTK takes away is told by the gesture's own `cancel` - a touch
cancelled, a grab broken, its controller reset - which ends the hand as
cancelled (`handCancelled`), as a press's `cancel` ends the press; the end
of the drag GTK tells after it says nothing more. A drag that ends by no
release - one the host denied, for a scrolled window to take - is cancelled
too, read off its last event. The trap is reading a taking off the last
event alone: a cancel with no event behind it would be a lift, and the
view would be let go as thrown.

## A drag between views

A view's drags are GTK's own controllers. A view that can be dragged holds a
`GtkDragSource` that copies, whose content - asked as the drag prepares - is
the view's words as UTF-8 text; its `drag-begin` and `drag-end` say the drag
started and, wherever it ended, ended. A view taking drops holds a
`GtkDropTarget` of a string where it takes words and of GDK's list of files
where it takes files: its `enter` and `motion` say the drag is over it, its
`leave` that it went, and its `drop` hands over the words or each file's
path. The host layer's rule makes over once and no leave after a drop.

A private drag starts on the deepest source under the pointer. GTK can also
prepare a source on its parent after the child's drag has begun. The parent
declines that preparation so its drag cannot cancel the child's. The
starting position GTK reports is in the widget's content coordinates.
StateUI counts from the border box, including CSS padding. The adapter
converts the start once and uses GTK's widget coordinates to measure
movement over the target.
