# Controls on UIKit

Which of UIKit's own controls each element is, and what the host does around
them.

## Toggles, values and indicators

A toggle as a switch - its own form, unsaid - is UIKit's switch; a Slider, a Stepper, a ProgressBar and a
Spinner are UIKit's own too. UIKit has no check box, so a toggle as a check box is a
button of its own showing the system's symbol for a box, ticked or not,
before its words: a tap turns it either way. A switch's color is its color
when on, a box's the color of its symbol. What the program writes is only
shown - UIKit's controls send no event for a value set in code - and what the
user does is reported.

## A spinner

A still spinner shows nothing and keeps its room, as on every host. UIKit's
indicator hides itself when it stops by setting its own `isHidden`, which is the
host's for an element's view: it says whether the view is shown, and an
author's `.visible(false)` would be undone by the next start. So the element's
view holds the indicator, the indicator hides itself inside it, and the
element's `isHidden` stays the host's.

## A switch's words

A toggle's button is a `UIButton` whose primary action changes its
selection, its words its title, its picture its configuration's image - the
one of the state it stands in, set again as the tap turns it (`ToggleFace`).
`UIKitLabelButton` gives both buttons and toggles the same
[destination frame for their label](../../host/motion.md#words-on-the-way).
The toggle applies its title and image together without a second UIKit
transition. Otherwise the outgoing image stretches to the new symbol's
width while both remain visible. The button's box still moves.

`UISwitch` has no words, so a switch with words is a view of two: the words
from its start and the switch at its end, mirrored right to left, the way
Settings sets a switch in a row. The switch is measured at its own size, the
words take the rest. The words belong to the switch: a tap on them turns it,
and VoiceOver meets the switch alone, named by the element's label or else by
its words, the label beside it left out (`UIKitAccessibilityPresenting`). Words
wider than their room stand on more lines.

## Pickers

A Picker is UIKit's pop-up button: its menu holds the choices, the selected one
ticked and its picture and caption on the button, and the picker's title stands
there while nothing is selected, which UIKit's own selection-changing button cannot
say, so the host keeps the tick itself. Its caption takes the font and color
the tree gives it, as a button's title does, and its tint colors the arrow
beside it alone. A menu cannot be opened from code, so a picker's `isOpen` is
left unrealized; its opening and closing are heard.

A DatePicker and a TimePicker are UIKit's date picker, compact. A day of the
calendar and a time of the clock belong to no zone, so the picker counts and
shows them in the Gregorian calendar at UTC: the day the user picks is the day
the tree reads. It draws its words in its own font and color.

## A bar of tabs that picks

A picker of the kind `.tabBar` is UIKit's `UITabBar` with no controller over it
(`UIKitTabBarPickerView`): the bar measures, floats and draws itself as a tabbed
view's does, an item for each option written by the one rule both take
(`UITabBarItem.show`). It hears only the user's selection.

A symbol is a template, and turned into pixels it loses the color of what holds
it: a menu's row, a button and a radio button's words take the symbol itself,
sized by their font, and a segment and a tab, which tint what they are given, a
drawing of it at a tab's height. A segment draws words or a picture and never
both; a picture alone carries the option's words as its own
`accessibilityLabel`.

## A field and its words

A TextField is UIKit's field, a SearchField its search field, a TextEditor its
text view; each takes the words the tree changed and leaves the user's typing
and caret alone. One delegate serves them all: it reports the user's words,
cut to the view's bound, keeps a field's words unchanged while it is read
only - a read-only editor is not editable - and hears the return key as
submitting a field, giving up the keyboard where the return ends the typing
([the keyboard down](../../types/keyboard.md#the-keyboard-down)). A caret and a selection are
counted in characters and handed to UIKit in its UTF-16 units. A text view has
no placeholder of its own, so an editor shows one in a label over itself; an
editor that grows with its words asks for their whole height instead of
scrolling them.

## An editor a line tall

An editor that does not grow stands a line tall where the tree states no
height, whatever its words hold, and scrolls within that line: its font's
line and the text view's own inset above and below it. A text view that
scrolls has no height of its own to ask, so it would stand no room at all in
a stack - in a panel beside its title, nothing of it shown. A height the tree
states still wins, and a taller room shows every line it holds.

## A field's selection

The one delegate of a field, a search field and an editor
(`UIKitTypingDelegate`) hears UIKit say a selection moved -
`textFieldDidChangeSelection`, `textViewDidChangeSelection` - and tells the
tree what the host layer's rule lets through
([a selection told](../../host/runtime.md#a-selection-told)), read as the
view's `selectedTextRange` in characters. The registration marks its own
writes of the words and of the selection (`isWriting`), and says each to the
rule (`wordsWritten`, `applied`), so a notice UIKit sends after the write is
the tree's own, told to nobody.

## A text's words

A Text is UIKit's label showing its words - or its spans' runs, each its
own look over the label's - as attributed text: the font, the color, what
stands behind the words, the space between the letters, a line's height and
the lines under or through them. Its padding is room it keeps around the
words, as it measures them and as it draws them, standing them down its room
as the tree says, which UIKit's label does not do of itself. Its background -
a color or a brush - fills its whole box, that room included, painted
before the words: they are the label's own drawing, which a layer laid over
it would cover.

A label resized draws its words again, whatever its height comes to. UIKit
does not always do so when the width alone changes - a label measured for
its new width first, its line count the same - and its old drawing then
stands stretched to the new box, its lines breaking anew only when something
else has it drawn, half a second later in a sidebar's slide.

## The user's text size

Words follow the user's text size (`isFontAutoScalingEnabled`, on unless
said) through `UIFontMetrics`: a size the tree gives, or the body's at the
platform's own text size, is scaled for the view's traits, and a field and
an editor carry `adjustsFontForContentSizeCategory`. A label builds its words
again, and a button, a picker and a check box update their configuration,
as the user's text size changes. Words that do not scale stand at their size
whatever the user chooses. A day's and a time's picker draws its words in
UIKit's own font, which follows the user always - `–` in the matrix.

## A button

A button's words stand centered on every line they wrap onto, as the
platforms drawing their own buttons' words stand them; a link's keep the
reading's start, as words in a paragraph do. A Button is UIKit's button, its
configuration what the tree says: its words and their look, an icon beside them, the box behind them - its color, its
outline and its shape - an oval a face of the button's own, the
configuration's background view, which its corners cannot draw - and the room
inside it. Its corners are rounded as it is laid out, by the host layer's
radius (`BoxArithmetic`): a capsule's half its shorter side. UIKit's own
capsule makes a button showing a picture alone a circle as wide as it is high,
whatever room the tree gives it beside the picture. What the tree leaves
unsaid is a plain configuration's own: an empty fill there is the tint's, so a
button whose style leaves takes the plain box again, never an empty one.

The box reaches UIKit whole, its radius with it, in one configuration given
only when it differs. UIKit rounds its box from the last configuration it was
given, and takes a highlight off in an animation of its own: a box given
first with a fresh background's own corners - 17 points on a phone - and its
radius after, frame by frame as its color travels, has the highlight's end
move its corners from 17 back to the capsule's.

A role draws where the tree draws nothing of its own ([a button's
role](../../host/layout.md#a-buttons-role)): the main action wears UIKit's
filled configuration, the tint behind white words - the configuration worn
again with all the button set on the other - and a destructive one's words
the system's red, as UIKit's alerts and menus mark one. UIKit's own role,
which the button carries too, sets the main action's words semibold.

## A button's content

A button holding content is made for it: one single-child layout
(`UIKitSingleChildView`) stands inside the button in place of its words and
picture, inside the room its configuration keeps - the tree's padding, else
the plain button's own insets - and clear of its menu's arrow. The button
fits its content and that room (`sizeThatFits`), as tall as its content takes
at the width offered. The layout takes no touch, so UIKit's hit test answers
the button for a touch on its content. A change inside the content forgets
what the layout measured as the walk above it forgets its layouts'
(`forgetContentMeasurements`): the button is no layout view, and would keep
its content's first size. The host layer names it by its words. A menu's
mark and a split's arrow stand at the button's far edge as beside words: the
room they take is the configuration's, which the content stands inside.

## A button's menu

A button whose tap opens its menu shows the menu as its primary action and
wears an arrow pointing down after its words, inside its padding - a mark,
the whole button taking the tap. UIKit's own menu indicator points up and
down, which says a choice of values, as a picker's. UIKit draws no split button,
so a split button keeps its tap and holds an arrow of its own: a `UIButton`
with a chevron at its trailing edge, the whole height, set off by a line,
opening the menu with a tap; the button keeps room for it inside its padding,
so its words never run under the arrow, which takes the words' color.

VoiceOver meets a split button by its words - what is said of the button, its
identifier and its language among it - and, beside them, its arrow - a
button of UIKit's own named by the platform's word for more
(`ButtonMenu.arrowWords`), opening the split's menu; a button holding a menu
left out leaves its words and its arrow out with it.

## A dragged button's menu

A menu UIKit shows as a control's primary action opens on touch-down, so
a long press never reaches the drag interaction that lifts the view: a
button whose tap opens its menu, or a picker, that is also dragged
(`.dragValue`, or its words dragged between views) would open its menu for
a tap and for a long press alike, and never be dragged. Such a control
holds no menu of its own while it waits: its tap, as it ends, gives the
control the menu as its primary action and performs it
(`performPrimaryAction`), and the menu, closed, is taken back, so the next
long press is the drag's again. A control nobody drags keeps UIKit's
primary action. One type holds the rule for a button and a picker alike
(`UIKitTapMenu`).

## A link

UIKit has no link control of its own. A link is the button in a link's form
(`UIKitButtonView.kind`): the plain `UIButton` with no room of its own, its
title underlined - by a transformer over the one the tree's look writes - in
the configuration's foreground, the link color or the tree's, with the link
trait, which VoiceOver names by its words. The color stays the
configuration's, not the title's own, so the button grays it while the link
cannot be chosen. Everything else is the button's. Its tap is the button's;
the host layer opens the address (`host/runtime.md#a-link-chosen`).

## A color picker

A color picker is UIKit's `UIColorWell`: a tap presents the system's color
picker - a sheet on a phone, a popover on an iPad - and each color the user
chooses there changes `selectedColor` and says `valueChanged`, which the host
reports as the host layer reports a color (`host/runtime.md#a-color-chosen`).
The well's `supportsAlpha` is `choosesOpacity`. A color the program writes
sets `selectedColor` and says nothing.

## Accessibility

What VoiceOver meets of a view is what the tree says of it - its label, hint,
kind, value and heading, whether it is met by the host layer's rule - over
what the view says of itself, to which it returns where the tree stops saying.
Whether it is met is written only once the tree says: UIKit answers no for a
button until it shows words, and for a slider until its accessibility bundles
are loaded, a while after the first page, so an answer read as a view is made and
written back would leave the user a button's words and no button
(`isMetByItsKind`). A control UIKit makes a container of parts - a stepper's two
buttons, a row of choices, a date and its time - and a split button, its words
beside its arrow, is met by them (`isMetByItsParts`): a word said of it names it
and never makes it one element, which would hide the parts. A stepper's buttons and
a split button's words carry the name; a row of choices and a date are a group
VoiceOver names as it comes to them (`.semanticGroup`). A progress bar and a spinner
are met as UIKit's own inside the host's view, so a named one still says how far it
went. Traits are written only where one turns: what is written stands over those
UIKit works out as the control changes. A kind is a trait, and one said takes
the place of the traits of a kind the view has of itself, keeping the rest -
selected, not enabled. Its actions are custom actions, and a view StateUI draws
that says it is adjustable takes VoiceOver's swipes up and down as its
increment and decrement; UIKit's own control steps as its own kind does, or
not at all. A view
holding no children of the tree's - a date or time picker, a spinner - is one
thing to the user, though UIKit offers VoiceOver the parts inside it: hidden,
it hides them too. A layout hidden from VoiceOver keeps its children met; only
a layout hidden with its children hides them.

A Text is a `UILabel`, which UIKit meets while it shows words - and a text's
words often come after it is made: its runs mount after it, its words from a
state may begin empty. Whether it is met is therefore never read once and
kept: the text view keeps what the tree says (`UIKitAuthoredAccessibility`)
and, where the tree says nothing, answers as UIKit answers for the label now
(`UIKitTextView`, `UIKitAccessibilityTests`). The trap: read once as it is
made, a text of runs is empty, and stands unmet for good with its words.

UIKit's accessibility bundles - loaded in an application wherever VoiceOver
runs - answer for UIKit's own controls over what is set on them: a color
well names itself "Color" as a button, a switch says "0" or "1". The controls
StateUI makes are subclasses of its own (`UIKitColorPickerView`,
`UIKitSwitchControl`), which keep what the tree says
(`UIKitAuthoredAccessibility`) and answer it before UIKit's own; what the
tree leaves unsaid is UIKit's. The host's suite runs
as VoiceOver does, the simulator's application accessibility on
(`stateui repo test --suite host:uikit`), so what it proves is what a VoiceOver user meets.

## A web view

A WebView is WebKit's own web view, the one Apple's hosts share
([the web view on Apple's platforms](../apple/web.md#a-web-view)).

## A text role

Words in a text role stand in UIKit's font for it at the platform's own text
size (`UIFont.preferredFont(forTextStyle:compatibleWith:)` at `.large`):
`.display` the large title, `.title` the first title, `.subtitle` the second,
`.headline`, `.body` and `.caption` the first caption. The size and weight
the tree gives stand over the role's (`TextLook.standing`); the font is the
system's at the size and weight that stand, or the named family with that
weight in its descriptor. Where the words scale, the style's own metrics grow
them with the user's text size (`UIFontMetrics(forTextStyle:)`), so a title
grows as UIKit grows its titles; words with no role grow as the body does.
Digits of one width are the number-spacing feature in the font's descriptor
(`kMonospacedNumbersSelector`), which the grown font keeps.
A day's and a time's picker draw their words in UIKit's own font and take no
role.

## Selectable words

A `UILabel` selects nothing, so a Text whose words the user can select stands
in UIKit's text view instead (`UIKitSelectableTextView`): read only, not
scrolling, its container's padding gone, showing the words, runs, alignment
and breaks a label shows (`UIKitLabelWords`, through `UIKitTextWordsView`), and
measured as the label is, wherever down its room the words stand. The
registration makes one or the other by the value the text is made with,
and another value makes the text anew. A disabled one selects nothing.

## A field's outline

A field the tree outlines or shapes (`stroke`, `lineWidth`, `shape`) draws
it on its own layer - the border in the stroke's color and width, the
corners as `BoxArithmetic.cornerRadius` rounds the shape at the field's size,
again as the size changes, so a capsule's ends stay whole - and a field on
one line lays its own frame aside (`borderStyle`), taking it back where the
tree outlines it no more (`UIKitFieldOutline`). Laid aside, that frame takes
its measures with it - UIKit sets the words of a frameless field against its
edge and measures it a line tall - so an outlined field keeps them, read off a
field in its own frame in the same font: as tall, its words set in as far, and
no less than half a round end. An editor keeps its corners of 8 where the
tree says no shape.

## The language of the words

Every view holds the language its branch is written in as its
`accessibilityLanguage`, which VoiceOver speaks its words in - the control a
view presents where it presents one. UIKit hands a view's language to no view
inside it, so each view is given the language it holds, and everything
following an element is given it again when that element's changes.
