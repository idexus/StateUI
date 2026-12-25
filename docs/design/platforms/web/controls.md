# Controls on the Web

Every control is the browser's own element, in the look the host's
stylesheet gives it ([the look](look.md)), light or dark as the user's system
is, until the application gives it a look of its own.

## A view

A view holds one DOM element, which the relay keeps under its number, from
the view's making until its element leaves the tree: it then takes the
element off the page and lets go of every listener hung on it. A CSS property
is sent only when its value changes.

## Drawn over its place

A view moved, turned or scaled about its pivot is drawn with the host layer's
matrix (`HostDrawingTransform.matrix`), as `matrix3d` from the view's top
left corner, for the view's size in its layout: the order of the moves and the
platform's sense of a turn are the host layer's, once. The matrix's words are
kept with the transform and size they were written for: a run moving a view
on, frame after frame, writes its `translate` again and not sixteen numbers
it has not changed - words made of numbers cost a browser with no compiler for
WebAssembly most of a frame.

## What assistive technology meets

An element's words for assistive technology are ARIA's: its label
`aria-label`, what it does `aria-description`, its level as a heading the
`heading` role with `aria-level`, hidden with what it holds `aria-hidden`,
hidden alone the `none` role, its value `aria-valuetext`. One writer says the
role, from all the element is: skipped, else a heading, else the kind it says
- `button`, `switch`, `slider`, `link`, `img`, `paragraph` - else its own - a
container the user taps a button - so a tap coming or going leaves a heading
a heading. An element left out alone says nothing of its own - no label, hint,
value or level - as ARIA meets an element with words whatever its role says.
A control of the browser's own - a button, a field, a toggle's box, a slider,
a bar's progress - takes focus and a role of itself, and a view saying a state
of its own - a spinner busy - carries ARIA the browser meets it by, whatever
role the page gives either; left out, such a view is hidden whole
(`aria-hidden`), all it holds being its own, and the keyboard still reaches a
control.
Its identifier, which a driver finds it by, is `data-identifier`.

## Words

A Text is a `<span>` whose words wrap at the width it is given and keep their
line breaks. A font, a color and the room around the words are CSS's
`font-size`, `font-weight`, `font-style`, `font-family`, `color` and
`padding`; what the application leaves unsaid is the page's, and the page's
font is the system's own.

While its box travels its words stand in a `<span>` of their own inside it
(`wordsFrame`): a block as wide as the frame the host layer gives, less the
text's padding, stood at the frame's start and top by its margins, wearing the
text's lines; the text cuts what passes its box. The width is rounded up to a
whole pixel - words given exactly their own width can break a line short in
the browser. As the box rests the words return to the text's own element.

## The user's text size

Words follow the browser's font size (`isFontAutoScalingEnabled`, on unless
said) in rems: the page's own size is `--stateui-words` (0.9375rem), a size
the tree gives a sixteenth of a rem a point, and words that do not scale
stand in pixels - the page's size held fixed, `--stateui-words-fixed`, where
the tree gives none. A run held fixed within words that scale holds its
text's size.
The browser's font size may change with the page open: a box a rem wide, out
of sight, tells it as it turns (`listen_text_size`), and the tree measures
again ([the user's text size](../../host/layout.md#the-users-text-size)) -
the words reflow by themselves, the sizes a layout kept do not.

## Runs of words

A Text holding spans shows its runs in place of its own words, each a `<span>`
of its own look (`MountedElement.textRuns`). A run says only what it says
itself - its font, its color, the space between its letters, its lines'
height, its decorations, what stands behind it - and takes the rest from the
text around it, as the page's styles inherit - a space between its letters
of none said as `0px`, so it takes no other through the cascade. A line under a
node is drawn under all it holds and no span can take it away, so while runs
show, the text's own lines stand on each run that says none of its own, and
none on the text's node. Each run's lines are written whenever the text's look
is, from the text's lines as they stand then - a description arranging the
runs again, or a frame writing the look alone, which arranges nothing - so a
state driving the text's decorations reaches its runs on its own frame. A span is kept for each run by
its place: every span's words are written again as the runs change, and of its
look only what changed.

A text's lines break as its line break says: at words or anywhere onto more
lines, or on one line, cut short where they do not fit; the page cuts words
only at their end, so a cut at their head or in their middle stands at the end
too. The most lines a text stands on is `-webkit-line-clamp`, where its words
wrap (`LineBreak.lines`), which ends the last with an ellipsis
(`LineBreak.endsWithEllipsis`).

## A button

A Button is a `<button>`. With no fill, outline or shape of its own it wears
the stylesheet's button; with one, its box is the application's - its
background, its border, its corners - and the stylesheet's border and fill
go. It holds its words in
a `<span>` and its picture in an `<img>` beside them, the two in its middle:
the icon's position is the row's or column's direction, its spacing their
gap - 8 points where the tree says none - and a picture with no words fills
the button as its content mode says: the room the button is given, its own
size the picture's - held by size containment - never one its width would draw
the picture at, so a button stretched across a column stays its own height. Its words break as a label's do, on one
line where the tree says nothing. A pointer taking hold of it is its press,
and its release comes once - lifted, called off, or gone off the button; a
slider's are heard the same.

A button - the bar's, a menu's entry, a tab, a page's - lights under a pointer
only where the pointer hovers (`@media (hover: hover)`): a finger hovers
nowhere, and a touch screen's browser holds the button it tapped hovered until
the next tap, so a light under the pointer would stay on it. A press lights
it while the finger is down, on every screen.

While its box travels its words show at once, laid out in the frame the host
layer gives them (`wordsFrame`): the button's row reaches past its box at both
ends by half of what the frame does (`--stateui-words-reach`, negative where
the frame is wider) - the words' inline margins, a menu's `▾` taking the end
one - so the flex row gives the words the room they will rest in, a split's
button narrowing past them beside its arrow, and stands them in its middle;
the button cuts what passes it (`overflow: hidden`). The reach gives a pixel
more than that room: words given exactly their own width can break a line
short in the browser. Words beside a picture, or a button holding content,
take no frame: they follow the box, which cuts words beside a picture while
its place travels.

## A button's content

A button holding content is made for it: one layout of a single cell
(`WebLayoutView`) stands inside the button's own element where its words'
span would stand, and the browser measures the button by it. A button is
a flexbox standing its words in its middle; the content's layout grows
across the button's inside and stands its whole height (`.stateui-button >
div`), so a button given more room than its content asks hands that room
to its content. The browser hands an element's font, color and alignment
down to what stands in it, and a button's are its words': the content's
layout states the page's again (`--stateui-text`, `--stateui-words`,
`--stateui-family`, words from their start), so a text in a button's
content reads as the same text on the page. The layout
takes no pointer, as the content in it takes none by the tree's value, so
the browser's hit on the content answers the button and its click is the
button's. The host layer names the button by its words (`aria-label`); the
content is hidden from assistive technology with all it holds. The mark of a
button opening a menu follows the content's layout at the button's far edge,
the button's own (`::after`); a split's button holds the layout, its arrow
beside it.

## A button's menu

A button opening a menu says so (`aria-haspopup`) and wears a `▾` after its
words. The browser draws no split button, so a page's split is made, as its
patch says, two of the browser's buttons standing as one in an element
wearing the button's look: the button, holding its words and picture and
naming the whole, and beside it the arrow - a `▾` set off by a line - a button
of its own named by the platform's word for more (`ButtonMenu.arrowWords`),
which the keyboard reaches and a screen reader meets apart, as a platform's
split is met: a press of it - Enter, Space, a click - opens the menu, never the
button's action. A button nested in a button is met by no reader, and names
the outer one with its words. Each part takes its whole height, so every point
of the box is one of them; disabled, the two dim once, as one, and neither
takes a press. A right click or a finger held opens the menu too, as on any
view offering one - the button's context menu instead where it holds one: the
button hears the asking itself and hands it on, one listener on its node
(`ButtonMenu.opensContextMenuHeld`, asked as it comes). A bar's button holding
a menu opens it the same way - one opener for both, its arrow a part inside it
still - and is made again where its item comes to open its menu another way.

## A link

A button holding an address as it is made - by value, or from a state
(`ButtonForm.holdsAddress(made:)`) - is the page's `<a>`, in either form, so
the browser's own reading of a link stays - its address shown, copied, opened
in a new tab: in a link's form in the page's `LinkText` color, underlined
(`stateui-link`), and standing as a button in a button's box
(`a.stateui-button`), still a link to assistive technology, as the browser
says of an `<a href>`. A button in a link's form holding no address is the
browser's `<button>` wearing a link's look, a link to assistive technology
(`role="link"`, said as it is made). An `<a>` holds its address as its `href` only
where the page launches addresses and the link can be chosen; its click's
default is taken, and the host layer opens the address
(`host/runtime.md#a-link-chosen`), while a click of the middle button is the
browser's own, which opens the address and tells the page nothing. It is
not draggable: a press dragged over it moves what the hand moves, not the
address. An `<a>` has no disabled state of its own: one that cannot be
chosen is `aria-disabled`, grayed, holds no `href` - nothing for the browser
to follow or Tab to stop at - and its click opens nothing.

## A color picker

A color picker is the browser's `<input type=color>`, which opens its
platform's own picker. Each `input` the user's choice raises reports the
input's six hex digits as the host layer reports a color
(`host/runtime.md#a-color-chosen`); a value the program writes raises
nothing. The input chooses no opacity - every color it gives is opaque - so
`choosesOpacity` is `–` on the Web.

## A field

A SearchField's clear button is the browser's own, drawn at the field's end
while it holds words; `showsClearButton(false)` takes it away by the page's
look (`data-clears`, its `::-webkit-search-cancel-button` drawn as none), and
a TextField has none to show. A TextField is an `<input>`, a SearchField a
search `<input>` and a TextEditor
a `<textarea>` - with no handle of its own to resize it: an editor's size is
its layout's, as on every host, and a size the tree does not know would go at
its next placing - each reporting every change of its words, and a field the
Return key - but not the Return that commits an input method's words, which
is the method's (`isComposing`, and Safari's key of number 229): heard, a
Japanese candidate chosen would submit half a word. The tree writes its words only where they differ from what the
field holds: writing the same words again would move the user's caret to
their end. The most a field holds is counted in characters, as on every host:
the browser's `maxlength` counts UTF-16 units, two to an emoji, so the field
has none and the host holds the words as they are typed (`InputWordsArithmetic.held`),
whole while an input method composes them and once it commits them - a
prompt's field the same. The keyboard and the help the user's typing gets are the host
layer's traits (`InputTraits`): `inputmode`, `autocapitalize`, `spellcheck`,
`autocorrect` and `autocomplete`, and what the Return key says
`enterkeyhint`. The caret and the selection are placed in the page's own
units, UTF-16, counted from the characters the tree names. An editor growing
with its words stands as tall as they are, rather than scrolling them. A
field is as wide as its words or its placeholder, and no narrower than twenty
characters and its padding - `field-sizing: content` over a least of `20ch`, a
search field's with room for its glass and its clear button - and its `size`
where the browser sizes no field by its content. On iOS the page keeps
its scale as a field takes the keyboard - Safari zooms into a field whose words
are smaller than 16 points, and no native field does - by a viewport of at most
scale 1, set on iOS alone, where the user's fingers still zoom the page.
CSS keeps every box no shorter than its padding and border, and a field, an
editor, a button and a picker pad their words by their style: a height below
that, `.height(0)` included, leaves 18 points for a field, an editor and a
picker and 16 for a button - and 16 for a text padded by 8; an unpadded toggle,
slider or text goes to nought. Each reports the height it stands, and its
layout places by it.

## A field's selection

A field hears its selection four ways: `selectionchange`, the selection's own
event where the browser tells a field of it, and what moves a selection where
it does not - a key let go, the pointer lifted, words selected (`keyup`,
`pointerup`, `select`). Several of them say one move, which is one report:
the host layer's rule tells a selection once
([a selection told](../../host/runtime.md#a-selection-told)). The field reads
`selectionStart` and `selectionEnd`, the browser's UTF-16 units, crossed to
characters by the host layer. The browser says a selection the program wrote
after the write, in a task of its own: the rule holds what the tree wrote and
tells nothing of it. The trap is the count's width: a count is thirty-two
bits wide in a page, so a selection crosses as numbers held as numbers, never
shifted as counts (`WebTextSelectionTests`).

Words an input method composes stay composed through their own report, the
state's patch and the field's move to another holder: a view the tree keeps
as it moves is carried by `moveBefore`, which keeps a node's state, its
composition included (`WebTextCompositionTests`, Chrome composing through
`Input.imeSetComposition`). The trap is a plain move - `insertBefore`: Chrome
drops the composition with no `compositionend`, and the method's commit then
stands beside the words it had marked, never in their place.

## A field's undo

The browser keeps one undo stack for the page, and a step of typing stands on
the words the field held as it was taken: a script's `value =` leaves the step
on the stack, and an undo after it replays the step on the new words - words
the user never had, "Linus" turning "LinusAda". Words of a field that the user
did not type - the tree's, typing held in the field's case or cut to its
bound, a stepper's number - are written through the relay's `set_words`,
which, while the page holds a step, moves the field to its own place
(`moveBefore`): in Chrome a node moved keeping its state takes its own steps
off the stack, and keeps its focus, its selection and every other field's
steps. The tree's echo of the user's own words writes nothing, so their typing
stays to undo (`WebTextUndoTests`). Firefox keeps a stack for each field and
drops it as a script writes the field's value, so the move finds nothing
there. The trap is the browser with no `moveBefore`: it keeps the steps -
Safari's engine replays them as Chrome does, and a field taken out and put
back there drops none and loses its focus. A move of a view the host makes itself - to another holder
(`begin_move`), or among its siblings (`insert`) - drops the steps of the fields it carries the same way.

## Toggles

A toggle as a switch is the browser's checkbox with the role of a switch,
drawn as one - a track and a knob, the accent color while it is on, the
application's tint in its place where it gives one - and as a check box, its
own form unsaid, the checkbox as it is. Each
says when the user turns it (`change`), and the tree turns it through its
`checked`. Each stands at its own size in the middle of a `<label>` that takes
the view's frame: the browser draws a checkbox over its whole box, so a frame
larger than the box - a touch target's 44 points - would draw a larger box,
where every other host draws its own at its size inside the frame. A click
anywhere in the frame turns it, and assistive technology meets the checkbox
by the view's name and hint. Its words are a `<span>` in the same label, so
they name it and a click on them turns it: a switch's from its start and the
switch at its end, a box's after the box, and the label's direction mirrors
them right to left.

A toggle as a button is a `<button>` that says whether it is pressed
(`aria-pressed`), its words a `<span>` inside it and its picture an `<img>`
before them, alone where the words show not (`data-alone`) - the picture of the
state it stands in, set again at the click; while it is pressed it is filled
with the accent color, or the application's tint where it gives one.

## Values in a range

A Slider is the browser's range, which says each move of its thumb as it goes
(`input`). Its step is `any`, so a drag stands where the hand leaves it, and
for such a range Blink and WebKit move the thumb a hundredth of the range for
an arrow key and a tenth for a page key - the host layer's rule
(`RangeArithmetic.sliderSteps`) already. A Stepper is a field of words with the role of a spin button
between a button taking a step down and one taking a step up, each named in
the library's words (`ControlWords`) in the system's language, the keyboard's
arrows a step too. A step is a whole step from where the number stands, kept
inside its range, and a number typed past an end stands at it. Words that are
not wholly a number - `5x` - leave the number where it was, and a step or
words that move nothing are heard by nobody. The trap: the browser's number
field drops what it takes for no number as it is typed, so `5x` stood as 5,
and its own steps snap to a grid counted from the minimum, so 1 stepped by
2.5 stood at 2.5. The range, the step
and the number of decimals are the host layer's (`RangeArithmetic`), and a
value the tree writes reaches the control only where the tree changed it or
its ends (`ElementValues.written`), so a hand on the thumb is never argued
with. The value standing on the page is where an animation of it starts.

## A picker

A Picker is the browser's `<select>`: its title first, an `<option>` hidden
and turned off - the field shows it while nothing is selected, the open list
leaves it out - then an `<option>` for each choice. The choices and the
selection are written only where the tree changed them (`PickerOptions`), so
the user's own selection is never argued with; no selection stands as the
title selected. The selection the user makes is heard on `change`. The browser opens
a picker's list - and a day's calendar, a time's clock - at the user's press,
closes it at the user's hand and says nothing of either, so a picker's
opening is not the program's. The open list keeps the pointer from the
press until it closes: the page hears no long press, drag or swipe over a
picker, and its release only where it was pressed - so a press dragged away
would tap. Those view members stand `–` on a Picker.

## A day and a time

A DatePicker is the browser's date `<input>`, a TimePicker its time
`<input>`: the browser writes the day and the time in the user's own way and
offers its own calendar and clock, so no format reaches them. A day the tree
writes stands within the range as on every host (`CalendarArithmetic.held`);
the range is the field's `min` and `max`, so the calendar offers no day past
it. A time is within the day (`CalendarArithmetic.clock`), written with its
seconds - and stepping by them - only while it has some.

What the user picks is heard on `change`. A field the user types into is
written again only as the user leaves it: a year typed digit by digit passes
through years far before the range, and each would otherwise be taken from
under the user's keys. A day typed past the range is told at its end, and the
field shows that end once left; a field left empty shows the day held. The
calendar opening and closing reach no event of the page's, so `isOpen`,
`opened` and `closed` are not planned.

## Indicators

A ProgressBar is the browser's `<progress>`, its share of the work done from 0
to 1, drawn as a thin rounded bar in the accent color or the application's
tint across the middle of a box that takes the view's frame - a cell taller
than the bar leaves the bar thin and the frame the cell's. An Spinner is a ring turning while work goes on - the browser
has no spinner of its own - with the role of a busy progress bar; stopped, it
shows nothing and keeps its room, and it turns slower where the user asks for
less motion. The ring stands at its own size in the middle of the view's
frame, so a frame wider than it is leaves it a circle where it belongs.

## A web view

A WebView is the browser's own `<iframe>` over a box with no size of its
own, as every host's web view: an address it loads, a document
written in place shown at a `blob:` address of the page's own made for it -
of the page's own site, a `<base>` in it where the document says where its
links resolve, placed by the host layer
([a document with no address](../../host/web.md#a-document-with-no-address)) - and reported by the `data:` address that holds it
(`WebDocumentAddress`). The frame holds the address of each document it was
written while its history may lead back to it, and lets them all go as it
leaves - an address keeps its document alive while it stands. The trap: the browser takes a `srcdoc` written again in place
of the one before, so a frame of documents written in place would have no way
back; a frame's own navigation is a step in its history. The page hears
the frame's document load, and tells it navigated, for the reason the
program asked where it asked one (`WebNavigationCause`); a step the frame
takes - back, forward, the page again - tells its navigation began as it is
taken, as showing an address does. The page again, asked while a new source
is still loading, shows that source anew: the frame's own reload would load
the document it still shows. `WebReloadSource` keeps the complete source
until the frame's next load is the one the page asked for, and keeps
authored HTML with a base after it, as
[the shared reload rule](../../host/web.md#the-source-to-reload) says. A
load the page did not ask for - a link followed inside the frame - and a
step back or forward give the page again to the frame's own history.

The browser keeps a document of another site to itself: the page cannot
read where its user went inside it, nor its history, nor run a script in
it. So of such a document the page tells the address it gave the frame,
no step back or forward is offered, going back, forward or running a script
fails with that reason, and the page again loads the address the page
gave. A document of the page's own site - one written in place - the page
reaches whole: its address, its history where the browser says it
(`navigation.canGoBack`), its steps, and a script's answer by the host
layer's reading of its JSON (`ScriptAnswer`). A frame has no agent of its
own and no process the page could see end: `userAgent` and
`processTerminated` stay unrealized.

The user's pointer, clicks and wheel over a frame go to the frame's own
document, not to the page. Over a document of the page's own site the view
hears them there too - listened for again after every load, each told where
it is in the view - so a tap, a press dragged and a pinch over it are the
view's as on every host; coming and going the view hears itself. A document
of another site keeps them to itself.

## Pictures

An Image is an `<img>` showing one of the application's pictures, which
a build lays beside the page in `Images/`. It is not the browser's to
drag (`draggable="false"`, kept so where a view offers no drag of its own):
a native picture moves with nothing until the application offers a drag, and
Chromium's and Firefox's drag a photo off as a ghost from under two fingers or
a hand, taking the pointer away. A name stands for its files in
the host layer's order - a PNG, then the SVG of the same name, a dark
file's name then the files of the name it darkens - and the element shows
the first of them the page says the application holds
(`StateUI.pictures`, the names of the files in `Images/`, which the
`stateui` tool writes into the page; `WebRelay.pictures`): a browser can
only find out whether a file is there by fetching it, and in the dark theme
every picture with no dark file would cost two fetches that fail before its
own. Looked up, a picture is fetched once, and one the application does not
hold is fetched not at all. A page that says nothing of its pictures - one
the tool did not write - shows each file in turn as the one before fails to
load (`WebImageView.candidates`). Its content mode is
`object-fit`. An SVG keeps its own proportions inside any room it is given,
so stretched it is shown through its view
`#svgView(preserveAspectRatio(none))` and fills its room as a bitmap does.
Its own size is the picture's, as every host's picture view has it, its
proportions binding neither length: the element holds its size alone
(`contain: size`), the picture's own given as it loads
(`contain-intrinsic-size`) - a picture across a stack's width stands as tall
as it is, where the browser's own would stand as tall as its proportions
make it. A DRAWING FILLING ITS ROOM holds no size of its own (`contain:
none`): WebKit, holding an SVG's size, lays the drawing out at the box's and
fits it whole inside by its own `preserveAspectRatio`, so `cover` covers
nothing - a portrait card in a square room stood narrow, its room's rounded
corners clipping nothing (Safari; Chrome covers). The room it fills gives it
its size. A picture filling its room (`object-fit: cover`) reaches two
pixels past each edge - margins two pixels less, its bounds four more - under
its parent's clip: WebKit draws a covering picture rounded inward at a
fractional edge, by more than a pixel on a card turned and drawn small, so a band laid over its bottom - a card's caption in seventy
per cent black - would paint the last row over the page, a black hairline.
A transform cannot do it: a transformed picture is drawn over its later
siblings. Its frame is its room still: the box the browser lays out reaches
past it (`WebDOMView.reach`), and the place read back, as everything measured
of the picture, is that box less its reach - read whole, the picture stood two
pixels up and left of its room, its own top left corner clipped away.

## A text role

A browser has no type ramp of its own, so the Web's is the host's: `.display`
at 34 CSS pixels, `.title` at 26, `.subtitle` at 20, each semibold, `.headline`
at the page's 15 in semibold, `.body` at the page's 15 and `.caption` at 12.
The size and weight the tree gives stand over the role's
(`TextLook.standing`); a size stands in rems where the words scale, so the
browser's text size grows it, and a weight is CSS's `font-weight` number.
Digits of one width are `font-variant-numeric: tabular-nums`.

## A font's family

A family is CSS's `font-family` (`WebCSS.family`): a name the tree gives,
quoted; `ui-monospace, monospace` for letters of one width, the system's own
such font where the browser knows it and the browser's otherwise; and, for
the platform's own font said, `var(--stateui-family)`, the family the host's
stylesheet gives the page, so an application that changes the page's family
changes this with it.

## Selectable words

A browser lets the user select any words, a platform's label none: a Text
stands `user-select: none` unless the tree makes its words selectable, and
`text` then.

## A picker's segments and radio buttons

A browser has no segmented control, so a picker offered as segments is the
Web's own: a `radiogroup` of buttons, each a `radio` in ARIA, standing in one
rounded frame with the one selected in the accent (`.stateui-segment`). One
offered as radio buttons is a column of the browser's radio buttons in their
labels (`.stateui-radio`). One offered as a bar of tabs is a `radiogroup` too -
it picks a value and controls no panel, so its buttons are radios and not
tabs - round at its ends, on the window bar's material (`.stateui-tab-bar`). All
are `WebChoiceGroupView`, which checks the
tree's selection without an event and tells the user's. A choice's picture and
words stand on its button as on a tabbed view's tab (`WebChoiceFace`); a
`<select>` holds words alone.

## Icons

A browser ships no icons, so the Web's are StateUI's own: one stroke drawn
on a 24-point square for each `PlatformIcon` (`WebIcons`), worn as a CSS mask over
the color of the words around it, so an icon takes a button's or a bar's
color and the theme's. Its `<img>` shows a drawing of nothing 24 points
square, which gives the icon its size. A picture from bytes is a `data:` URL,
its type read from its own first bytes (`WebPictureData`).

The drawings keep their strokes to the middle 20 of the 24 points - a framed
one, a circle or a house, from 2 to 22 - and a few reach past it (a warning's
triangle, the gear). A square the tree writes for a button's icon
(`iconSize`) holds that middle (`WebIcons.liveArea`,
`PictureArithmetic.iconCanvas`): the picture's box is the square, which the
button lays out, and CSS `scale` draws the whole drawing larger about its
middle, past the box, so nothing is cut. A box larger by the margin with
margins below nothing would lay out the same square only to a sixty-fourth of
a pixel, as the browser keeps lengths, and the square read back would not be
the one written.

## The language of the words

A view says the language its branch is written in as its `lang`, which a
screen reader speaks its words in and the browser sets them by - `hyphens`,
quotation marks, a field's spell check. The browser hands `lang` to the
elements inside, so a view says it only where it does not hold it from the
view it stands in: its own, under a window, or where it stands apart in the
page's body - a sheet's page, a popover. The page itself is written in the
browser's language (`navigator.language` on `<html>`), and the loading ring is
named by the application's name alone.
