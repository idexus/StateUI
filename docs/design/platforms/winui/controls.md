# Controls on WinUI

How the WinUI host presents the controls a user changes - a switch, a slider,
a field - and hears what the user does to them. The value a control carries
belongs to a state; the host writes the control where the tree changed that
value and reports the user's change back ([patches](../../host/patches.md)).

## Words

How words look is one road for every element showing them, a `TextBlock` or a
control: the font - its size, weight, slant and family - the color, and the
room around them, each the platform's where the tree says nothing. A label
adds its lines, its alignment across itself and down itself, the space
between its letters and its lines, the lines under or through its words, and
what it is drawn over.

A label is a `TextBlock` standing in a `Border`: a text block draws nothing
behind its words and stands them at its top whatever its height, so the
border draws the label's background and stands the text block at the text's
top, middle or bottom, the text block's room around the words inside it. With
no background the border is drawn clear, so a text is hit across its bounds
as its text block was. What assistive technology meets of a text is its text
block - a border has no automation peer - so its identifier, name, hint and
heading level are the text block's.

WinUI spaces letters in thousandths of an em and lines in DIPs, where StateUI
gives the first in points and the second as a multiple of the font's own
line: both are worked out against the font's size, a line of Segoe UI taken as
four thirds of it. The lines a label's break allows are the host layer's
([runs of words](../../host/tree.md#runs-of-words)); a `TextBlock` cuts words
short only at their end, so a label cut at its start or in its middle is cut
at its end.

## The user's text size

Words follow Windows' text size (`isFontAutoScalingEnabled`, on unless said)
through `IsTextScaleFactorEnabled` on the text block or the control - and on
a button's caption, which the host makes. A run of a text has no scaling of
its own in WinUI: it scales with its text, `–` in the matrix.

## A button

A button's words are a `TextBlock` of its content, which takes the button's
font and color, and the room between its letters the button holds - a
`TextBlock` spaces its own letters, whatever its control says: wrapped or cut
short at their end as the tree's break says,
and on one line where it says nothing, as WinUI's own buttons stand. Words
wrapped or cut short are measured in the room offered - WinUI breaks them, or
ends them with an ellipsis, only in the room it measures them in, and a
button measured wider than its place is cut square at its edge
([no room asked](layout.md#no-room-asked)); words on one line ask their whole
width. With a
picture the content is composed as WinUI 3 Gallery, the look this host takes,
composes it: a `StackPanel`
holding the picture and the words, across them or down them as the icon's
position says - before, above, after or below - the icon spacing apart, else
WinUI 3 Gallery's 8 DIPs. The picture stands at its own size
([pictures](#pictures)) in a `Viewbox` that makes it smaller, never larger,
where the button is lower than the picture: a chip in the chrome shows it at
the chip's height. WinUI arranges a button at no less than it measured, and
StateUI measures it with no bound on its height, so the picture is bounded
as the button is placed - to the room its place leaves inside the padding
and the outline, less the words' line where it stands above or below them -
and the words stand whole ([no room asked](layout.md#no-room-asked)). With no words the picture stands alone in a `Viewbox`
filling the room inside the padding as its aspect says - fitted, covering it,
stretched across it, or at its own size in the middle. A `Viewbox` grows to
any room it is measured in, so a button showing its picture alone is measured
with no room asked: where the tree states no size it stands at its picture's
own, and filling a stated one, it fills it as placed. Only the words
changing writes them again in their place.

A button drawn in the application's colors keeps them under the pointer and
pressed: its fill is drawn a little fainter each time, as WinUI's own buttons
are, its words and outline as they are - WinUI's template otherwise draws
those states in the platform's colors. They are written as a control's
accent is ([a control's accent](#a-controls-accent)): its template reads
them as it is applied, so a color that comes or goes has its theme read
again, and a button whose style leaves - the colors, the outline, the room -
stands as one that never wore it. The room the tree says nothing of is the
template's own padding, not none. An outline the tree says nothing of is the
template's own border too; an outline nought wide is none, its
`BorderThickness` nought over the template's.

A role draws where the tree draws nothing of its own ([a button's
role](../../host/layout.md#a-buttons-role)): the main action wears WinUI's
`AccentButtonStyle`, and a destructive one's words the theme's critical
color, as a destructive entry's ([a destructive entry](pages.md#a-destructive-entry)):
brushes in a merged dictionary of the button's, which a color the tree
writes into its own resources stands over.

## A button's words

A button's words take a color the tree writes from the keys its style and
its template read - `ButtonForeground` at rest, under the pointer and
pressed, and the `AccentButtonForeground` keys the main action's style reads
- never as the button's own `Foreground`. The template's disabled state
draws the words in the theme's disabled color by setting its content's
foreground, and a color written as the button's own pushes into that same
content through the template's binding whenever it is written: a disabled
button whose color was written again - a panel's tool in the platform's
words color as the theme turns - stood in its color, as a disabled action
on a painted bar did ([the window's chrome](pages.md#the-windows-chrome)).
Written into the keys, a color written again changes the brush the keys
hold and leaves the disabled state standing. A fill and an outline the tree
writes stand in the keys alone too - `ButtonBackground` and
`ButtonBorderBrush` at rest, under the pointer and pressed, the accent's and
a split button's of their own - for a disabled button's ground and edge are
the template's state as its words are. A split button keeps its own
`Foreground` beside the `SplitButtonForeground` keys its template reads: its
disabled state stands either way.

## A button's content

A button holding content is made for it: one single-child layout
(`WinUISingleChildView`) is the button's own `Content`, stretched over the
room inside its padding and its outline, in place of the words and picture
the relay writes there (`stateui_winui_button_set_view`). WinUI measures the
button by that content - a layout of StateUI's placed by none of StateUI's
answers WinUI's measure with the room its child takes at the width offered -
and arranges it, so the button is as large as its content and its own room
ask. The content takes no pointer by the tree's value, so the press is the
button's. What the layout measured is forgotten as something in the content
changes, by the walk that forgets the layouts above a change. The host layer
names the button by its words. WinUI's drop-down and split buttons are
content controls too: each takes the layout as its `Content` and keeps its
own arrow beside it. WinUI hands a control's font, letter spacing and
foreground down to what stands in it, so a button showing content takes no
look for the words it does not show - what the tree says of their size,
weight, spacing and color, a destructive role's color too - and a text in
its content reads as the same text on the page. The theme's own foreground
for a button pressed or disabled still reaches the content, as it reaches
its words.

## A button's menu

A button is made as it opens its menu, WinUI having a control for each: a
DropDownButton where its click opens it, its arrow pointing down; a Button
with a flyout where the click opens it and no arrow shows - an icon alone
opening a menu; a SplitButton where the click is its own, its arrow part
opening the menu; and a Button holding it as its context menu where the menu
is held. Windows takes press and hold for the mouse's other button, so a held
menu opens as any context menu does: a touch or a pen held still, the mouse's
other button, or the keyboard's menu key. A button's context menu is its
`ContextFlyout` beside its flyout, a SplitButton's included. A DropDownButton's
arrow is a part of its template, which nothing public hides, so showing the
arrow or not makes the button anew.

## A link

A link is the button in a link's form (`WinUIButtonView.kind`): WinUI's
`HyperlinkButton` in its own look, which the relay makes as one of a
button's kinds, holding no `NavigateUri`. Its `Click` is heard as a
button's, and the host layer opens the address
(`host/runtime.md#a-link-chosen`). Its words stand in a text block, as a
button's caption does, so the tree's color and the words read back alike,
and what a button's content, picture and box take, it takes. Its style
reads keys of its own - `HyperlinkButtonForeground`,
`HyperlinkButtonBackground` and `HyperlinkButtonBorderBrush`, at rest, under
the pointer and pressed - and the relay names a button's keys in one place
(`buttonKeys`), so the tree's color, fill and outline stand in a link as in
a button ([a button's words](#a-buttons-words)), its disabled state the
template's. It is held down and let go as a button is. A link hands its
accent down to what stands in it, so a link holding content names the theme's
words' color under its own keys (`TextFillColorPrimary`, read again as the
theme turns): its content's words stand as the page's own, and dim with the
link while it cannot be chosen. A button opening a menu by its click or its
arrow is WinUI's menu button whatever form it says.

## A color picker

WinUI's `ColorPicker` is a large panel, not a control that stands in a row.
A color picker is a `DropDownButton` showing the color in a swatch - its edge
`ControlStrokeColorDefaultBrush` and its corners `ControlCornerRadius`, from
the theme - whose `Flyout` holds the `ColorPicker`. Every `ColorChanged`
paints the swatch and tells the host the color as one ARGB number
(`colorChosen`), which the host layer reports as the user's only outside the
program's write (`host/runtime.md#a-color-chosen`). `IsAlphaEnabled` is
`choosesOpacity`.

## An oval button

A button's corners round by one radius each, so its own border draws no oval.
An oval button's background is a brush of the host's, a
`XamlCompositionBrushBase` whose surface the compositor draws: an ellipse of
the button's size, filled and outlined inside its edge, the button's own
border none. It is written where the button's look is, in the lightweight
resources under the pointer and pressed too, its fill fainter there, and
again at each size the button takes. Its fill is one color - a gradient's
first.

## Runs of words

A text's spans are its words, run by run: each a `Run` among the text
block's inlines, taking the color, size, weight, slant, lines and family its
span says and the label's own where it says nothing. The space between a
run's letters is WinUI's thousandths of an em of the run's own size - its
span's spacing, else its label's, so a larger run keeps the label's points
([runs of words](../../host/tree.md#runs-of-words)); a line's height is the whole
text block's, and a span's own is not realized. A run's background is a
`TextHighlighter` over its part of the words - a text block has no background
per run - keeping the run's color on them. The runs stand in place of the
label's own words; a label whose spans are taken away shows its own words
again. A span that changes has its label apply again, so the runs are laid
down whole each time.

## Nothing the program writes is heard

Every native write of an element - a patch applied, a display frame
presented - runs inside `ProgramWrite`. WinUI raises a `ToggleSwitch`'s
`Toggled`, a check box's `Checked` and `Unchecked`, a
`Slider`'s and a `NumberBox`'s `ValueChanged` and a `TextBox`'s `TextChanging`
inside the write that sets the value, so a report during that write is the
write's echo, and the element reports nothing. A control keeps no flag of its
own.

## On or off

A toggle is WinUI's `ToggleSwitch` as a switch - its own form, unsaid - its
`CheckBox` as a check box and its `ToggleButton` as a button that stays
pressed, one view kind in the host: whether it is on, whether it can be turned, and the turn the
user makes, each telling it through the same callback. A switch's words are
its header, over its track, which WinUI names it by; WinUI's "On" and "Off"
beside the track are left empty, and the room its style keeps for them with
them. A check box's words are its content, beside its box, which names it;
with none it takes no room for them: the box alone, where WinUI's style would
reserve the width of words. The words' color goes where the control's style
reads it - `ToggleSwitchHeaderForeground`, a check box's
`CheckBoxForeground` in each state, a toggle button's `ToggleButtonForeground`
off and checked - as lightweight styling. A toggle button's words are its
content; with a picture its content is a button's - the picture in a box
beside a text block, or alone.

A background given to one of them is what it is drawn over in every state:
its templates paint their own backgrounds under the pointer, pressed and
disabled - transparent until then - so the host writes the brush into each of
those resources on the control as well, and the control reads its theme
again so its template takes them.

## A control's accent

A control's tint is its one accent color, where WinUI draws the system's
accent: a ticked box, a switch's track while it is on, a toggle button's face
while it is checked, a slider's thumb and
the track up to it, a progress bar and a spinner. A progress bar and a spinner
draw with their foreground, which the tint is. The other templates take their
brushes from resources named
for the control - `CheckBoxCheckBackgroundFillChecked`, `ToggleSwitchFillOn`,
`ToggleButtonBackgroundChecked`, `SliderTrackValueFill` and their kin - so the tint is written into the
control's own resources under those names, the color itself and fainter
under the pointer and pressed, by the host layer's shares ([a
box](../../host/layout.md#a-box)), as WinUI's accent brushes are - WinUI's
lightweight styling, the same road a toggle's background and a search box's
placeholder color take.

A new color takes the brushes standing under those names in place, and what
they paint follows it: a tint traveling frame by frame changes colors, not
templates. A template reads a resource that comes or goes only as its theme is
read, so a first color after the control is drawn, and one taken away, have
the control read its theme again at once - its theme set to the other and
back, the one road WinUI's public surface offers; no tint takes the names
away, and the system's accent returns. A control's own resources are found by
walking them: `HasKey` and `Lookup` look on into the application's theme,
whose brushes every control shares, and a brush found that way painted over
is every control's.

## A picker

A Picker is WinUI's `ComboBox`: its choices, the one selected, its title as the
placeholder it shows while none is, its words' font and color, and its
choices standing across it - the one shown and each in the list alike, the
list's through a style for its items. The selected one is written only where
the tree changed it or the choices changed, so the user's selection is never
argued with. `isOpen` opens and closes the list; the user's opening and closing are
reported and the program's are not, so the user closing a list the program
opened is reported. The selected choice's mark in the list is the picker's tint.

## A day and a time

A DatePicker is WinUI's `CalendarDatePicker`: its day written short or long -
"d" and "D" - in the user's own pattern, which WinUI's own formatter gives,
between the bounds the tree set or WinUI's hundred years each way, and its
calendar, whose opening and closing follow a picker's list. A day crosses as
its year, month and day in the Gregorian calendar, in the user's time zone,
taken at noon so that no change of the clock moves it to another day. Which
day it shows is the host layer's rule ([a day and a
time](../../host/runtime.md#a-day-and-a-time)): a day not in the calendar
leaves the day shown, one past the range stands at its end, and bounds given
the wrong way round are read the right way.

A TimePicker is WinUI's `TimePicker`, in the user's clock: hours and minutes,
as the user's 12- or 24-hour choice writes them, a time past the day added up
from midnight by the same rule. WinUI's time picker has no
way to open its face or to hear it open, so a time picker's `isOpen`,
`onOpened` and `onClosed` are not realized, and a format beyond the user's
own clock - seconds, a pattern - is not written. For the same reason a face
left open as the picker comes to show another value stays: WinUI names no
picker whose face it is, so what the user confirms there is the choice for the
value shown by then.

The user's day or time is reported, the program's is only shown.

## What shows work

A ProgressBar is WinUI's `ProgressBar` over the range 0 to 1, a fraction past
either end standing at that end ([a value in a
range](../../host/runtime.md#a-value-in-a-range)); an Spinner is its `ProgressRing`,
turning while its work runs and gone while it does not.

## A stepper

A Stepper is WinUI's `NumberBox` with its spin buttons beside its number: the
number the user can also type, the buttons and the arrow keys moving it a
step, Page Up ten. The number is written in the user's own way with as many
decimals as the step and the range take, and the value is kept inside the
range ([a value in a range](../../host/runtime.md#a-value-in-a-range)). Words
that say no number - an emptied box among them - leave the number where it
was: the box is given it back, and nobody hears it as the user's.

## What assistive technology meets

What an element says for assistive technology - its identifier, its label,
its hint and its heading level - is WinUI's `AutomationProperties`:
`AutomationId`, `Name`, `HelpText` and `HeadingLevel`, level for level up to
the ninth, which stands for any deeper. A word the element does not say is
cleared, not written empty, so a control's own name - a button's caption -
stands where no label replaces it.

A WinUI control is the kind its class makes it and says its own value, so a
kind and a value are said only by a layout StateUI draws: its panel's
automation peer answers with the control type of the kind - a button, a check
box for a toggle, a slider for something adjustable, a hyperlink, an image,
text - and with the value pattern holding the value, read-only.

Whether it is met at all is its accessibility view: an element hidden is
`Raw`, which assistive technology skips while it still meets what stands in
it; an element that says it is not hidden is `Content`; one that says
nothing keeps the view its control has. An element left out with its
children is `Raw`, and a layout so left out answers assistive technology with
no children at all, its panel's automation peer holding them back. WinUI has
no property that leaves out a subtree, and the host reaches into no
template's parts - the title bar's padding columns, a true defect's, are the
one it does ([the window's chrome](pages.md#the-windows-chrome)): a control
left out is left out alone. What most templates
draw - a button's words - WinUI already keeps out of what is read. A link's
words WinUI meets as text of their own; being the host's own content, not a
template's part, they are `Raw` while the link is left out with them. The parts
an activity ring, a stepper, a search box and a day's or a time's picker
draw stay met, `☑️` in the matrix.

A spinner's `ProgressRing` writes its own accessibility view each time it
turns, stops or is loaded - `Content` turning, `Raw` still - over what the
element said. The host keeps what the element says in the ring's `Tag`, and a
callback on the attached property writes it again after the ring's own; an
element saying nothing keeps the ring's rule, which the host restates rather
than clears. A button's words are made anew whenever what it shows changes
shape - a picture, a line break - and the new words take what the button says
of assistive technology meeting them.

Assistive technology meets an element only through its automation peer, and
WinUI gives a shape and a canvas none. A shape stands in a figure of the
relay's, and a canvas is a panel of the relay's;
each answers with the figure's peer - an image, pressed as a tap while the
view listens for taps - met by itself only while it has a name or says it is
met, so a decoration says nothing to a screen reader. A menu's item and a
toolbar's carry the element's identifier as their automation id.

## A slider in steps

A `Slider` snaps its value to `StepFrequency`. The host sets the step to a
ten-thousandth of the range - WinUI's own, where the other steps are the host
layer's - so a value the user drags to has that as its
finest step. On a desktop the keyboard moves a slider too: an arrow key
moves it a hundredth of the range and Page Up a tenth, as WinUI's own slider
steps 1 and 10 across 0 to 100. A new range keeps the value the thumb stands
at, inside the range, unless the tree wrote a new value with it: a hand on the
thumb is never argued with. The range is widened before it is narrowed, so
neither end clamps the value on its way.

## A field and its words

A field is a `TextBox` on one line. It reports all its words from
`TextChanging`, which WinUI raises inside the write that changes them - a
key, a paste, or a program's write - where `TextChanged` comes later, once
the write has ended and `ProgramWrite` with it. A report comes back as the
value of the state it carries: the host writes the words only where they
differ from the field's own, so the render a keystroke causes leaves the
user's words and caret alone. Words the program writes put the caret after
them.

`maximumLength` counts characters, as the contract does - WinUI's own bound
counts UTF-16 units, so the host keeps none there. The field keeps the first
characters that fit and writes them back, as the program, when typing goes
past the bound - but not while an input method is composing the words:
written under it, the composition is lost. The relay hears
`TextCompositionStarted` and `TextCompositionEnded`, tells the words as
composing meanwhile, and tells them again as it commits them, when the bound
cuts them (`InputWordsArithmetic.held`). A `textCase` puts every letter typed in its case through the
text box's `CharacterCasing`, and the host writes the program's words in it
too. An editor's `TextBox` ends each line with a carriage
return, where StateUI's words end it with a line feed: the host reads and
hears every line's end as a line feed.

A test types by writing the field's words outside a program's write, which
WinUI reports as it reports the user's ([typing](conformance.md#typing)); a
button, a switch and a slider are driven through their automation patterns.

How the words are taken is the tree's where it says so and WinUI's where it
does not: read only, and the traits the host layer reads once ([what typing
is given](../../host/runtime.md#what-typing-is-given)) - spell checked and
predicting the next word, WinUI's defaults both on and plain words neither,
and the text box's input scope, which picks the on-screen keyboard: its keys
by the purpose, `Text` where sentences start in capitals, `Chat` where emoji
are offered. A question's field takes the same. The words stand across the
box as their alignment says, the placeholder takes its color, and the caret
and the selection are put where the tree put them, in the characters WinUI
counts, only where the tree changed them.

A search box is WinUI's `AutoSuggestBox` as it is: the text box its template
holds takes the box's style, which carries whether it is read only, the case
typing takes, the words typed across it, and how typing is checked, predicted
and keyed. Its caret and selection stay that text box's: the box offers none
of its own, so the register records them as not planned. The template reads the
placeholder's color from theme resources, which the box's own resources name
again - at rest, under the pointer, focused and disabled - as a control's
accent is ([a control's accent](#a-controls-accent)). It stands the
placeholder at the start whatever the text box says, so the register records
the alignment in part: the host leaves the box's template to stand its
placeholder.

A test of a search box types into the text box its template holds: the
search box's own words written from outside are the program's to it, and
reported as such. The search box tells those words a moment after it takes
them, so a test waits for them before it submits the query - as a key is
told before the next is pressed - and submits through the search box's
automation peer, as its own button does.

## A password

WinUI's `TextBox` shows every word it holds; a password is another control,
the `PasswordBox`. A field whose `isPassword` turns on stands a `PasswordBox`
in its `TextBox`'s place, and one that turns off a `TextBox` again: the view
keeps its number and its place in its layout, takes the words it held over,
and lets the old control go. What every view hangs on its control - the
user's input it listens for, its focus heard, whether it shows, how opaque
and where drawn - comes off the old one and goes on the new, the keyboard the
old one held goes to the new once WinUI has laid it out, and its element
writes the new one every value it holds, as it does a control just made. The
view says the keyboard came or went only as that changes, so the control
taking the keyboard in its place says nothing heard.

A `PasswordBox` reports its words from `PasswordChanging`, raised inside the
write as a text box's `TextChanging` is, and its Enter submits. It takes the
placeholder, its color through the theme resources its template reads, the
font and the words' color, and the input scope - digits for a numeric
purpose, a password's otherwise, the only two it takes. It has no read-only
state, alignment, case, caret or selection, and no spell checking or
prediction: a password field keeps none of them, which the register records
beside `isPassword`.

## Return

A field submits when Enter goes down in it; the key's release reaches nothing.

## An editor

A TextEditor is a `TextBox` of several lines whose Enter starts a new line and
submits nothing, its words wrapped and scrolled inside it. Growing with its
words, it is measured with the room below it open and takes the height they
take, WinUI telling its layout as they change; not growing, it keeps a
line's height, whatever it holds - the height the layout gives it is the
room it scrolls in.

A line's height is what an empty `TextBox` standing as the editor does - its
style, font, padding, border and least height - measures on the editor's
window: the relay keeps one for each editor that does not grow. The theme's
least height alone, 32, is a pixel short of a line at 125%, where the line's
19.2 points and the box's border and padding take 32.8, and the editor would
show a scroll bar over its one line. Off the tree a box takes no style of its
own and measures its least height alone, so it is given WinUI's own,
`DefaultTextBoxStyle`, the key WinUI's styles are based on; on the editor's
`XamlRoot` it lays out on that window's pixels.

## A field's selection

A field and an editor are both a `TextBox`, whose `SelectionChanged` the
relay hears beside its words (`hearWords`) and hands on with the selection's
start and length in UTF-16 units and whether an input method composes
(`selectionChanged`). The Swift view reads the box's words back, counts the
units as characters and tells the tree what the host layer's rule lets
through ([a selection told](../../host/runtime.md#a-selection-told)). A
search box is an `AutoSuggestBox`, which keeps its caret in its template's
text box and offers none of its own: its selection is `–`, as its caret is.

## A search field

A SearchField is WinUI's `AutoSuggestBox` with its search glyph: its words and
placeholder are the box's, its query - Enter or the glyph - submits, and only
a change the box calls the user's is reported. The box types in the text box
its template holds, which the box styles: its `TextBoxStyle` - WinUI's own,
with the case the typing takes and whether it is read only - reaches that text
box whenever it stands, before its template does or after. A test types in a
read-only one no more than the keyboard does.

## Pictures

An Image shows a picture from the application's `Images` folder, beside the
executable, by the file name the tree gives it: the first of the files the
name stands for that the folder holds ([a
picture](../../host/layout.md#a-picture)), so where the tree asks for a PNG
the folder holds as an SVG, the SVG is shown - the application's pictures are
written once, as SVGs, for every host.

A picture is its own size, whatever room its layout offers: an SVG the size
it declares - its width and height, or its viewBox - and a bitmap its pixels,
once WinUI has read it. WinUI measures an `Image` at as much room as it is
offered, and an SVG at the size it last drew it, so the host reads the size
itself, and the image asks WinUI for no room
([no room asked](layout.md#no-room-asked)): it is drawn in the place its
layout gives it. A bitmap is read after its layouts were measured; once it
is, the relay asks the layout holding it to measure again
([a change told upward](layout.md#a-change-told-upward)).

WinUI draws an SVG into pixels and takes those pixels for DIPs. The host has
it drawn at the size it shows at in its room, in its own proportions, at the
display's scale - again only as it crosses a step of its pixels
([a picture](../../host/layout.md#a-picture)), so a size in motion does not
draw it every frame - and WinUI's `Stretch` fits it, fills with it, or
centers it. An SVG declaring its size is drawn once as it opens, when its
layout places it, and not at WinUI's own size first: each drawing is a
rasterization the picture stands blank through. A later drawing is made by
a second image under the one shown, which keeps its drawing until the new
source says it is drawn (`Opened`); then the new image takes its place and
what assistive technology met of the old. Until then it is met by nobody
(`AccessibilityView` raw): assistive technology meets a picture once, as the
image it shows - past the border and the panel it stands in. The trap: given
to the border, an identifier, a heading or a hint reached nobody, while a
name still read through it. Only an image still drawing that
source hears it: one given another picture or another drawing meanwhile waits
for it no more. A source already drawn - another
picture showing it at that size - is shown at once. The trap: a ring of
cards growing under two fingers blinked out, every card blank for frames as
each was drawn again. A centered SVG gives the image its declared size, in the middle
of the room. A stretched picture keeps no proportions and is drawn at its
room's size: WinUI fits an SVG into its pixels in the SVG's own proportions,
leaving bands, so the relay reads a copy of it that has given them up - and
its own size with them (`preserveAspectRatio="none"`, width and height
`100%`) - among the system's temporary files, named by what it holds: every
run showing the picture shares the one copy, written where it is missing and
whole before it takes its name, so no run leaves another behind.

Every SVG is read by its file's address, once for each file, the pixels it
is drawn at and whether its proportions are let go, and that one source is
shared by every picture, button and icon showing it in every window: a
picture drawn at a new size takes the source for that size. An SVG read from
memory costs a surface as large as the window - the Gallery's Home held some
2.7 GB that way, 64 MB read by address - and drawn at its size, an SVG read
by address stands whole under a turn with an uneven scale, a wheel's side
cards (`testEverySVGIsReadByItsFilesAddress`). The relay keeps each source
weakly, with its file, which is how a picture's file is read back. WinUI's
renderer draws no SVG text: a picture's words are outlines.

A picture with frames - an animated GIF - runs them as the Image is told, or
where it is told nothing, and stands on the frame it reached while it is told
it does not: the relay writes
the bitmap's `AutoPlay` and, once it is read as animated
(`IsAnimatedBitmap`), plays or stops it. Each picture shown is a new bitmap,
so it is told again as it is shown; the conformance case reads `AutoPlay`
back (`ImageFamily`, `isAnimating`).

## Drawn once the pass is over

A picture is given its drawing once the layout pass placing it is over
(`WinUIRuntime.afterLayout`). An image given a source asks to be measured
again, and a measure asked for inside an arrangement ends the pass there: XAML
goes back to measuring, and reaches the next picture in the pass after. The
Gallery's first page, a menu of twenty icons and ten cards, took forty-seven
passes so, where it takes a handful now. XAML gives up after some hundred steps,
the windows of a thread together, so an application brought back with two such
windows ended at its start. A turn later every picture of the page has its
source at once, and one pass takes them all.

## Icons

A picture crosses to the relay as lines: the files a name stands for, an
icon as `glyph:` and its code point in Segoe Fluent Icons
(`PlatformIcon.fluentGlyph`), or bytes as `bytes:` and their base64
(`WinUIPictures`). An icon is a `FontIcon` - a `FontIconSource` on a title
bar - drawn in the theme's font for symbols and colored by what holds it,
as WinUI's own icons are.

An Image stands its picture in a border: an `Image` for a file or bytes, or
for an icon a `FontIcon` in a `Viewbox`, which fits it to the room by the
aspect; an icon's own size is the font's, 20 DIPs. Assistive technology
meets the image or the icon - an icon as an image too: the Image element's
icon is a `FontIcon` of the relay's own (`StateUIIcon`) whose peer says
`Image` where WinUI's would say a group, its glyph no part of it - and
what it was told of one stays with the
next as the picture turns - into an image, another icon, or the same icon
fitted anew, each a new glyph in a new box. Bytes are read from memory into a bitmap, whose
size is known once WinUI has read it, as a file's is.

## A web view

A WebView on WinUI is a backend, `lib/Backends/WebView.WinUI`: WinUI's
`WebView2`, made by the backend's own C++/WinRT relay through the host's
registration of an application's own controls, its page asked for once the
element's values are applied. It runs over the system's WebView2 runtime: the
WebView2 package's component and loader stand beside an application linking
the backend, which declares them (`Packaging/runtime.txt`), as the Windows App
SDK's runtime stands beside every one. Its `CoreWebView2` stands a moment after it is
first asked for a page, so a page asked for before then is gone to once it
stands, in the order asked. What the page does comes back as the element's
events: a navigation as it starts and as it ends, why it began by the host
layer's rule - the program's step, else what WebView2 tells, which does not
tell a step back from one forward - and whether there is a page behind and
ahead as it changes ([a web view](../../host/web.md)). `WebReloadSource`
keeps the complete source the program asked for until its navigation ends
well, and authored HTML with a base after it, as
[the shared reload rule](../../host/web.md#the-source-to-reload) says: the
page again asks for that source anew - WebView2 leaves a reload of a page
still coming as it is. A navigation the view did not ask for, and a step
back or forward, give the page again to WebView2's own history. A script's answer is the JSON WebView2 writes its
value in, read by the host layer's rule, and the end of the page's web
process is heard as WebView2 tells it. A WebView2 that does not start - no
runtime where its loader looks, as on a Windows 10 without the Evergreen
runtime - tells the page asked for failed, and says why on standard error,
never a blank view and nothing. The agent it names itself by is the
tree's, and the runtime's own where the tree gives none, taken back from
when its `CoreWebView2` stood; an agent the tree gives while the
`CoreWebView2` still comes is the one its first page asks as - the relay
keeps the one asked for last. Its page takes the user's hand: a web view hears none
of it as a view does - WebView2, listened to by WinUI, ends the process - so
its taps, pans, swipes, pinch and pointer are none on WinUI.

A document written in place is what its address answers - written as
WebView2 asks for it again, its scheme and host in small letters and its
path at least a slash, else the request would not match and go to the
network - the view serving
it through `WebResourceRequested` whenever the view asks for it - going back
to it too - and nothing is fetched: at its own address, which its relative
links resolve against, else at one the backend gives it, under
`https://page.stateui.invalid/<view>/`, which no network answers. The view
keeps each document while its history may lead back to it, and answers its
own addresses through one filter - WebView2 checks every request against
every filter it holds, and a preview written again at each key would add
one a key; an address of the document's own gets a filter the first time
it is served. WebView2 leaves a
`data:` address unfinished, sent to it or taken back to - `NavigateToString`
goes to one - and every navigation after it.

## A text role

Words in a text role stand at the size and weight of WinUI's text block style
for it: `.display` TitleLarge's 40, `.title` Title's 28, `.subtitle`
Subtitle's 20 and `.headline` BodyStrong's 14, each semibold, `.body` Body's
14 and `.caption` Caption's 12. The largest is the largest title WinUI's own
pages head with, in proportion to the other platforms' largest (26 to 34);
WinUI's Display, 68, stands twice that. The size and weight the tree gives stand over the
role's (`TextLook.standing`), and every element showing words - a text
block, a button, a field - takes them as its `FontSize` and `FontWeight`; a
weight of none clears the element's own back to the theme's. Digits of one
width are `Typography.NumeralAlignment` at `Tabular` on the element, on a
button's caption and on a run.

## A font's family

A family reaches XAML's `FontFamily` by its name (`WinUIView.familyName`): a
name the tree gives, Consolas for letters of one width - the face WinUI's
reference application sets its code in - and, for the platform's own font
said, `XamlAutoFontFamily`, XAML's name for its own default family: words
set in it stand as words given no family do. No family clears the element's
own back to its style's.

## A picker's segments and radio buttons

A picker offered as segments is WinUI's `SelectorBar`, an item for each
value; one offered as radio buttons is its `RadioButtons`. The relay makes
the one the picker's presentation asks for (`stateui_winui_picker_make`'s
kind) and tells its selection through the same callback as a `ComboBox`'s; the
program's selection is written as every program write is, so it is never told
back - and `RadioButtons` applies it a turn after the write, once its buttons
stand, and tells it as a change, so a change to the selection standing is no
user's. A selection written while the group tells one - the application putting
another value back as it hears the user's - changes the group's number alone, and
the button the user pressed stays checked: once told, the group is told the shown
one and the written again, which it takes as a change (`showSelection`). A button
taken away takes the selection with it as the group is next laid out, after the
write that follows it, so options that change are said by the buttons standing.
A test reads the button that shows itself checked, and not the group's number
(`checkedButton`). Only a `ComboBox` has a list to open, a placeholder and choices across
it.

Offered as a bar of tabs it is a `SelectorBar` too, made from XAML so that its
ground - the theme's acrylic, a flyout's edge and corners - follows the theme
(`floatingBar`). A tab's and an option's words and picture go on an item by one
function (`showChoices`), the picture as tall as the theme's icon on a tab.

A `ComboBox` and `RadioButtons` take words as they are, and an option with a
picture as an item whose content is the picture and the words in a row, or one
over the other (`showPictured`). A closed `ComboBox` takes the selected item's content onto
itself, so the item keeps it in its tag, where a reader and the list's opening
find it: while the list is open every row says its words, and once it closes
each says what the field shows. Options of words alone stay WinUI's own items, which
a `ComboBox` finds by the letters the user types.

## A row that left

A row of segments or tabs is a `SelectorBar`, and assistive technology holds
the items it read for as long as it likes. Choosing through an item whose row
has left the window - its automation peer's `Select` - sets WinUI's UI thread
looping for ever, and the application stops answering. So a row whose element
leaves takes every item off itself (`stateui_winui_choices_let_go`, from the
picker's and the tab row's `detach`): an item held after that belongs to no
row, and choosing it does nothing.

## A field's outline

A field the tree outlines (`stroke`, `lineWidth`) wears it as its border, and
its corners as the tree's shape rounds them at the field's size: the field's
own properties, and the keys its template reads in each of its states -
`TextControlBorderBrush`, under the pointer, focused and disabled - so the
outline stands whatever the field is doing. A search box's template hands its
box what the search box is given.

## The language of the words

A view says the language its branch is written in as its `Language`, which
Narrator speaks its words in and WinUI sets them by; WinUI hands it to what
stands in the view, so a view says it only where it does not hold it from the
view it stands in: its own, the first views of a window, and what stands
apart from the page - a sheet's page in its `ContentDialog`, a popover's in
its `Flyout`. None said, WinUI's own stands.
