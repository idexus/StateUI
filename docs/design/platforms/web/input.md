# Input on the Web

What the user does with the mouse, a finger, a pen or the keyboard reaches an
element as the host layer hears it ([the runtime](../../host/runtime.md)):
the element says what it listens for (`MountedElement.hearing`), and the host
turns the page's events into what the host layer hears (`hear`).

## Taps

A pointer's single tap comes from its press; a `click` gives the count of a
run, and a tap made with no pointer. A click on a `<label>` beside its control
- a toggle's words, a radio button's caption - is no tap of its own: the
browser clicks the control next, and that click is the one tap. An element the
user taps that is no control of the browser's own is a button for assistive
technology and the keyboard: it takes the focus, and Return or Space pressed on
it while it takes taps (`data-taps`) is a tap - a control keeps its own keys, a
field its spaces - a tap assistive technology makes, which the host layer answers at
once whatever the count asked for. The pointer's events are the DOM's
`pointerenter`, `pointerleave`, `pointermove`, `pointerdown` and `pointerup`,
where the pointer is told from the element's top left corner.

A pointer's tap is its press, taken as a button takes one by the host
layer's rule ([a press as a button takes it](../../host/runtime.md#a-press-as-a-button-takes-it)):
the relay follows a press on an element that hears taps from `pointerdown`,
the pointer the element's (`setPointerCapture`) until `pointerup`, and the
browser taking it - `pointercancel`, a layout capturing the pointer - is the
press taken away. So is a scroll of what holds the element while it is
pressed: iOS's WebKit scrolls a list under a finger and tells the page no
cancel, the row riding along under the finger to its lift. A press begun on a control inside - a button, a field, a
view hearing its own taps - is that control's. The element's `click` taps
only where no pointer made it - the keyboard's, a screen reader's - or where
the element counts a run of taps, as the page counts its clicks - a view
taking a tap a run answers its first. A list's
item takes its tap by the same press.

A button pressed leaves the keyboard with the field being typed in, as a
native button takes no keyboard of a field: the page's press on a button is
not let move the focus while a field holds it, so the program taking the
on-screen keyboard down finds the field still holding it.

The keyboard moves through a strip of tabs and a menu as a platform's own:
the arrows go from one to the next - across a strip as its words run, right
to left turning them about - Home and End to the first and the last, and the
arrow towards a submenu opens it; a menu shown takes the keyboard, and an
item that cannot be chosen is passed over. Only the selected tab takes the
keyboard's Tab (`tabindex` 0, the others -1), and a tab is selected as the
keyboard reaches it.

A listener is hung once for each kind the element asks for, and what it hears
reaches the element only while the element still asks.

A control answers every tap, however quickly the next follows: a button, a
field, a choice and an element the user taps take `touch-action:
manipulation` - in the window, on a sheet, in a popover, in a question and
in a menu - so
two taps in a row on a touch screen are two taps, never the page's zoom -
which the rest of the page keeps.

## A long press

The browser tells no long press: the relay waits the view's time, or StateUI's own,
from a press of a finger, a pen or the mouse's main button, and lets it go
where the press moves as far as a drag, lifts or is cancelled, or what holds
the view scrolls, as it does for a tap's press. A web view's document of the
page's site is heard too. The long press's click is taken before any view
hears it, so it is no tap.

A finger held on a button selects none of its words: a button is pressed,
never read, so every button the page stands - the page's, the bar's, a tab's
- stands out of the browser's selection and its callout, as a view hearing
taps does.

## A press dragged and a pinch

A view that hears a press dragged or a pinch takes the pointers pressed on it
from the page: it neither scrolls nor zooms the page under a finger
(`touch-action: none`), its words are not selected, and a pointer pressed on
it is captured, so its moves reach it wherever they go until it lets go. One
pointer is a press dragged by the host layer's rule (`DragRecognition`), past
four points for a mouse or a pen and ten for a finger, measured on the page -
the view it moves moves under it. A press dragged is no tap: its click is not
heard as one. A view that stops hearing them gives the page its touch and its
selection back - the selection its own words keep - and captures no pointer.

Two fingers are a pinch: its scale each step is how far apart they stand
against the step before (`PinchSteps`), where their middle is in the view; a
second finger ends the drag the first began, cancelled. A trackpad's pinch
reaches the page as a wheel turned with a key held - each turn of a hundred
points a step of e - or, in Safari, as its gesture, whose scale it carries;
the page's own zoom is taken from it, and a wheel standing still 150
milliseconds ends it (`HandReading.pause`).

## The hand over a layout

A layout an engine moves hears the hand by the pointer's events and the
wheel's (`WebElement+Input.swift`). The page keeps a touch across the
layout's axis for its own scroll (`touch-action: pan-y` for a horizontal
layout); the pointers pressed on it are read as one hand by the host layer
(`HandRecognition`), the layout's once it moves past four points along its
axis - captured then, its moves told since the
last with the event's time, from which the host layer reads the speed at its
lift. A first move across the axis leaves the pointer to the page. Until
the layout takes the press or lets it by, and while it holds it, the
browser's own drag of a picture under it is taken (`dragstart`): Chromium's
and Firefox's thresholds come before the four points, the one or the other
first by no rule, and their drag takes the pointer away, its lift never told
- the table dragged off as a picture rather than panned; Safari's comes
after. A press the layout let by leaves the browser its drag. A touch
the layout took is kept from the page's pan to its lift: the browser pans by
a touch's moves, not the pointer's, and with `pan-y` Safari starts a pan -
and cancels the pointer - once the touch has gone some ten points down,
however far it went across; so the layout's `touchmove`, which comes after
its pointer's move, is taken whenever the hand is the layout's, the relay
listening to it as it does to a wheel, not passively. A wheel
the browser measures in lines or pages turns notch by notch: each event a
notch the way it went, a step of the run to the next target. One measured
in pixels is told as a wheel and
taken from the page where the layout moved; a trackpad reaches a page as a
wheel, the system's momentum included, which the host layer tells by its
fading steps: the run is thrown from there, and the momentum after it is
taken from the page and moves nothing
([the hand over a layout](../../host/runtime.md#the-hand-over-a-layout)).

## A view the hand takes

A view saying its own drag hears the hand as a layout does, and keeps the
pointer from its press (`capture_press`): the page hands a mouse's moves to
what stands under the pointer, and a view follows the hand a frame behind -
a pointer leaving it in one step would tell it nothing, and the view would
stay where it stood. A press that went down on a control inside the view is
that control's, as a tap's press is; the view takes the pointer from it once
the hand is its own. A layout whose view is pressed hears the same pointer
as it comes up through it, and takes it from the view when the hand is the
layout's. The view hears that as the pointer's capture leaving it
for another element (`lostpointercapture`, the relay's `captured` naming
who holds it now): the browser hands the lift to the layout now, so the
finger ends the view's hand as it goes. A capture let go to nobody - a
range input the browser drags lets it go so - ends nothing. Kept open instead, the view's
hand held a finger that never lifted, and a later press on it - another
finger, as every touch is - joined that hand rather than began one: a card
turned away from once in a deck could never be pushed up again.

The page keeps of the touch only what the view's hand leaves it, said before
any move (`handTakesWay`): a view dragged up and down keeps `pan-x`, one
dragged across `pan-y`, one dragged every way `none`. Safari pans a touch
the page may pan once it has gone some ten points, the same ten a finger's
press goes before the view takes it; with no JIT the page answers too late,
Safari's pan comes first and cancels the pointer, and the view never moves
([the ways a hand takes from the page](../../host/interaction.md#the-ways-a-hand-takes-from-the-page)).

## A drag between views

A view's drag between views is HTML's own drag and drop, set on the element
by the relay (`offer_drag`). A view that can be dragged is `draggable`; its
`dragstart` carries the view's words as plain text, and its `dragend` says
the drag ended wherever it ended. A view that takes drops takes a drag of
plain text: its `dragenter` and `dragleave`, which come again for each child
the drag crosses, are counted, so it hears the drag come once and go once;
its `dragover` lets the drop land, and its `drop` hands over the words.
The view lifted is pictured as it is seen (`liftedAsSeen`): Safari on iOS
lays the drag's picture on a platter of its own - white, or black in the
dark - so a view whose background lets through what stands behind it, or
that has none, wears for that one picture its backgrounds laid over those
behind it, down to the first that hides what is under it. The platter is a
rectangle, and past a view's rounded corners its color showed - black in
the dark: on iOS the picture is a copy of the view on a square of what
stands behind it, as large as its box (`setDragImage`, which Safari there
honors), gone once the drag has it. Elsewhere the browser draws the
picture's corners clear, and the view itself is the picture. A
drag event stops at the innermost view that answers it. The host layer's
rule makes over once and no leave after a drop. A view taking files takes a
drag holding `Files`; its drop keeps each `File` as the relay keeps a chosen
one, under a number of its own.

## A disabled view

Every element takes the enablement `presented(_:)` gives it: a control the
`disabled` attribute, any other element `aria-disabled`, a control in a
disabled branch disabled with it; the host layer hears nothing of the hand in
any element there.

## The keyboard's focus

An element hears the keyboard coming into it, or into anything in it, and
leaving it all: `focusin` says it came, and `focusout` that it left unless
the focus went on to something inside it (`relatedTarget`) - told once a
change. The program's `focus` and `unfocus` are the element's own `focus()`
and `blur()`.

## The keys that scroll the page

A page's scroller is an element inside the window, and a browser scrolls by the
keyboard the scroller the keyboard or the last press is in: until the user
presses somewhere, Page Down and the space bar would reach nothing. So the relay
takes those keys - Page Up and Down, Home and End, the arrows, the space bar -
where they come to nothing: from the page itself with no press in sight, and,
but for the space bar, from a button or a link standing over the scroller. It
scrolls the page's own (`data-page-scroller`, the host layer's `pageScroller`),
the largest in sight where several stand side by side, the sheet's while one is
open. A press in any scroller hands the keys back to the browser, and a key a
shortcut or a control took is never taken again.

## A shortcut's key

A shortcut's letter or digit is the one the user's layout writes on the key
pressed - a German keyboard's key in Z's place writes Y, a French one's in
Q's place writes A - as a desktop's own applications read it (`key.key`,
lowered: Shift writes a capital). Where the layout writes no Latin letter or
digit there - a Russian layout, a French digit row writing marks, a key Alt
turns on Apple's keyboards - the letter or digit of the key's own place
(`key.code`) stands in, as the platforms' shortcuts do; a key that is no
letter's place, `/`, is what it writes. The relay hands both, and Swift
weighs them (`WebShortcuts.character`).

A key taken before any shortcut never reaches one (`takenInFront`): the page's
listener stands on `body`, where every key ends up. A question standing open
takes every key and an open menu every key with no modifier held, wherever the
focus stands, and an open popover Escape, which closes it. A field behind them
hears none of these: a bare key meant for a menu submits no field that has the
focus again, and Escape discards no edit under a popover. Tab that takes the
focus out of a menu closes it as the focus moves, so the field it reaches has
every key from the next one on. A strip of tabs holding the focus takes its
arrows, Home and End, which move along it. Return presses the button or the
link holding the focus, Space the button, or turns the box - the browser's own
answer to the key going down, which taking the key would stop - so Return on
Cancel is Cancel's, though the page's main action states Return. The other way
round, a key a shortcut took moves no tab and no menu's entry.

## What takes no input

An element that ignores input - as the tree says, or while it fades out -
takes no pointer events, nor does anything in it, so what lies under it takes
them: `data-ignores-input` sets `pointer-events: none` on it and on all it
holds, a layout's children that let input through included. A layout that
lets input through takes none beside its children, while each child takes its
own.
