# Controls on Android

How the Android Views host presents the controls a user changes - a switch, a
slider, a field - and hears what the user does to them. The value a control
carries belongs to a state; the host writes the control where the tree
changed that value and reports the user's change back
([patches](../../host/patches.md)).

## One listener a view

Android tells a view's owner what its user did through listener interfaces:
a click, a turn, a thumb moved, words typed, a Return. The Java layer has one
listener class for all of them, `StateUIListener`, made for one view with that
view's number, which forwards each call to Swift by the number
([JNI](jni.md)). A view hands the same listener to every setter it needs, so a
field's typing and its Return reach the same Swift view.

## The hand over a layout

A layout an engine moves hears the hand through its view's one listener
(`StateUIGestures`): a finger, followed by a `VelocityTracker`, and a
wheel's notches (`ACTION_SCROLL`, by the platform's scroll factor). The
listener sees each touch before the layout's children do (`StateUIWatch`,
as a view made of parts): a card answering a tap takes the finger down, yet
once the hand claims it the card's press is called off. The listener tells
each finger as it goes down, moves and lifts (`finger`), and the host layer
reads them as one hand (`HandRecognition`, past Android's touch slop from
where the fingers' middle went down): a finger down decides nothing and
leaves the parent free to intercept; the first move past the slop claims the
hand along the layout's axis or leaves it - claimed, the layout takes the
rest of the touch and forbids its parent to intercept; left, a page's
scroller takes it. At the lift the tracker's speed goes with it, read where
the finger stands on the screen: the tracker is given each touch moved there
from the view's own points. The trap: a view the hand takes - a card thrown
away - follows the finger, so in its own points the finger stands still or
goes back; a tracker fed those reads a short fast throw as none, or as one
the other way, and a card the finger threw past its threshold comes back. A wheel's notches - Android's scroll
axes count them, a part of one for a fine wheel - are told as notches
(`notched`), each a step of the run to the next target.

A scroller's own views carry its listener as well, for the finger's hold on
them. Where the listener sees the touches first, a touch coming again from
such a part is the part's own (`StateUIListener.seesBefore`): shown the
gestures twice, the touch called off in the parts as the hand takes it would
end the hand it began.

## A disabled view

Every view takes the enablement `presented(_:)` gives it with Android's own
`setEnabled`: a control in a disabled branch is off as a disabled one is, and
the host layer hears nothing of the hand in any view there.

## Nothing the program writes is heard

Every native write of an element - a patch applied, a display frame
presented - runs inside `ProgramWrite`. Android calls a switch's, a slider's
and a field's listener while the value is being set, so the listener's call
during that write is the write's echo, and the element reports nothing. A
control does not keep a flag of its own.

## A toggle button's words

A toggle lays out its label at the destination width while its box moves.
The switch stays at the end and the check mark at the start, including in
right-to-left layouts. Only the opposite edge adjusts its padding, so the
mark remains visible while the words appear. A button centers its label.

A toggle's button is Android's `ToggleButton`, which shows its own "on" and
"off" in place of its text each time it turns (`textOn`, `textOff`); the host
writes the toggle's words to both as well as to its text, so they stand as it
turns, and none to both as the view is made: a toggle that says no words is
handed none after. Its picture stands as a button's does (`StateUIViews.setIcon`): a
compound drawable before the words, or alone a layer in its middle. It is a
raised button: its elevation draws it over the flat views beside it whatever
their depth.

## A long press

Android sends the long click to a button inside a draggable row. If the
button has no menu, drag or long press of its own, forward that hold to
the nearest ancestor carrying a local value. The row supplies the drag
shadow and the button supplies the finger's screen coordinates. Refresh
the long-click listener when the row gains or loses its drag.


A long press is decided in one place, the host's (`AndroidView.longClicked`),
through the view's one long-press listener: a button's own menu - a split
button's or one a long press opens, the road TalkBack offers - unless the
button holds a context menu, which takes it (`ButtonMenu.opensContextMenuHeld`,
asked as the press comes), else the view's long press, where it is no drag yet, and its drag, else nothing the host takes, and
Android goes on to the view's context menu. A long press taken is no tap of
the listener's counting, and comes after the system's time: a view keeps
none of its own. As Android's click, it lasts while the finger stays on the
view: a press that moved, short of a drag the view hears, is still held. A control that takes its own press - a slider, a scroller,
a list, a canvas, a stepper - gets no long click.
A view hands that listener on while a long press is its to decide and takes
it back after, still taking a long press where it took one of itself or
offers a context menu.

## A drag between views

A view's drag between views is Android's own drag and drop, through one drag
listener a view (`StateUIDrags`). A view that can be dragged starts a drag
on a long press - Android's gesture for it, as the host decides one
([a long press](#a-long-press)) - carrying the view's words as
plain text, its shadow the view, the view's number its local state; a view
that takes drops takes a drag of plain text as it starts. The listener tells
the host the drag over the view at each of Android's entering and moving,
its leaving and the drop with the clip's text; the long press tells a drag's
start as it begins. Its end the view's window hears, wherever it ended, and not
the view: Android tells no end to a view taken off its window meanwhile - its
page covered by the folder a drag over it opened, or a kept view given to
another column - nor to a disabled one, and the view would go on offering what
that drag began with. The host layer's rule makes over once and no leave after
a drop. The clip's description alone says as a drag starts who takes it: words
as plain text, documents as anything but. The drop has the items: one with an
address is a document, a text document too, and goes to a view taking files -
the drop asks the activity for leave to read it, kept while the application
runs, and hands over its address and name; words are the text an item holds,
empty as they may be, and an item with none is no words.

A private local value uses the platform drag session and the source view's
shadow. Its enclosing drop surface receives the position. Text fields
decline the private payload, so a drag across an editor still reaches the
surface. The source hears cancellation when the session ends outside it.

## A slider in steps

`SeekBar` moves in whole steps from zero. The host gives it ten thousand steps
across the range and turns a step into a value and back, so a value the user
reports has the range's ten-thousandth as its finest step. An arrow key moves
it a hundredth of the range, as on every host (`RangeArithmetic.sliderSteps`);
the `SeekBar`'s own is a twentieth, and setting its steps sets that again, so
the host gives the key's step after them. A new range keeps
the value the thumb stands at, inside the range, unless the tree wrote a new
value with it: a hand on the thumb is never argued with.

## A field and its words

A field reports all its words after every change, and a report comes back as
the value of the state it carries: the host writes the words only where they
differ from the field's own, so the render a keystroke causes leaves the
user's words and caret alone. Words the program writes put the caret after
them.

`maximumLength` counts characters, as the contract does. The field keeps the
first characters that fit and writes them back, as the program, when typing
goes past the bound.

A password field is a field whose input type hides what is typed. Android
resets the typeface whenever a password's input type is set, so the field puts
its weight back after it - made read only or editable again too, which sets
its input type again.

A text field, a search field and a text editor are one `EditText` of three
kinds. A search field is a field whose keyboard's return key is captioned for
a search; a text field's is Done until the tree names one, so the
platform's own return takes the keyboard down
([the keyboard down](../../types/keyboard.md#the-keyboard-down)). An
editor takes several lines, standing from its top, and Return starts a new
one. One that does not grow with its words is one line tall where nothing
gives it room, and scrolls within the room it is given; one that grows is as
tall as its lines. The words and the placeholder stand across each kind where
`horizontalTextAlignment` says - the view's gravity across - and down where
its kind stands them.

## What typing is given

A field's traits ([what typing is given](../../host/runtime.md#what-typing-is-given))
are its input type: numbers and telephones their own classes, an address and
a link their text variations, capitals at each sentence where the traits put
them, correction where they correct - not in a password - and no suggestions
where they do not predict. A new input type resets the typeface, so the
field puts its weight back after it, as a password does. Android has no
switch for spell checking alone: its marks go with the suggestions, which
prediction turns off.

## An editor a line tall

An editor that does not grow stands a line tall where the tree states no
height, whatever its words hold, and scrolls within that line. Android's text
layout gives the last of its lines the font's padding below it, so the first
of several lines stands lower than a line laid out alone: an editor limited to
one line would shrink as a second line arrives. The host measures such an
editor at a line alone - the font's full height, its padding included where
the view includes it, and the view's own padding - and a height the tree
states still wins. The view holds no `maxLines`: a text view limited to one
line keeps a taller room's other lines back and shows only the caret's line,
so the measure alone makes the editor a line tall, and a taller room shows
every line it holds. Placed taller, the editor keeps no more scroll than its
words leave: Android keeps the scroll a shorter box took to show the caret.

## Return, once

A keyboard's action reaches the listener with no key event; a hardware Return
reaches it as the key goes down and again as it comes up. The listener
submits on the action and on the key's release, and takes the key going down
itself, so one Return is one submission. A Return submitted as it went down
would leave its release to the view the submission put the focus on - a field
of the page it showed - and out of touch mode Android takes a Return released
on a one-line field it did not see go down for a move to the view below it:
a scanner's Enter would press the button there. An editor's hardware Return
is its own and starts a new line.

## The background a view is made with

A button, a field, a switch and a slider draw their own background. A color
the tree describes replaces it, and a color the tree takes away gives back
the background the view was made with, read before the first change.

A background brings its own padding - the room a button's drawing leaves
around its words - and Android takes the view's padding from each new one. A
padding the tree describes is put back over it, so a button with a color and
a padding keeps its room; one whose padding is taken away gives back the
padding it was made with.

## A layout does not delay a press

A layout that does not scroll tells its children to show a press at once.
Android's default holds a press back in case the touch becomes a scroll,
which makes a slider inside a layout wait for the finger to move before its
thumb follows.

## A tap on any view

A view with a tap handler is given the same listener a button has, and a
click on it is its tap: Android's own touch handling decides what a tap is,
and a drag that becomes a scroll is no tap. A view whose handler goes away is
no longer clickable, so it stops taking touches. A view that ignores input -
a StateUI layout the tree says ignores it, or any view while it fades out -
takes no touch, nor does anything in it, and the touch goes to whatever
stands behind it: the StateUI layout holding it passes it by
(`StateUIViewGroup.setIgnoresInput`).

## A text's words

A text's words stand in the theme's primary words color
(`textColorPrimary`) where the tree colors them not, as Android's own body
text; a `TextView` made bare reads its text appearance, whose color is the
secondary one. A text's words are one text, or the runs its spans describe as the host
layer reads them (`textRuns`), laid down as one spanned text: each run in its
own color, size, family, weight, background and decorations where it has
its own.
A run's size is in points the user's font scale applies to, as the label's
is. The label's letter spacing is in points and Android counts it in the
text's own size, so it is worked out again whenever the size changes; a
run's own spacing is not drawn, as no span of Android's spaces letters. A line that is
cut or truncated is one line and only a truncated one says so; otherwise the
label wraps, to at most as many lines as it allows, the last of a limited
number ending with an ellipsis (`ellipsize` at its end). A stated width, within
the room its layout offers, is the width a view is measured at, so wrapped
words are as tall as they will stand.


## A listing's spans

A listing is one text of hundreds of runs, and Android looks among all of a
text's spans for the ones over each line, each stretch of one look and each
letter it paints: spans twice as many cost four times the work. So a run gives
a span for each part of its look apart, and neighbors sharing a part stand under
one span of it (`AndroidRunSpan.shared`): a listing in one size and many colors
is measured under one size, its colors, which measure nothing, only painted.
The words come whole into a `SpannableString`, whose spans are written to its
end; a builder sorts its spans again at every one it takes.

## The user's text size

Words follow the user's font scale (`isFontAutoScalingEnabled`, on unless
said) in Android's own unit for it: a size stands in scaled pixels, and in
density-independent ones where the words do not scale - the theme's own size
said in the same unit where the tree gives none, so `getTextSizeUnit()` tells
which. A run sized differently from its label is an `AbsoluteSizeSpan` in
pixels where it scales and in density-independent points where not. A
picker's rows take the unit too, at the theme's size of each row's layout
where the tree gives none.

## A control's content

Android's `Button`, `Switch`, `CheckBox` and `ToggleButton` draw words alone
and hold no view, so a control made for content is placed as a layout of the
host's own (`AndroidControlContent`): the control the whole of it and, over
it, the content in the room the control keeps for its words - a button's
padding; a toggle's compound padding, which holds its switch or its box, and
a switch's gap beside its thumb, which Android keeps only where it draws
words. A tap on a toggle's content turns it as a tap on its words does. That layout is what a parent measures, places, moves and fades
(`outermost`), as large as the content and the padding ask; the button under
the content stays the control - its face, its ripple, its focus, its menu and
its name, the host layer's words for it - and writes no words of its own. The
content hears nothing, so Android hands a finger put down on it to the view
under it, the button. What the layout measured is forgotten as something in
the content changes: the walk that forgets the layouts above a change tells
the button's too, which is no element's view. The room a menu's mark or a
split's arrow takes is the button's right padding's, so the content, inside
the padding, keeps clear of it.

Android draws a raised view over the flat ones beside it whatever their
order, and hands them a touch in the same order; the theme raises a button
standing in a window, a pressed one higher. So the content stands above the
button's face in depth (`AndroidControlContent.depth`, `translationZ`), higher
than a theme raises a button, and casts no shadow there (its shadow colors
clear): an opaque face never covers it, and - hearing nothing - it lets the
touch through to the face. A test stands its views in no window, where
nothing is raised: it raises the face itself to see this.

## A button's size

A button is as big as its words and its padding. Android's theme gives every
button a least size of its own - 88 by 48 density-independent pixels - which
would widen a short caption and push a row of buttons past a phone's edge;
the host takes that floor away as it makes the button, and a least size is
then the author's, `minimumWidth` and `minimumHeight`, as on every host. The
stepper's buttons keep a square of 48 points, the room a finger needs, as
the stepper's own choice.

Android draws a button's icon at the edge of its padding and centers the words
in what is left, so a button laid out wider than its words would stand them
apart. Where it is placed, the host adds to each side of the padding what the
icon, the gap and the words leave (`ButtonArithmetic.sideRoom`,
[a button's picture and words](../../host/layout.md#a-buttons-picture-and-words)),
and measures the button as if that room were not there.

## A button's look

A button says nothing of its look and keeps its theme's: a background with
its own pressed ripple. A fill, an outline or corners make it one shape -
the host's shape drawable - under Android's pressed ripple in the theme's
highlight color, kept within the same shape, so a drawn button still
answers a finger as the platform's do. The shape dims while the button is
disabled, to the theme's `disabledAlpha`, and so do words in a color the
tree gave, as the theme's own colors do. The theme lifts a button, and its
shadow falls under the whole outline: a shape the page shows through - a
see-through fill, an outline alone - says its outline is clear, as Android's
own drawables do, so no gray shadow shows inside it.

A role draws where the tree draws nothing of its own ([a button's
role](../../host/layout.md#a-buttons-role)): the main action wears the
platform's colored button - `Widget.DeviceDefault.Button.Colored`, its
background and its words' colors - and a destructive one's words the
theme's `colorError`.

An icon beside words is a compound drawable at the picture's own size,
before, after, above or below them, the icon spacing apart or the
platform's gap. With no words it stands alone in the middle of the button,
over its background, sized to the room inside the padding: fitted, as `.fit`
and `.fill` both say - a button has no covering scale - stretched, or at its
own size for `.center`. That size is worked out as the button is placed, and
sent again only when the room changes.

## A button's menu

Android's Views draw no menu button and no split button, so a button holding a
menu is Android's own button, its menu a `PopupMenu` at the button, written as
it opens. Where its click opens the menu, an arrow pointing down - Material's
`expand_more` - stands after its words, in their colors, and the button keeps
room for it beyond its padding, so its words never run under it. A split
button's arrow stands at its right edge in a part of its own, set off by a
line: where the finger went down on it, the click opens the menu rather than
being the button's, and a long press opens it too - its context menu's
instead where it holds one. TalkBack takes no part of a press, so the arrow is
an action of the button's own node, named by the platform's word for more
(`ButtonMenu.arrowWords`), with an id no author's action takes: performed on a
button taking presses, it opens the split's menu - on a disabled one nothing -
and the application hears nothing of it. It goes
through the one writer of what a reader meets, beside the element's actions.
A held menu opens with a long press. The arrow and the line are layers of the
button's foreground, which an icon standing alone shares.

## A link

Android has no link control of its own, and a `URLSpan` would open its
address itself through the text's movement method. A link is the button's
view in a link's form (`AndroidButtonView.kind`), made over a `TextView`
where a button is made over a `Button`: in the theme's link color
(`getLinkTextColors`) - or the tree's color - dimmed while it cannot be
chosen, as the host dims a color of its own (the theme's link colors dim
nothing) - underlined by its paint's flag, focusable, its click and its
press heard as a button's, its picture, room and box the button view's own.
The host layer opens the address (`host/runtime.md#a-link-chosen`).

## A color picker

Android has no color picker of its own: neither the platform nor its own
libraries offer one, and Google's applications draw their own swatches. The
element is not planned on Android (`AndroidRealization.notPlanned`); a tree
holding one shows the host's unsupported view in its place.

## A picker

A picker is Android's dropdown spinner. A spinner always shows one of its
rows, and StateUI's selection may be none, so the first row is the title: the
closed field shows it, in the theme's hint color, while nothing is selected,
and the open list leaves it out; a selection is the row after its index. Android
tells a spinner's selection as it next measures or lays the spinner out -
the row it started on, then the program's - when the program's write is long
over, so the picker itself knows the row the program's selection stands on, and
a report of that row, or of the title's, is no change. The picker is given
its options where they changed and the selection only where the tree changed it
or them (`PickerOptions`): a new title leaves the user's selection standing.
Its rows' words are sized in points the user's font scale applies to, as a
label's are. Offered as radio buttons or segments, it is a radio group
(`StateUIChoices`) - a column, or a row - whose buttons keep the words' look
last given, the options that come after included, and take the size and
colors a bare radio button has where the tree gives none. Offered as a bar of
tabs it is the row a tabbed view has (`StateUITabs`), standing by itself on the
theme's ground of what floats, round at its ends. An option's picture stands
before its words, over them on a tab, or on the side its label says; words out of
sight are the view's content description, which TalkBack reads it by, and the
open list's rows say their words whatever the field shows (`StateUIViews.show`).

A `TextView` draws the picture beside its words at its own edge, however wide it
is, so in wider room the two would part. The closed field is therefore as wide
as what it shows, and the spinner stands it across the field as the words are
aligned; a tab, whose width is its share of the bar, pads itself on both sides by
half of what the two leave (`Tab.onMeasure`).

Android's own rows run words longer than their field past as a marquee, and
squeeze the ones that nearly fit instead: a field exactly as wide as its words
had them squeezed, then cut as it was measured again. The picker's rows end
long words in an ellipsis, so a field as wide as its words shows them whole.

The bar shares its width equally among its tabs, so at the width it asks it asks
for as many of its widest as it has. A tab's icon takes its color by its own
drawing, never by the text view's tint: a tint taken off the view again leaves
an icon with no color at all, which draws black (`StateUIViews.tint`).

The list opens on the user's tap or on `isOpen`; the spinner tells every
opening and closing, and the host layer's rule (`PickerOpening`) hears only
the user's. It takes the window's focus while it shows, and the focus coming
back is the list closing - Android has no call for it. Nor does it let a
program close the list: `isOpen` set to false leaves it to the user.

## A day and a time

A date picker and a time picker are one field of the host's, showing the day
or the time in the user's locale as its format says - a day's `DateFormat`
short, medium or long ("d", "M", "D"), a time's `TimeFormat` short or medium
("t", "T"), the short time following the user's choice of a 24-hour clock -
and opening the platform's own calendar or clock, within the bounds the tree
gave. A day and a time stand by the host
layer's rule (`CalendarArithmetic`): a day not in the calendar keeps the day
shown, one past the bounds stands at the nearer, and a time is added up from
midnight. The user's choice is written into the field and reported; the
program's day or time is only written. The field tells every opening and
closing of its dialog, and only the user's are heard (`PickerOpening`); a
field that leaves, or comes to show another value's day or time
(`AndroidDateFieldView.shows`), closes its dialog, which keeps a choice until
its OK.

## Work under way

A progress bar is Android's horizontal bar, the share done in 10 000 steps.
A spinner is Android's turning bar: it is drawn only while it
runs, and keeps its room while it does not, so starting the work moves
nothing around it; hidden, it takes no room.

## A stepper

Android has no stepper, so the host builds one from its own buttons: one a
step down, one a step up, side by side, each off at its end of the range,
each named to TalkBack in the library's words (`ControlWords`), in the
system's language. A
step is the user's report, held in the range; the value the tree writes is
put where it said, within it.

## A web view

A WebView is Android's own web view, standing in a holder. Where its web
process dies - a crash, or the system reclaiming memory - Android leaves the
view unusable: the holder makes it again, blank, and the element hears the
process ended; a reload shows the page again. A navigation is reported as it
starts and as it ends, with why it happened by the host layer's rule - the
step the program asked for, else a new page, since Android tells no reason -
and how it ended: an error on the page itself makes it a failure, a timeout
its own. A page crosses with the name the view asks by, the name written
first: written while a page loads, Android leaves that page out of the
history, and there is no way back to it. A document written in place with
no address of its own is gone to as a `data:` address by the host layer's
rule ([a document with no address](../../host/web.md#a-document-with-no-address),
`WebDocumentAddress`) - Android's web view takes an address of at most 2 MB, so such
a document stays under about 1.5 MB, or is given an address. Whether there
is a page behind and ahead is said when it changes. A script runs in the page
and answers later, by ticket, with the JSON Android hands back read as text
by the host layer's rule ([a script's answer](../../host/web.md#a-scripts-answer)).
The web view runs the page's scripts and keeps its storage, and lets go of
its page and its web process when its element leaves - or its process dies -
answering every script still waiting that the page went, as Android calls
nothing back from a web view gone.

`WebReloadSource` keeps the complete source while its native load is pending;
reloading at that point reissues the new source instead of the preceding
page Android still holds. The adapter follows the requested page through
its start and finish callbacks. Once it arrives, a fetched or data address
uses native reload; authored HTML with a base keeps its bytes, as in
[the shared reload rule](../../host/web.md#the-source-to-reload).
A native navigation or an accepted history step takes over from that source.
The user agent is set before a new source; reissuing it preserves the native
setting. After the web process dies, the holder's existing recovery still
restores the page it held.

## The keyboard's focus

`focus` answers whether the view took the keyboard; a view laid out with no
room refuses it, as Android refuses it. A web view's page takes the keyboard,
not the frame holding it, so what hears the frame's focus hears the page's.

A view taken out of the window loses the focus to the first view that takes
it (`rootViewRequestFocus`), even when it is put back at once. So whatever
moves a view between parents gives the focus back. The tree's move of a kept
view does it through `prepareToMove`. A layout's own moves - a split view's
panes taken into a scroller when they no longer fit, a group arranging the
children it holds - go through `setChildren`, which remembers the view holding
the focus in what it takes out (`AndroidDisplacedFocus`) and gives the focus
back as soon as that view stands in the window again; the outermost
arrangement forgets it at its end, so nothing holds a view gone for good.

When a focused editor leaves for good and no other view takes focus, the
input method can still react to a hardware digit and open the keyboard.
The first Back then closes that keyboard. After Android finishes detaching
the field, the host gives the input method a non-editing target, the window
root. Posting the request lets the old keyboard close first. A new focus
or a window that lost focus cancels the handoff. The root gives up its
temporary focusability on blur. This keeps a scanner's Return away from
the first button on the new page.

A view a layout gives no room while it holds the focus - an editor a rotation
squeezes for a moment - loses it as well: Android drops the focus of a view
placed with no size and hands it on. The element holding it - found as the
keys find theirs (`KeyPresses.holder`), a sheet an arrangement keeps apart
from its pages included - claims it back by its mount, holding no view: at the end of the host's own work it asks for the
focus again, which Android grants once the view has room. A focus moving
inside the host's work - an arrangement, a placement, an element taking its
values - is Android's and goes unheard, the claimer's loss included; one
moving outside it is the user's or the program's, whose acts run outside it,
and it ends the claim, the held loss told then. An element its identity scope
keeps out of the tree for a moment - a rotation swapping one arrangement for
another - still claims while its view lives; one that leaves claims nothing.

## What assistive technology meets

A view's accessibility crosses in one call: the name a test finds it by, the
words read for it in place of its own and the hint read after them, its kind
and its value, whether it is a heading, and whether it - or it with
everything in it - is met at all. The name, the hint and the kind are the
view's node's, written as the node is made; the rest are the view's own.
TalkBack says a node's kind by its class, so a kind is the class of the
widget TalkBack names it by - a button `Button`, a toggle `ToggleButton`,
something adjustable `SeekBar`, an image `ImageView`, words `TextView`;
Android names no class for a link, which is said as its view is. A value is
the view's state description, which Android has from 11. Its actions are
actions of the node, numbered from a base no action of Android's uses, and a
view that says it is adjustable offers a slider's scrolls forward and back,
which TalkBack's swipes perform as its steps. A view the element says nothing of is as
it is of itself: a text is met, a layout as Android decides, so its own
presence is read once, before the element first says. Android marks a
heading but not its level.

## Gestures

A view has one listener, and what its element listens for
(`MountedElement.hearing`) is told there from the touches and the hovering pointer the view
gets, in points, and heard by the host layer's rule (`MountedElement.hear`):
taps, a press dragged, a pinch, two fingers turning, and the pointer. One
tap is the view's press, taken as a button takes one by the host layer's rule
([a press as a button takes it](../../host/runtime.md#a-press-as-a-button-takes-it)):
the listener tells it as it goes down, moves, lets go or is taken away - a
scroller around the view intercepting the touch - where it stands in the view,
and where the view's click is only that tap it calls the click off as the
touch lifts, so a click comes from no touch: a screen reader's, the keyboard's,
which taps at once. A view whose click is its own - a button, a link, a
switch's turn (`ownsClick`) - keeps its click; its tap is the press all the
same. Android's own click is no button's here: a finger that leaves the view
and comes back clicks nothing, where the press taps. Where more taps make one, the listener counts
quick taps near each other as Android measures a double tap - Android itself
counts no run past two - and tells each with its place in its run; a view taking
a tap a run is left to its press, every tap one, as a touch's tap starts its own run. A press is
told as it goes down, moves, lets go or is taken away, measured on the screen,
since a view that follows its drag moves where its own touches are measured,
with the same point in the view beside it, where a pan says it is (`at`);
it is a drag by the host layer's rule (`DragRecognition`) once it passes
Android's touch slop, and the listener, told so at once, takes the rest of the
touch - the view's own press and click are called off. A press of more than
one finger is no drag, as the host layer's hearing says. A swipe is the
drag's end, far enough, in a direction asked for - the host layer's too. A
view that listens for a drag or a pinch keeps its touch from a scroller around
it, so a drag that starts on it is its own. A pinch is Android's own: it
starts once Android tells it apart, takes the press away and calls off the
view's own click - a touch that pinched is no tap, however still the finger it
ends with - scales from there, and ends where it was last centered, cancelled
where the touch was. A view with no handling of its own is
given the whole touch; a control keeps its own.

A touch reaches the view in front and those around it alone, as on every
platform: a layout (`StateUIViewGroup`) hands a touch down to the frontmost
child under it - in the order it draws them - and, where that child takes
none, to its own handling, never to a child behind it, which Android's own
dispatch would offer it to next. A child hidden, clear or scaled to nothing -
whose matrix turns no point back - is passed by, and so is a plain view
answering no tap - a sidebar view's shade, a column's edge -
which only draws. Where the touch lands on no child, the layout's own area
has it, unless it lets input through (`letsInputThrough`): then it is as if
the layout were not there, and the touch goes on to whatever stands behind
it. An overlay lets a touch beside what it holds through to the page under
it.

The layout forwards `requestDisallowInterceptTouchEvent` to its parent.
Its own dispatch skips the per-gesture reset in `ViewGroup.dispatchTouchEvent`.
Caching a child's request in the layout would suppress the same request
on the next drag. The native scroller honors each thumb drag until release
or cancellation and can take the next independent scroll.

Each finger is its own: one going down while others are held lands by the
same rule on the view under it, and every view hears its own fingers alone -
the first as the touch's beginning, the last as its end, another's coming and
going as a move of its own - so a switch pressed beside a view the hand
drags is pressed, and the dragged view is pinched by no finger of the
switch's. A finger landing where no child takes it joins the view the touch
first went to, as Android's own dispatch splits a touch; two fingers on one
view are one stream, its pinch. The trap: a layout that hands the whole
touch to the child its first finger lands on gives it every later finger too
- a second finger on a button beside a held view pinches the view and
presses nothing.

A view's fingers are told where they stand on the screen as well as in the
view, by the raw points the hand reads. An event made of some fingers alone
has its raw points where its points are made, so they are made on the
screen and moved into the layout. The trap: made in the layout, the held
finger stands, for as long as the other is down, as far from where it is as
the layout stands from the screen's corner - the table under the hand jumps
while a button beside it is pressed, and comes back as it lifts.

A view made of parts - a stepper's two buttons, a web view's page - would hand
its listener only what no part takes, so its gestures see the touches and the
hovering first, before the parts do (`StateUIWatch`): a drag or a pinch under
way takes the rest of the touch from the parts, which are told it was called
off, and a touch no part takes stays the view's where its element listens.

## A text role

Android Views' type scale is the platform's Material one: `.display` stands
at Display 1's 34 points, `.title` at the Headline's 24, `.subtitle` at the
Title's 20 in medium, `.headline` at Body 2's 14 in medium, `.body` at Body
1's 14 and `.caption` at 12 (`AndroidTypeRamp`). The size and weight the tree
gives stand over the role's (`TextLook.standing`). A weight is a typeface of
the family - the platform's where it names none - at the weight's number
(`Typeface.create(Typeface, int, boolean)`), which carries the slant; with no
weight, the view's style bits slant the platform's face. A run's weight is a
`TypefaceSpan` of such a typeface. Digits of one width are the font feature
`tnum`: a view's `setFontFeatureSettings`, a run's `StateUIDigitsSpan`.

## A font's family

A family reaches `Typeface.create` by its name (`AndroidTypeRamp.familyName`):
a name the tree gives, and Android's own generic families for the two the
platform has - `monospace` for letters of one width, `sans-serif` for the
platform's own font said. A view and a run take the same typeface, a run as
its `TypefaceSpan`.

## A field's selection

Android's `EditText` has no listener for its selection: it says a selection
moved to itself, `onSelectionChanged(int, int)`. The relay's field is already
its own subclass (`StateUITextInput`), so it overrides that method and hands
the two ends on to the Swift view of its number (`StateUIHost.selectionChanged`),
with whether an input method is composing. The number is the constructor's:
the platform's own constructor calls the method before the subclass has one,
and that call is left out. The Swift view counts the UTF-16 units as
characters and tells the tree what the host layer's rule lets through
([a selection told](../../host/runtime.md#a-selection-told)); the program's
words and selection are written inside `ProgramWrite`, in which the
platform's call arrives.

An input method that finishes its composition as it stands changes no words,
and the platform reports none. The relay's input connection hands the field's
words on as typed, no longer composed (`StateUIHost.textChanged`), only where
a composing span stood: the field's bound then cuts them, and the caret after
them is told once. Finishing where nothing was composed tells nothing, so a
caret the program put is never reported as the user's.

## A field's outline

A field the tree outlines or shapes (`stroke`, `lineWidth`, `shape`) is drawn
as a shape in place of the theme's underline - its ground, its outline and its
corners, fitted to each size it is placed at - and with neither stands on its
ground alone, or on the theme's look.

## The language of the words

Android gives a view no language of its own: TalkBack reads it, and the
keyboard offers its words, in the system's language. A view showing words -
a text, a button, a field, a link, a toggle's label, a day's or a time's
field - sets them by the language its branch is written in
(`setTextLocale`): where it breaks them, how it hyphenates them and the
typeface a script falls back to. The language is `.partial` on those
elements and `.notPlanned` on every other.
