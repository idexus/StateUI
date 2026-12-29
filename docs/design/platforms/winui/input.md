# Input on WinUI

How the WinUI host hears what the user does to an element with a finger, a pen
or the mouse - a tap, the pointer, a press dragged, a pinch - and reports it
as the element's events ([a user's change](../../host/runtime.md#a-users-change)).
A control's own input - a button's click, a switch turned - is the control's,
and stays there ([controls](controls.md)).

## Listening

A view listens only for what its element's handlers and channels ask: taps
for a tap handler, the pointer for a pointer handler, a press dragged for a
pan, a swipe or a state a pan carries, a pinch for a pinch handler; and what
it hears becomes the element's events by the host layer's rule ([what the
user does with a finger](../../host/runtime.md#what-the-user-does-with-a-finger)).
The relay takes what a view listens for in the host layer's own bits, and
hangs its handlers on the element once, each naming the view by its number,
and each asks what the view listens for as it runs; a view that stops
listening, or leaves the tree, takes them off again once the event running
is over. WinUI raising a routed event reads the element's list of handlers
after each one returns, and a handler that renders runs the whole turn
inside the event: a tap that closes what was tapped - an inspector's close -
would take the handlers off under the list being read, and XAML reads past
its end. Until they come off, each asks what the view listens for and
answers nothing.

A panel draws nothing between its children, and WinUI hits nothing there. A
panel with no background of its own is painted clear while it listens,
offers a context menu or is a layout taking its empty space, so a row answers
a click past its words as well as on them; once it does none of them, the
clear paint goes, and an author's background is never touched.

## A layout's empty space

A layout takes a press where it draws nothing, so what stands beneath it -
the view a `ZStack` stacks it over - is not reached: on every host a
layout is a surface, until it lets input through
(`LayoutElementContract.letsInputThrough`). WinUI hit-tests a panel only
where it paints, so a layout panel holds the same clear brush that a
listening view holds (`holdHitArea`) from the moment it is made, and lets go
of it as it lets input through - even while it listens or holds a context
menu: what it hears comes from its children, a move over one bubbling up to
it. The stacks, the grid, the ZStack, a custom layout and a split view take
their empty space; a spacer and a surface, which wear no layout's tier, do
not. A split view hears the pointer across itself to show its dividers as
it moves, so it held the clear brush whatever it said - the press in a
pane's empty space was its own panel's. Where a pane's content overflows,
the pane - or the whole split - scrolls it in a `ScrollViewer`, whose own
ground takes a press beside the content so a wheel there scrolls; a split
letting presses through takes that ground away (`Background` none), and a
wheel over a pane's empty space then scrolls nothing.

A layout's own ground and outline stand on its box, a shape behind its
children ([a box and its brush](drawing.md#a-box-and-its-brush)), and WinUI
hits a shape wherever it is filled: letting a press through, the layout makes
its box ignore input too (`WinUILayoutView.emptySpaceChanged`), so the press
reaches what stands beneath while the ground stays drawn. The relay hears
the layout's word as one of three - taken, let through, or unsaid once its
view is let go (`StateUIEmptySpace`) - so a view gone leaves nothing behind.

## A disabled view

A view's enablement reaches the control it answers through - its own, or the
scroller or the list a layout of it holds (`WinUIView.answering`) - as WinUI's
`IsEnabled`, and a control in a disabled branch is off with it. A view that is
no control - a figure, a picture, a panel, a block of words - keeps no enabled
state on WinUI: the host layer hears nothing of the hand in it.

## Taps

A single tap is the view's press, taken as a button takes one by the host
layer's rule ([a press as a button takes it](../../host/runtime.md#a-press-as-a-button-takes-it)):
from `PointerPressed`, the view capturing the pointer as a `Button` does, to
`PointerReleased`, each phase told with where the pointer stands in the view;
`PointerCaptureLost` and `PointerCanceled` - a scroller's manipulation taking
the touch - are the press taken away. The press is the first view's to hear
it: a view around one leaves it, so a tappable row inside another answers
alone; a control under the pointer handles its own press, which never reaches
the view around it. A view that stops hearing taps - leaving the tree mid-press
among them - lets go of the press it holds, as no release reaches it after:
Windows names the mouse's pointer alike for every press, and a press kept
would leave every view's tap unheard. Assistive technology's invoke taps at
once.

WinUI tells a tap, and a second tap soon after as a double tap in place of a
tap; these count a run of taps alone. The relay tells each with its time, its
point in the window and whether a finger made it, and the host layer counts
the run: a pointer's by the window, within the system's double-click time and
a radius of half its double-click width from the last tap (`runtime.md`, a run
of taps), a finger's by the view. A view
asking for `count` taps answers each time the run reaches a multiple of it,
and a view taking a tap a run its first.

## A long press

Touch and pen use XAML's `Holding`. A view listening for a long press
also has a `GestureRecognizer` with `HoldWithMouse` for the primary mouse
button. The relay feeds it the press, moves and release, and ends it on
exit, cancellation or loss of capture. Both paths use the system's hold
time and report only `Started`. The host suppresses a tap on release and
rejects a hold once the press has become a drag.

## Pressed by assistive technology

A panel that listens for taps is a button to UI Automation: its peer offers
the invoke pattern, and pressing it runs the tap handler once, whatever
count the view asks for - as a screen reader's press, and a test's, do.

## A press dragged

A press of the primary button, or a finger or a pen down, becomes a drag by
the host layer's rule ([a press dragged](../../host/runtime.md#a-press-dragged))
once it has moved past the system's drag distance along either axis
(`SM_CXDRAG`, `SM_CYDRAG` at 96 DPI, so in DIPs as the press is measured).
The relay reports the press and captures the pointer when the view claims
it. An adjustable split divider claims it on press so even a first move
outside the hit area reaches it. Other views wait for drag recognition.
The same threshold starts movement in both cases. Release and capture
loss end the press. The captured view handles the moves so a view
dragged inside another drags alone. Movement is measured on the window's content,
where the view it moves does not move the measure, and told with the same
point in the view beside it (`pressed`), where a pan says it is. A drag says
its phases -
began, moved by how far since it began, ended or cancelled - and a pan's
states move by that from where they stood as it began. Ended, it is a swipe
by the host layer's rule ([a swipe](../../host/runtime.md#a-swipe)). A pan
that asks for more than one pointer is not recognized.

## The hand over a layout

A layout an engine moves hears the hand two ways (`Input.cpp`). Each press
of the primary button, finger or pen on it is told to the host as it goes
down, moves and lifts, and the host layer reads them as one hand past the
system's drag distance (`HandRecognition`), answering where it stands: still
asking, taken by the layout - which then holds the pointer and handles each
move - or left, the pointer going on to whatever holds the layout and its
moves told no more. Each report carries the pointer's own
time (`PointerPoint.Timestamp`), from which the host layer reads the speed at
the lift; a lost capture or a cancel takes the hand away.

A trackpad and a wheel are heard as WinUI's own scroller hears them: the
layout's visual is a `VisualInteractionSource` redirecting both
(`CapableTouchpadAndPointerWheel`) to an `InteractionTracker`, along the
layout's axis alone - the other goes on to whatever holds the layout. The
tracker's states are the hand: fingers down (`InteractingStateEntered`) begin
it and stop a throw under way, its moves are the fingers' (`ValuesChanged`),
and the lift (`InertiaStateEntered`) carries the platform's own speed; the
tracker's inertia after it moves nothing, as the layout throws the run. A
wheel's step enters inertia with no fingers down, and how far the platform
would scroll for it - its resting place from where the last step aimed - is
told as a wheel; so a mouse's notch goes as far as the platform scrolls for
it rather than to the next target, the tracker telling no notch
(`ViewContract.interaction` stands `☑️` for it). Nothing is bound to
the tracker's position.

## A pinch

A view that listens for a pinch takes WinUI's scale manipulation - two
fingers on a touch screen - and says each step's scale since the last, and
where, as shares of its size. Taking the manipulation keeps the platform's
own panning off that view's touches.

## A button held down

A button held down - by the pointer, or by Space or Enter on the keyboard -
is told as pressed, and let go as released, apart from its click: the relay
follows WinUI's own `IsPressed`, which the button's pressed look follows too.
A scroller taken hold of and let go arrives by the same road, each view
answering what holding means for it.

## The keyboard coming in

A view whose element hears `isFocusedChanged` is told when the keyboard comes
into it - to it, or to what stands in it, as a number box's own field - and
when it leaves. WinUI's `GotFocus` and `LostFocus` bubble from inside the
element, so as each arrives the relay asks where the keyboard is now, the
act of moving the focus asking the same, and tells only a change.

## A drag between views

A view's drags are WinUI's own drag and drop, through the relay
(`Drags.cpp`): what the view offers stands in a table by its number, and its
handlers, hung once on the element it stands as, ask it as they run - a
password field's new box gets them as it takes the field's place, the old
box's taken off. A view offering nothing, one that left among them, is gone
from the table, its handlers taken off its element: an offer that goes and
comes again hangs them once, so a drop is told once.
A view that can be dragged has
`CanDrag`; its `DragStarting` puts the view's words on the drag's data as
text, to be copied, and its `DropCompleted` says the drag ended wherever it
ended. A view taking drops has `AllowDrop`; a drag whose data holds text
where it takes words, or storage items where it takes files, is accepted
over it - `DragEnter` and `DragOver` say it is over, `DragLeave` that it
went - and its `Drop` reads the text, or each item's path and name, holding the
drop's deferral until they are read. The host layer's rule makes over once
and no leave after a drop.

What another application drops is handed over later, and the read ends on a
thread of its own (`readDrop`). The trap: XAML takes a deferral's end on the UI
thread alone. Completed where the read ended it throws `0x8001010e`; the words
or the files told after it are lost, and the drag's picture stays on the screen.
So the view is told, and the deferral completed, on the UI thread. No test can
raise XAML's `Drop`: `stateui_winui_drop_from_elsewhere` hands the same read a
package whose data comes from another thread, with an end that throws off the UI
thread as XAML's does.

A local value stays in Swift. The native data package advertises a private
format, and its enclosing drop surface accepts a move. A XAML button can
consume the pointer press before XAML starts its drag. The source observes
handled mouse and pen events and calls `StartDragAsync` when the pointer
crosses the system drag distance. The innermost draggable view owns that
press, so a tab inside a draggable panel header carries the tab. A shorter
press still selects it. [UIElement.StartDragAsync](https://learn.microsoft.com/en-us/windows/windows-app-sdk/api/winrt/microsoft.ui.xaml.uielement.startdragasync)
