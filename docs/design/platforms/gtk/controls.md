# Controls on GTK

How the GTK host presents the controls a user changes - a switch, a slider, a
field - and hears what the user does to them. The value a control carries
belongs to a state; the host writes the control where the tree changed that
value and reports the user's change back ([patches](../../host/patches.md)).

## Words

A text's words are a `GtkLabel`'s, and how they look is one list of Pango
attributes written whole whenever any of it changes: the font's size in
logical pixels, its weight, slant and family, the color, the space between
the letters, a line's height as a multiple of the font's own, and the lines
under or through the words - each GTK's own where the tree says nothing.

A label wraps at word boundaries, breaking a word only where it alone is
wider than the label, or at any character, on as many lines as it is allowed,
the last cut short with an ellipsis; cut short where the tree asks, it keeps
one line, however many it is allowed ([runs of words](../../host/tree.md#runs-of-words)), and shows
the ellipsis at its start, middle or end. Its lines stand
from its leading edge, in its middle or at its trailing edge, which GTK turns
over for a language written from the right, and at its top unless the tree
stands them in its middle or at its bottom - GTK's own is the middle.

A text is a box holding its label: StateUI's own panel, which measures as
the label does - its least and natural sizes and their baselines - and lays
the label out across its content. While the box travels, the label stands in
the frame the host layer gives its words, at the size they rest at, and the
box hides what overflows it: the words keep the lines of where they are going,
cut by the box, the box's ground and border travelling whole
([words on the way](../../host/motion.md#words-on-the-way)). Meanwhile the
panel asks no least size - the box may stand narrower or shorter than the
words - and so no baseline past it, which GTK warns of at every measure; and
its height is the words' at the frame's width, whatever width it is measured
for: measured below the label's own least, GTK warns again. Assistive
technology meets the label, the element's words and role on it.

A text's padding is room inside its own box, around its words
([a widget's own box](drawing.md#a-widgets-own-box)), and its background a
class filling that box in its color - a brush's first color. A button's caption is
a text's box of its own as the button's child, centered, and takes the same
look, font and color, and the button its padding; its words' frame is given in
the button's box, so a caption that grows or comes to wrap keeps the lines of
where the button is going while the button travels, cut inside it. The words
reach past the caption's own room as far as the frame reaches past the
button's box, so a split's or a menu's words keep the room of their part
beside the arrow and stand in its middle. A caption beside a picture takes no
frame: while the button travels it follows the box, asking no least, and the
button cuts it (`followsTravelingBox`). A plain
button wears GTK's `text-button` look by hand: GTK gives it only to a label it
makes itself.

## The user's text size

Words follow GNOME's text scaling (`isFontAutoScalingEnabled`, on unless said),
which writes the desktop's dots an inch (`gtk-xft-dpi`): a size stands in
typographic points where the words scale - CSS `pt`, Pango's
`pango_attr_size_new`, both measured against those dots - and in pixels where
not, CSS `px` and `pango_attr_size_new_absolute`. A StateUI point is a pixel
at 96 dots an inch, so 20 is 15 typographic points. Words that do not scale
and are given no size stand at the desktop font's size before its scale
(`GTKEnvironment.fontSize`). A CSS class setting `-gtk-dpi` on one widget
changes nothing GTK 4.14 measures, so the driver doubles `gtk-xft-dpi` itself.

## A button's box

A button the tree gives a fill, an outline or a shape wears a class of the
host's style sheet drawing them - the fill as its background, the outline as
its border, the shape as its corners' radius - a capsule's wider than the
button, which GTK cuts down to half its shorter side, an oval's half of each
side - and
what the tree says nothing of stays the theme's; an outline nought wide is
`border: none`, whatever border a theme draws. The sheet stands above the
theme, so its fill would stand under the pointer and pressed too: the class
draws the fill a little fainter under the pointer and fainter again pressed,
as the theme's own buttons answer.

A button opening a menu is a `GtkMenuButton`, a split button libadwaita's
`AdwSplitButton`, and each draws its face with the buttons it holds - GTK's
documented nodes `menubutton > button`, `splitbutton > button` and
`splitbutton > menubutton > button`. A menu button's class leaves the outer
node bare and draws the box on the button it holds: one face, not the theme's
button standing inside the class's box. A split button wears the box whole,
its two buttons bare but for a shade under the pointer and a deeper one
pressed - each rounded at its outer corners alone, by the direction of the
words - and the line between them, which the theme leaves to the gap
between two filled buttons, drawn in the color of its words. The padding
goes to the buttons, which hold the words.

## A button's content

A button holding content is made for it: one single-child layout
(`GTKSingleChildView`) is the button's own child - GTK's button, its menu
button and libadwaita's split button each hold one - in place of the label
and picture the host composes there. GTK measures the button by that child
and allocates it inside the button's padding, so the button is as large as
its content and its own room ask. The content's root takes no pointer by the
tree's value, and GTK picks nothing under a widget that takes none, so the
click is the button's. What the layout measured is forgotten as something in
the content changes, by the walk that forgets the layouts above a change.
The host layer names the button by its words. A menu button shows its arrow
beside the child it is given (`always-show-arrow`), and a split button its
own arrow part. The theme writes a button's words heavier, and a widget's
children take its font: the content's layout wears a class giving its words
the weight a page's have (`GTKStyleSheet.buttonContent`). What the tree says
of the button's own words is written on its label, which a button showing
content has none of. A role's class is the button's look - libadwaita's
suggested or destructive action, fill and words - and its words' color
reaches the content, readable on that fill.

## A button's picture

A button with a picture shows it as an Image draws one
([pictures](#pictures)), as GNOME's buttons compose a picture and words:
with words, a `GtkBox` holds the picture and a label of the button's own,
across them or down them as the icon's position says - before, above, after
or below - the icon spacing apart, else libadwaita's 6. The box stands in
the button's middle however wide the button is, so a button filling its row
keeps the picture beside its words in the middle: a box left to fill the
button lays both from its leading edge. With no words, the
picture alone fills the room inside the padding as its aspect says.
Changing the image and words keeps the box. Before replacing the box,
the button removes its children explicitly. GTK can retain a box under
the pointer, and a widget can have only one parent. The
button wears GTK's own classes for each, `image-text-button` and
`image-button`. Its words break as a label's do where the tree says how, and
stand on one line where it says nothing, as GTK's own buttons stand.

GTK names a button by the label it makes for words alone through a
`labelled-by` relation, and keeps it when that label leaves the button:
named by a label no longer there, the button says nothing. A child of the
host's - the picture, or the box - drops the relation, and the button is
named by its words in sight, or by the words the host layer gives it
([words out of sight](../../host/pages.md#words-beside-a-picture)). A
toggle's button drops it alike; GTK reads a push button's name from the words
in its box but no toggle button's, so beside a picture a toggle's words are
written as its label (`namesByItsLabel`).

A press is heard as it goes down and as it ends, wherever the pointer ends
up: a drag gesture of the button's own, which claims nothing, so the button
still clicks.

## A link

A link is the button in a link's form (`GTKButtonView.kind`): GTK's
`GtkLinkButton` holding an empty address, its words in the theme's link
color or, by Pango attributes, the tree's. Its `activate-link` is the host's
and answers that it took the link, so GTK opens nothing and marks nothing
visited; its `clicked` is heard as a button's, and the host layer opens the
address (`host/runtime.md#a-link-chosen`). It is a `GtkButton`, so the
button view's child, picture and box are its own. A button that stays
pressed, or opens a menu by its click or its arrow, is GTK's own control for
that whatever form it says.

## A color picker

A color picker is GTK's `GtkColorDialogButton`, owning its `GtkColorDialog`:
a click opens the dialog, and the color the user chooses there becomes the
button's `rgba`, whose `notify::rgba` the host hears and reports as the host
layer reports a color (`host/runtime.md#a-color-chosen`). The dialog's
`with-alpha` is `choosesOpacity`. A color the program writes notifies too,
inside the program's write, which reports nothing.

## Runs of words

A text's spans are its words, run by run: the label's text is their words
joined, and each run's look - its color, size, weight, slant, lines and
background - covers its own bytes of it, the label's look where the run says
nothing. The runs stand in place of the label's own words; a label whose
spans are taken away shows its own words again. A span that changes has its
label apply again, so the runs are laid down whole each time.

## On or off

A toggle is GTK's `GtkSwitch` as a switch - its own form, unsaid - its
`GtkCheckButton` as a check box and its `GtkToggleButton` as a button that
stays pressed, one view kind in the host: it writes whether the control is on and whether it can be
turned, and hears the turn the user makes through the property GTK notifies,
`active`, on the control that turns. A check box's words are its button's
label, beside its box, in the look the tree gives them; with none, it is the
box alone. A toggle button's words are its label, in their look; with a
picture, the picture and a label in a box of their own (`image-text-button`)
or the picture alone (`image-button`, its words its tooltip) - the picture of
the state it stands in, made again as `active` turns. Its tint colors it while
it is checked.

## A switch's words

`GtkSwitch` has no label, so a switch with words is a row of two: a label
from its start and the switch at its end, as GNOME's settings set a switch
in a row; the row, its label and its switch take the view's direction, so
right to left mirrors them. The words belong to the switch: a click on them
activates it, and assistive technology meets the switch alone, named by the
element's label or else by its words, the label beside it hidden - every
word for assistive technology goes on the control the view presents
(`presentedControl`), its heading role too.

## Nothing the program writes is heard

Every native write of an element - a patch applied, a display frame
presented - runs inside `ProgramWrite`. GTK tells of a change inside the call
that makes it: a `GtkSwitch`'s `active` notice, a `GtkScale`'s
`value-changed`, a `GtkEntry`'s `changed` come from the host's own setter as
from the user's hand. A report during the program's write is the write's echo,
and the element reports nothing. A control keeps no flag of its own.

## A slider and its range

A slider is a horizontal `GtkScale` that draws no number. A scale rounds the
value the hand sets to its digits; the host asks for no rounding, so the
value reported is where the thumb stands. The keyboard's step is a hundredth
of the range, a page a tenth. A new range keeps the value the thumb stands
at, inside the range, unless the tree wrote a new value with it: a hand on the
thumb is never argued with.

## A stepper

A stepper is a `GtkSpinButton`: its number, which the user can also type,
the buttons beside it and the arrow keys moving it a step, Page Up ten. The
number is written with as many decimals as the step, the range and the value
take ([a value in a range](../../host/runtime.md#a-value-in-a-range)), and the
value is kept inside the range; a number typed past an end stands at that
end.

The box reads its words as GTK does, with `g_strtod`, from its own `input`
handler. GTK's own reading takes empty words for 0 and, under the update
policy that keeps the value inside the range, puts words that say no number
at the range's lower end. The handler answers with the number the box stands
at instead, so such words leave it where it was, heard by nobody, and GTK
writes it back into the box.

## A field and its words

A field is a `GtkEntry`. It reports all its words from `changed`, which GTK
raises once for each change - a key, a paste, or a program's write. A report
comes back as the value of the state it carries: the host writes the words
only where they differ from the field's own, so the render a keystroke causes
leaves the user's words and caret alone. Words the program writes put the
caret after them.

`maximumLength` and `textCase` are kept as words go in: GTK holds no case and
bounds code points, so the `insert-text` of the entry's own `GtkText` takes
what goes in in the field's case and its first characters that fit, as the
contract counts them ([typed words](../../host/runtime.md#typed-words)) - from
a key, a paste and a program's write alike. An editor's buffer does the same.

A field submits when Enter is pressed in it, through the entry's `activate`.
A test types as the keyboard does: through the key bindings' signals of the
field's text - `delete-from-cursor` over what it replaces,
`insert-at-cursor` - which a read-only field refuses.

A field's words stand in its `GtkText`, the text widget a `GtkEntry` and a
`GtkSearchEntry` both hold, so the two are one view. How the words are taken
is the tree's where it says so and GTK's where it does not: read only, and
what the input method is told - the traits the host layer reads once ([what
typing is given](../../host/runtime.md#what-typing-is-given)) as GTK's input
hints and purpose: checking, the next word suggested, emoji, capitals at a
sentence's start, and the keys. GTK holds no hint for correction.
GTK's text widgets mark no spelling themselves; the input method is what
checks. A password field hides each character behind a dot. The words stand
across the field as their alignment says, and the caret and the selection are
put where the tree put them, in the Unicode scalars GTK counts as the
characters the tree counts take ([typed
words](../../host/runtime.md#typed-words)), only where the tree changed them:
the caret at the selection's end, as GTK selects. GNOME
selects a field's words whole as it takes the focus; a caret or a selection
the program put stands over the field's first focus, written again once GTK
has selected - and once that focus has passed or the user has changed the
words, GNOME's own way stands.

A field's font and color are a class of the display-wide sheet
([a widget's own box](drawing.md#a-widgets-own-box)) rather than Pango
attributes, since an editor's text view takes none: the class sets the font
and the color, which the placeholder takes too. GTK dims a placeholder with
opacity; a placeholder color is drawn in full.

## An editor

A TextEditor is a `GtkTextView` whose Enter starts a new line and submits
nothing, its words wrapped, in a scrolled window drawn as an entry is - filled
faintly, its corners rounded, ringed while it holds the focus - with an
entry's room around its words. It is as wide as the room it is offered, its
words wrapping in it; growing with its words it is as tall as they are, and
not growing it keeps a line's height, whatever it holds - the room its
layout gives it is the room it scrolls in. GTK allows a scrolled window no
less than its scrollbar's length, so an editor that does not grow is never
shorter than that; a growing one shows no scrollbar (`GTK_POLICY_EXTERNAL`) -
it grows instead - and stands one line tall at one line, still scrolling to
its caret where its room is shorter than its words. Offered a width GTK's
32-bit pixels cannot hold, it is measured as at no width, its lines unwrapped.
An editor given a ground
of its own stands in it with no box of the theme's - no fill, no corners, no
ring (`stateui-editor-bare`).

A text view has no placeholder: the editor's is a label laid over its first
line, shown only while it holds no words. A text view has no bound either:
words going in past the editor's bound are cut in the buffer's `insert-text`
to the first that fit, as a field's text cuts them, from a key, a paste and a
program's write alike - so the words are never changed from inside the
buffer's own `changed`, where GTK still holds its iterators.

## A field's selection

GTK tells a selection by two properties of an editable - the caret's place
and the selection's other end - each with a notice of its own
(`notify::cursor-position`, `notify::selection-bound`); an entry and a search
entry are heard through both, and the two notices of one move are one report,
since the second finds the selection as told. An editor's text stands in a
buffer. Listen to `notify::cursor-position` and `notify::has-selection`
and to `mark-set` for the selection bound. The latter covers a change
to the other end while the caret stays put. SelectionReports folds
duplicate notifications. Both are read as scalars and converted to
characters by the host layer; what the tree hears is its rule
([a selection told](../../host/runtime.md#a-selection-told)).

## A search field

A SearchField is a `GtkSearchEntry` - its search icon and a button clearing
it - taking its words as a field does; Enter submits it.

## Pictures

An Image is a panel of the host's showing a picture from the application's
folder ([the application's pictures](drawing.md#the-applications-pictures)),
its own size, whatever room its layout offers: an SVG the size it declares,
a bitmap its pixels, both as gdk-pixbuf reads them from the file.

The panel draws the picture in the place its layout gives it, as the aspect
says - whole in its room, covering it, stretched across it, or at its own
size in the middle - cut at the room's edge. A bitmap is read once. An SVG is
read at the size it shows at, at the display's scale, and again only as it
crosses a step of its pixels, so a size in motion does not read it every frame - a stretched one at
its room's own size, its proportions let go as it is read, so it is sharp both
ways ([a picture](../../host/layout.md#a-picture)) - never enlarged.

## A picker

A Picker is a `GtkDropDown` over a `GtkStringList` of its choices' words, the
selected one shown on its button. The selected one is written only where the
tree changed it or the choices changed, so the user's selection is never argued
with, and the user's selection is reported onto the state it is carried in. GTK gives a
drop-down no placeholder and tells no one its list opened or closed, so the
placeholder and the list's opening and closing are not planned. The words of
the selected one - on the drop-down's `button` node - take the tree's font and
color; the list keeps the theme's. A GNOME drop-down wears no accent: a
check in its words' color marks the selected one, so a picker takes no tint.

## A choice's picture

A choice with a picture shows an icon beside its words (`GTKChoiceFace`), sized
as GNOME sizes one: on a toggle button, a check button drawn as a radio button,
and a tab. The two are one box, across or down as the side the option's label says
asks; in a drop-down's button it stands where GTK's own words start, and not in the
middle of the button. A drop-down draws strings alone by GTK's own rows, so where an option
has a picture the host's factories make the button's face and the list's
rows - each row its picture, its words and the check GTK's own row has, shown
for the selected one - and GTK's rows stand wherever none has one.

A picker of the kind `.tabBar` is the bar a tabbed view has
([tabs](pages.md#tabs)). libadwaita draws a toggle group in a shade of what it stands
on, which rows scrolling under it read through: standing by itself it wears the
theme's ground of what floats, a popover's, and its shadow
(`GTKStyleSheet.floatingBar`).

## A day and a time

A DatePicker and a TimePicker are each a `GtkMenuButton`: its words - a
label of its own beside the button's arrow - the day or the time, and its
popover the face the user picks from. Only the user's opening and closing of
the face are heard, by the host layer's rule
([a day and a time](../../host/runtime.md#a-day-and-a-time)).

A DatePicker's face is a `GtkCalendar`, which stays open as the user picks,
as GNOME's calendars do. Its day is written on the button in the user's own
way - `%x` - and `"D"` writes the long form, the weekday and the month by
name; another pattern writes the short form. GTK's calendar offers every
day: the range lives in the host, and a day the user picks past it is moved
to that end, as a day the program writes is. An arrow of the month or the year
takes the calendar's own day with it and tells no day selected, and a click on
that day there tells nothing either: the host hears the arrows too, so the day
the calendar shows selected is the picker's.

GTK has no time picker. A TimePicker's face is the clock GNOME's own
applications set a time with: the hour and the minute, each an upright
`GtkSpinButton` going round past its ends and written in two digits, and on
a twelve-hour clock a button turning the half of the day, named as the
locale names it. Each wheel the user moves is one change, heard at once. The
time is written on the button in the user's clock, hours and minutes; the
format is not read.

## What shows work

A progress bar is a `GtkProgressBar` over the range 0 to 1, a fraction past
either end standing at that end; a spinner is a `GtkSpinner`,
turning while its work runs and drawing nothing while it does not.

## A control's accent

A control's tint is its one accent color, where GNOME's theme draws its
accent: a switch's track while it is on, a ticked box, a slider's track up to
its thumb, a progress bar's done part and a spinner. Each is a node GTK
documents for the control, so the tint is a class of the display-wide sheet
([a widget's own box](drawing.md#a-widgets-own-box)) filling that node -
`switch:checked`, `check:checked`, `trough > highlight`, `trough > progress` -
and the spinner's color; the
theme's light under the pointer and pressed lies over it as over its own
accent.

## What assistive technology meets

What an element says for assistive technology is the host layer's
([what assistive technology meets](../../host/tree.md#what-assistive-technology-meets));
the host puts it on the widget as GTK's accessible label and description,
reset where the element says nothing so a widget's own words stand. A heading
takes GTK's heading role with its level, and a GTK widget in a role other
than its own is not named by the words it shows, so a heading's label is its
words, written again as they change. libadwaita names
a split button's main part by the split itself, whose own words name nothing -
its name, worked out of what it holds, would be its arrow's "More Options" - so
a split's label is its words too, whether its element said anything of it or
not; its arrow keeps the toolkit's own words. A kind is a
role too, and the class a widget is made of fixes it, so the host says none;
GTK says a value only of a range, a role of its own.

GTK 4 tells assistive technology no identifier before 4.22, and from 4.22
only a GtkBuilder file's id, which no public call sets on a widget made in
code; so `accessibilityIdentifier` is not planned on GTK.

An element left out takes the role none, GTK's own for a widget it does not
present (`gtk_accessible_should_present`), as GNOME marks a picture that only
decorates. GTK presents nothing under such a widget either, so an element
hidden alone leaves out what it holds too. GTK's hidden state is whether a
widget is mapped - GTK writes it at every map and unmap - so the host never
writes it.

GTK takes a widget's role only while assistive technology has not met it -
its accessible context is realized once met, and only leaving the window
unrealizes it. A role said once the widget is shown - a presence, a heading -
is written while the widget is out of its window: the StateUI panel holding it
takes it out and puts it back after the same sibling, the same widget with its
children - its keyboard focus given back, as GTK would move it to an ancestor
after the next painted frame, a field's words and caret and a scroller's
offset kept as they stood (a web view's page is not measured). A view kept as it leaves is never taken out
mid-exit, and a widget a parent of GTK's own holds - one that keeps its child
by its own call - keeps the role it stood in. A class saying no role of its own
stands in GENERIC, as GTK shows it, never in the WIDGET GTK refuses. A picture's panel is an
image to assistive technology, as GTK's own picture is, and a switch's words,
which name the switch, are not met beside it.

A word said to a screen reader goes through the window's accessible, and only
where its context is GTK's AT-SPI one: without the accessibility bus GTK
stands a context of no assistive technology, which GTK 4.14 announces through
a call it lacks - the process dies. There no one listens, and the act is
answered all the same.

## A web view

The web view on GTK is a backend, `lib/Backends/WebView.GTK`: WebKitGTK
6.0's web view, made through the GTK host's registration of an
application's own controls, so an application that shows none links no
WebKit. A page at an address is loaded; a document written in place is shown
at its own address, and one with none is gone to as a `data:` address, which
WebKit keeps in the page's history ([a document with no
address](../../host/web.md#a-document-with-no-address)). A page asked for is
loaded once the element's values are applied, so the agent the tree gives
is the one it is asked with; no page given leaves the page as it is, and
the page given after it is loaded again, whatever the user went to
meanwhile. What the page does comes back as WebKit tells
it: a navigation as its load starts, why it began by the host layer's rule -
the program's step, else what WebKit's decision on it says (a link or a form
a new page, a reload the page again, a step through the history back or
forward by where it lands among the pages behind as the page shown arrived,
since by its decision WebKit's list already stands at the step's end) - and
as its load
finishes, or fails, a load called off a cancel; whether there is a page
behind and ahead, said as the history changes; and the end of its web
process. A script's answer is the JSON WebKit writes its value in, read by
the host layer's rule. WebKit's calls are declared by the backend itself
over untyped pointers, as GTK's headers belong to the host's own module.

`WebReloadSource` keeps the complete requested source for a reload before
WebKit commits it, and keeps authored HTML with a base while that document
stands. A reload uses those bytes and the base together. The backend records
its requested load before calling WebKit; the next `load-changed` start
consumes that record. A start without a request, or an accepted step back or
forward, gives reload back to native history. `load-changed` commit applies
the shared source rule. Redirects continue the same load.

## A text role

Words in a text role stand at the size and weight libadwaita gives its style
class for it: `.display` `title-1`, `.title` `title-2`, `.subtitle`
`title-4`, `.headline` `heading`, `.body` `body` and `.caption` `caption`.
The numbers are the theme's own: a label of each class, never shown, is read
for them each time (`GTKTypeRamp`), so they follow the desktop's font, and a
style's weight stands at the theme's own number - 800 for the largest titles -
where the tree gives none. The
size and weight the tree gives stand over the role's (`TextLook.standing`),
and both reach a label and a run as Pango attributes and a field as its words'
class. Digits of one width are the font feature `tnum`: a Pango font-features
attribute on a label and a run, `font-feature-settings` in a picker's class,
and in words a user types - a field's, an editor's - the words' own attribute
(`gtk_text_set_attributes`, a tag laid over an editor's words again as they
change), as GTK keeps what its style gives typed words to itself.

## A font's family

A family reaches Pango by its name (`GTKEnvironment.familyName`): a name the
tree gives, `monospace` - the name fontconfig answers with the desktop's font
of letters one width - and, for the platform's own font said, the family of
the font the desktop draws its words in (`gtk-font-name`), `sans-serif` where
the desktop names none. A label and a run take it as a Pango attribute, a
field and a picker as `font-family` in their words' class.

## A picker's segments and radio buttons

A picker offered as segments is a row of GTK's toggle buttons in a box of the
`linked` class, which libadwaita draws as one strip; one offered as radio
buttons is a column of its check buttons, which a group draws as radio
buttons (`GTKChoiceGroupView`). Each set is one group, so GTK keeps one
active; a button turned on tells the selection, and the program's writes are
dropped as every program write is. The words' class stands on the box, and
GTK's CSS hands the font and color on to the buttons.

## A field's outline

A field, a search field or an editor the tree outlines or shapes (`stroke`,
`lineWidth`, `shape`) wears it as a box class of the host's style sheet - the
same as a button's, its border and its corners, a capsule's ends whole - over
the theme's frame; with neither it keeps the theme's.

## The language of the words

GTK gives a widget no language of its own. A text's words are set by the
language its branch is written in - Pango's language over the whole label -
which decides where they break, how they hyphenate and the typeface a script
falls back to. The language is `.partial` on a text and a window, whose texts
hold it, and `.notPlanned` on every other element.
