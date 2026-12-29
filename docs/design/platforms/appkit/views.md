# Views on AppKit

What the AppKit half's views are given by the host rather than finding for
themselves.

## Pictures

What crosses the boundary for a picture is a name, and the files behind it
belong to the runtime: it knows the application's resource directory and
keeps the pictures made ([the pictures
made](../apple/pictures.md#the-pictures-made)), so one name is loaded once
however many views draw it, and a view handed it again finds the same image
and nothing changed. A drawing keeps no pixels of the sizes it is drawn at
([a drawing keeps no
pixels](../apple/pictures.md#a-drawing-keeps-no-pixels)). A registration is
made once for the whole process and has no runtime to ask, so the host
hands every view it makes, through `AppKitPictureResolving`, the means to
resolve a name. A name the application has no file for resolves to nothing.
An icon resolves to its SF Symbol (`PlatformIcon.sfSymbol`), a template image in the
color of the control holding it, and bytes to the image they encode. An
image view tints a template in the label color, as the words beside it; left
untinted, it draws one in the secondary label color. A bordered button tints
a template in the platform's color alone, so where its words stand in one of
their own - a role's red, the tree's color - it shows a copy of the icon
drawn in theirs.

## Accessibility on the control

A host view that wraps one native control hands assistive technology that
control in its own place, through `AppKitAccessibilityPresenting`. The
author's words, the role and whether the element takes part are written where
VoiceOver meets the control, not on the view around it. A kind the element
says is an accessibility role - a button, a check box for a toggle, a slider
for something adjustable, a link, an image, static text - and a value its
accessibility value; a slider and a date's or a time's picker say their own
value over any given. Its actions are custom actions, and a view StateUI draws
that says it is adjustable takes VoiceOver's increment and decrement; AppKit's
own view - a control, a box, a scroller, a map, a page - steps as its own kind
does, or not at all.

A picture is the other way round: the view StateUI draws around the image view
is the one element VoiceOver meets, an image named by the author's words or
else the icon's own, and the image view inside, with its cell, is never one.
Everything said of the picture - its words, being left out, its steps - then
reaches the one element; an image view met beside it would name the icon a
second time, or name a picture the author left out.

## Contents left out of a reader's way

A view left out with what it holds (`.hiddenWithContents`) shows assistive
technology nothing, and brought back shows what it holds again. AppKit has no
one switch for that, and its setter has no way back:
`setAccessibilityChildren([])` leaves a view's children out, but setting it
back to `nil` does not bring back the children AppKit counts from the
subviews - the view answers none from then on, so a header part shown again,
or a button whose cell is its element, is met by nobody.

The host therefore never calls that setter. A view that holds others - every
class standing on `AppKitPanelView`, a scroll view, a collection, a field or a
switch wrapping its control, a map, a web view, a split's pane leaving it -
answers its children itself: it overrides `accessibilityChildren()` with
`AppKitHiddenContents.children(of:)`, the subclassing AppKit offers beside its
setters, and says so by `AppKitHidingContents`. `AppKitHiddenContents` holds
which views leave their contents out and posts a layout change when one does
or stops.

A control AppKit presents through its cell - a button, a check box, a slider,
a stepper, a picker of dates or segments, a search field, a color well - is
left out by its cell being no element, as `.hidden` leaves it, and takes no
override: its getter goes down AppKit's legacy road and asks the same view
again, which an override answering through `super` turns into a recursion
without end once the cell is no element. Nor is a list set on it: assistive
technology meets a control and its cell as one element, whose children are
the list set on the control, so a list holding the cell nests the control in
itself, and the cell's parts set there stand still as the cell changes.

A cell left out takes what it presents with it only where it presents nothing
of its own - a button's, a check box's, a toggle button's, a color well's. A
slider's value indicator, a stepper's two arrows, the stepper a date's or a
time's picker shows, a segmented picker's segments and a search field's
buttons hang from the cell and are lifted to the control as the cell leaves.
Such a control stands in `AppKitControlHolder`, a plain view of the host's
holding it alone: the holder answers its children itself, and measures,
stands on its words' line and places the control as the control would
standing bare. What the host reads of the control or does with it, it reaches
through the holder (`standingControl`); for a press the holder is the
control. The page's search on its bar stands bare in its toolbar item: it
wears no presence. `AppKitControlHolderTests` holds which controls stand
bare, and a control joins either list only after a walk out of process
(`axtree`): a walk in process meets nothing a cell keeps. A view an
application registers says nothing of itself: what it holds stays met.

`AppKitAccessibilityTests.testEveryElementsViewIsMetAsItsPresenceSays` walks
every element's view, and every layout holding a button, from a shown window
in each presence and between them - a window never shown answers some of its
views' children as none, a date picker's parent among them.

## A stated size

A size the tree states for a view - its width, height and bounds - is what
StateUI's layouts measure and place it by; the view also carries it as a
constraint, for a measurement of AppKit's own to read. That constraint stands
just short of required: a layout of StateUI's places the view by its frame,
whose constraints stand over it until the first layout gives that frame,
and two required answers to one width are a conflict AppKit reports.

## A layout's own box

A stack, a grid or a ZStack paints its own box. A plain color on a plain
rectangle is its layer's background color: the view draws nothing and keeps
no backing store, which is what almost every layout is. An outline, a
rounded or oval shape, or a gradient makes the view draw instead - the
background on the shape, the outline inside the bounds, half its width either
side of the shape's edge, in a color alone (AppKit's brush strokes no
gradient). With `clipsContent` the layer cuts what the layout holds: to its
bounds, its rounded corners, or an oval mask; without it nothing is cut.

A blur or glass background is a view of its own under what the layout
holds - an `NSGlassEffectView` in the glass's tint, or an
`NSVisualEffectView` within the window of the role whose translucency stands
in that thickness (`fullScreenUI`, `popover`, `menu`,
`underWindowBackground`, measured, and `windowBackground` for the thickest) -
cut to the box's shape and edged with its outline on its own layer, as the
layout's own drawing lies under it. A blur's tint lies over it in a view of
its own (`AppKitBoxWash`), the material's top view, hidden while it paints
nothing. Laying out the children keeps the surface beneath them. Glass that
answers the user takes the press, which rises to the layout; any other
surface takes none. A window's blur carries the same wash for its tint.
The trap: macOS draws an inactive window's glass without its tint, but never
what the glass holds. So glass wears its tint while its window stands key or
main in the application in front, and in its content (the wash) otherwise,
following the window's and the application's notices.

A scroller's box is its layer's alone: a color behind what it shows, a
color's outline on a rectangle or a rounded one, and the cut of what it shows
to its shape, always. AppKit repaints a scroller's layer as it displays it and
clears its color and outline, so the scroller puts them back each time it
updates its layer. An oval scroller's outline is a shape layer over what it
shows: under the oval's mask a layer's border would show only as slivers.

## A page's background

A page's view, or a popover's, paints its background as a layout's plain box
does: a color is its layer's background color, with no backing store; a
gradient makes the view draw it across its whole bounds, its layer clear, so
what stands under it shows through a stop that lets it. A blur or glass shows
its color (`HostMaterial.painted`).

## The same box again

A layout takes its box - background, outline, shape, cut - each time the
host applies its values, which a run placing it does every frame; the same
box again changes nothing and marks nothing for display
(`AppKitBox.apply`): cut and displayed again on every frame of a run,
it would be work for nothing.

## A split pane in motion

The split lays out its children at their destination sizes. Each native
scroll view travels to its own frame. During that motion the document
covers both the child's extent and the current viewport. Recompute that
size whenever the viewport resizes. Keeping the starting width through
a shrink would let a child that fits scroll past its assigned edge.
Clear any residual clip offset on each axis that fits. The other axis
can still be scrollable and keeps the user's position.

## A divider's focus

A press or a drag on a divider leaves the keyboard where it stands, as AppKit's
own split view does: the divider takes no first responder from the hand. The
window makes the view under a press its first responder before the view hears
it, wherever that view accepts one, so the divider refuses it while a mouse
press is the event at hand (`NSApp.currentEvent`) and still hears the press.
The keyboard reaches it as it reaches any view that accepts it, and the divider
then wears the system's focus ring (`focusRingMaskBounds`,
`drawFocusRingMask`) round its line - two points across - rather than round
the wider reach the hand is given.

## A box that stops drawing

A view whose `wantsUpdateLayer` answers otherwise as its values change - a
layout's box that loses its shape or outline, a page that loses its gradient -
keeps the picture `draw(_:)` left in its layer: AppKit does not empty a backing
store it no longer uses, and that picture stands over the layer's color. A tab
left for another kept the capsule its shown style drew. `updateLayer()` empties
`layer.contents` before it paints the color, so a view that stops drawing shows
only what it now says.

## A figure made of a material

A shape whose fill is a blur or glass (`HostMaterial`) stands AppKit's own
view of it - an `NSVisualEffectView` in the blur's role, its tint washed over
it, or an `NSGlassEffectView` - lowest in the shape's view, its layer cut by a
`CAShapeLayer` mask holding the figure's path; the mask's path is flipped for a
surface that is not flipped, as an effect view is not. The shape's own drawing
lies under its subviews, so it paints nothing then, and its outline -
dashes, caps and joins as ever - is drawn by `AppKitShapeOutline`, a view over
the surface that takes no click. A fill of a color or a gradient is drawn as
it always was, with no surface.

## A sidebar's material

A sidebar view's sidebar is AppKit's own sidebar item, on the system's sidebar
material. The material its sidebar view says for it beside the detail
(`sidebarBackground`) stands in its pane as a layout's box does - a color on
the pane's layer, a blur or glass a view of its own under the page - over
the system's. A Mac sidebar never slides over the detail: a window too narrow
for both hides it, so the overlay material is never shown.

Each pane of a sidebar view is a room, as the window is: the window's title bar
and toolbar stand over the top of both - the sidebar spans the title bar -
and its column's content stands clear of them, or under them on the edges
its visible page's own layout ignores, by the host layer's rule
(`AppKitPaneView.childRoom`, `SafeAreaArithmetic.room`), its scroller keeping
clear what it reaches under. The window lays the panes again as a column's
page changes - pushed, popped, its edges said anew. A pane takes the width
the split gives it: its content's natural width is no floor under the
divider. A pane resisting compression at its content's natural width - wider
than the detail rests in a narrow window - held the divider there through an
opening and jumped at its end; its horizontal compression resistance stands
below the split's holding priorities.

The window's sidebar button folds the sidebar away and opens it in AppKit's
own animation (`AppKitSidebarSplit.toggleSidebar`), by its animator in a
group of its own: the system's toggle inside such a group ends nothing it is
told of. As it sets out, the detail's visible page lays its content out once
in the width it will have once the fold rests - the split's as it stands,
less what the sidebar's column took as it last stood so (`DetailRoom`) - to
bind its texts there, while
every box follows the divider; each layout of the pane says how far the fold
has come ([a sidebar sliding](../../host/motion.md#a-sidebar-sliding)); as
the group completes, the words are let go.

## A view kept as it leaves

A stack, a grid and a ZStack keep a child that left
(`AppKitElement.keepsExits`): the tree hands them two lists as it arranges
([a view kept as it leaves](../../host/tree.md#a-view-kept-as-it-leaves)),
and they take them apart (`setItems(_:presenting:)`):

```text
  items      the active children: measured and placed
  subviews   the active and the leaving, in the order the tree presents them
```

A leaving view is no item's, so no layout pass places it: it stands at its
last frame while its opacity, its move and its scale travel to its exit's
effect, and the rows around it close over its place under the layout's own
motion. Found leaving, it is made deaf to input - a press reaches what
stands behind it - and taken out of what assistive technology meets. As its
exit ends the tree arranges its holder again, and the view is a subview no
more. A layout orders its items' views and the leaving ones together
([drawing order](../../host/layout.md#drawing-order)): a leaving view after
the one it stood after, the layout told the mounts of those it keeps.

The trap is one list for both. A view that stays a layout item is measured
and placed after its element stopped being the application's: its row would
keep its room until the exit ended, and the stack would jump as it did.

## A child turned in place

A ZStack whose run turns its drawing order - two cards swapping ranks as a
custom layout's run passes halfway between them - sets its `subviews` in the
new order (`DrawingOrderArithmetic`), which moves each child it keeps
without taking it out. A child taken out and added again leaves the window
for a moment, and AppKit cancels a gesture under way on it: a pointer drag of
the scroller lying over the cards would end at the first swap, and the run go
back to the target it left. A stack and a grid set theirs the same way while a
shared entry carries a child in front, and back in the tree's order as it
lands.

## Scroll bars

A ScrollView and an ItemsView lay their scroll bars over what they show,
whatever the Mac is set to show. StateUI gives what they hold their whole
width - a list's item as wide as the list - and a bar standing beside it
takes 17 points of that: a Mac with a mouse and no trackpad shows its bars
always, beside the content, and a hosted CI runner is such a Mac. The style
is set before the scroll view first lays out; set later, its clip keeps the
narrower width until it lays out again. To see the runner's bars on a
desktop, run the suite after `defaults write com.apple.dt.xctest.tool
AppleShowScrollBars Always`, and delete that key afterwards.

## A long text

AppKit draws a layer-backed view only where it is visible, so a scroller
uncovering a label a few points at a time draws it strip by strip - and an
`NSTextField` label lays its whole text out again for every strip, each frame
of the first pass and every time the label draws again (a theme turned, the
window resized). A label that wraps and shows every line therefore draws
from a layout of its words it keeps in TextKit (`NSLayoutManager`), laid out
again only when its words or its width change, drawing only the lines the
strip shows; its lines stand where the cell's do, 2 points in from each
side. A truncated label draws as its cell does, and so does one held to some
lines, its last line ending with an ellipsis (`truncatesLastVisibleLine`).

Such a text is measured a paragraph at a time (`AppKitTextView.wordsSize`): asked
for the whole, the cell lays out all that is left of it again for every line, so
eight hundred lines took seconds and the page showing them stood still. The
paragraphs' heights add up to the whole's, to the point.

## A view under a transform

AppKit measures what of a view is visible - its `visibleRect`, which bounds
what a layer-backed view draws - from the frames of the view and its
ancestors, without their layers' transforms. A view standing past the edge of
what clips it, turned or scaled back inside it - a card of a fan at the side
of a deck - would be drawn only where its unturned frame shows, cut along a
straight line across the card. Every view that draws takes the whole of its
bounds for visible where it or an ancestor stands under a transform
(`drawnRect(visible:)`); one standing straight keeps what AppKit measures, so
a scroller uncovering a long label still draws it strip by strip (A long
text).

## A drawn picture

A picture that is a file's drawing - an SVG's, a PDF's - stands in the
image view as pixels of the size it is shown at (`AppKitImageView`), by
the host layer's rules (`PictureArithmetic.vectorPixels`, `PictureRasters`):
made again only as they cross a step of their pixels, so a size in motion does not draw it
every frame. They are made away from the main thread, the picture
standing as it is meanwhile; the work holds the drawing and never the view,
so a view the tree drops while its drawing is still being made goes with
the tree, and the pixels come to nobody. Pixels, icons and pictures drawn
by code stand as they are given. The trap: AppKit draws an image view again
whenever a transform above it moves - a photo turning as a throw slows, a
card of a ring - and its drawing view, a private part of the control,
draws a drawing anew from its source each time: a light table's turned
photos spent 300 ms of every 500 in CoreSVG and the throw stuttered.
Pixels made on the main thread for every size made a pinch stutter
instead.

## A button's icon beside its words

A button keeps its icon beside its words, the two together in the middle
(`imageHugsTitle`), however wide the layout stands it. Left to its default,
AppKit puts the icon at the button's edge and the words alone in the middle,
so a wide button's icon stands far from its words.

An explicit `iconSpacing` replaces the native gap. `AppKitButtonCell`
measures the two native rectangles, adjusts the intrinsic size on their
shared axis, and moves each rectangle by half the difference. Their center
stays fixed. A picture alone keeps at least one line of height even when
the symbol is only a few points tall. The glyph retains its proportions.

## A button's padding

A button's padding is room on its size - the cell's own measurement and the
padding round it - and room inside it: the cell stands its words and its
picture within it (`AppKitButtonCell`). A button drawing a box of its own -
a fill, an outline - takes no bezel, and AppKit would otherwise scale a
picture alone up to the whole button, whatever room the tree kept. A button
in AppKit's own bezel placed taller than the push button stands in the
flexible push button's, which is as tall as it is placed: the push button's
keeps one height - words in a larger font widen it, never heighten it, a
toggle's button too - and a square button of a picture would stand as a short
wide one.

## A button's content

A button holding content is made for it: one single-child layout
(`AppKitSingleChildView`) stands inside the button in place of its words and
picture, inside the tree's padding and - while the button stands in AppKit's
bezel - the room a push button keeps round its words (`bezelRoom`, read off a
push button), clear of its menu's arrow; a button drawing a box of its own
takes no bezel, so a flat row's content reaches its padding. The button is as large as its content and that room ask and, where the
layout offers less width than it asks, as tall as its content takes at that
width. Its title is empty - the host layer names it by its words - and the
bezel, the box, the focus ring and the press are the button's own. AppKit's
hit test answers the deepest view, so the button answers for its content
itself (`hitTest`): the content is deaf to the hand by the tree's value, which
alone would hand the press to the layout holding it. The tree's padding
stands in the button's own measuring, not in the constraints a button of
words takes from its cell's size: content comes after the values. A button
whose click opens its menu stands its mark after the content's layout, in the
room the content keeps clear - where a button of words stands it after its
words - and a split's arrow part stands beside the content, the hand on it
the arrow's own.

## A button's wrapped caption

A caption that wraps stands as many lines tall as its words take at the width
the layout offers. AppKit measures a button by its one line, so a caption that
wraps and is wider than the offer is measured at it in the flexible push
button's cell, its padding and its menu's arrow kept
(`AppKitWidthConstrainedMeasuring`); placed taller, the button stands in that
bezel ([a button's padding](#a-buttons-padding)). The push button's own bezel
holds one line.

## A button's role

A role draws where the tree draws nothing of its own ([a button's
role](../../host/layout.md#a-buttons-role)): the main action's bezel in the
accent - with Return its key, AppKit's own default button - and a destructive
one's words the system's red, as macOS's alerts mark one; AppKit also marks
it for the system (`hasDestructiveAction`), which draws nothing on a button
standing alone.

## A button's menu

AppKit's own menu buttons - the pull-down button and the combo button - take
no box and no color of their words, so a button holding a menu is the host's
own AppKit button, which wears what the tree says, and its menu an `NSMenu`
opened under it, at least as wide, as a pull-down opens its:

- where its click opens the menu, it opens as the button is pressed, the
  button pressed while it is open, and an arrow pointing down stands just
  after the words; the button is a menu button to assistive technology;
- a split button's arrow is a part of its own at its trailing edge, the whole
  height, set off by a line, opening the menu as it is pressed - enabled as its
  button is, and the menu opening for no part of a disabled button, however
  pressed;
- a long-press button - a bar's at a page's foot - is let go before half a
  second for its click, and held past it opens its menu, the press going on into
  it - AppKit's own event tracking reads the press, with no timer.

A button holding a context menu - a plain one or a split one - offers it as any
view does, as its `menu` for the other mouse button, and a press held past the
same half second opens it too, let go before it the button's click
(`ButtonMenu.opensContextMenuHeld`, asked as the press comes).

The button keeps room at its trailing edge for the arrow: its own size grows
by it, and its cell sets its words and picture in the rest, its bezel the whole
button's. VoiceOver meets a split button as one button, its arrow an action of
its own beside the author's - named by the platform's word for more
(`ButtonMenu.arrowWords`), opening the split's menu, none while the button is
disabled, heard by no handler. AppKit's own split button (`NSComboButton`) is
met as two segments of a cell of its own, which a button's cell cannot hold,
and the button's view handing VoiceOver its arrow beside its cell nests the
button in itself, as AppKit's server reads a cell's children through its view.
Assistive technology asking the button for a menu opens its context menu where
a held press opens one, as the other mouse button does, else the menu it holds,
however it opens; AppKit's own answer is never asked of a button holding a
menu, as it pops a view's menu up late.

## A link

AppKit has no link control of its own. A link is the button in a link's form
(`AppKitButtonView.kind`, made so from the first): AppKit's `NSButton` with
no bezel, its words in the system's link color - or the tree's - and
underlined, the pointing hand over it, and its role to assistive technology
a link, said on its cell where a button's accessibility is, so a role the
tree gives stands over it. Everything else is the button's - its font, its
picture, its box, its press. A button's box painting nothing hands the bezel
back to the platform; a link's leaves it bare (`AppKitButtonBox.bare`), so a
link given a fill and then none is a link still. Its click is the button's;
the host layer opens the address (`host/runtime.md#a-link-chosen`).

## A bar of tabs

A window's row of tabs and a picker of the kind `.tabBar` are one control: an
`NSSegmentedControl` dressed as tabs (`dressAsTabs`) - one selected, a capsule
among tabs that share the width - each its picture as a glyph beside its
words. AppKit draws no bar of tabs over content: the control alone is as clear
as the toolbar's glass it was made for, and rows scrolling under it read through
its words. So a picker's stands on the system's glass (`NSGlassEffectView`),
four points out from it (`AppKitControlHolder`), as tall as its large size and
round at its ends.

A radio button's own picture is its circle, so an option's stands among its
words, an attachment in the middle of the capitals. A pop-up button draws the
selected row; which of the two it draws is the button's image position, written
again with each selection, for a value with no picture shows its words where the
others show pictures alone.

## A color picker

A color picker is AppKit's `NSColorWell` in its default style: a click opens
the system's color panel, which hands each color the user picks to the well,
and the well's action reports it as the host layer reports a color
(`host/runtime.md#a-color-chosen`). The well's `supportsAlpha` is
`choosesOpacity`, so the panel shows its opacity slider only where the
picker chooses opacity. A color the program writes changes the well and
sends no action.

## A switch's words

A check box's words are its button's title, beside its box, as AppKit draws
one; a toggle's button is an `NSButton` that pushes on and off, its words its
title, its picture its image - the one of the state it stands in, set again as
the click turns it (`ToggleFace`) - its tint its bezel's color while it is on. `NSSwitch` has no title, so a switch with words is a view of two: the
words from its start and the switch at its end, mirrored right to left, the
way System Settings sets a switch in a row. The words belong to the switch: a
click on them turns it, and assistive technology meets the switch alone,
named by the element's label or else by its words, the label beside it left
out (`AppKitAccessibilityPresenting`). Words wider than their room stand on more
lines, beside a switch and beside a box alike, measured at the width offered.

## A field's placeholder

A text field's, a search field's and an editor's placeholder stands where the
field's own words would: across the field as `horizontalTextAlignment` says,
a plain placeholder in the field's font. A placeholder in a color of its own
is attributed text, which takes no alignment from its field as a plain one
does, so it carries the field's alignment itself. An editor's placeholder is
a label over the text view, in the editor's font, as wide as the text view's
room, so the alignment has room to move it.

## What typing is given

A field's traits ([what typing is given](../../host/runtime.md#what-typing-is-given))
reach the text view a user types in: continuous spell checking, automatic
spelling correction and text replacement, text completion and inline
prediction, each on or off. Capitals are the text checking's own: macOS puts
the first letter of a sentence in capitals as the user's setting says, and a
field overrides that setting in the options the checking asks its delegate
for - a field, a search and an editor are their text view's delegate. Plain
words keep their letters as typed whatever the setting; text starts its
sentences in capitals; the default leaves the setting alone. A Mac has no
keyboard on the screen, so a purpose picks no keys - the register records it.

## A web view

A WebView is WebKit's own web view, the one Apple's hosts share
([the web view on Apple's platforms](../apple/web.md#a-web-view)).

## A text role

Words in a text role stand in AppKit's font for it
(`NSFont.preferredFont(forTextStyle:)`): `.display` the large title, `.title`
the first title, `.subtitle` the second, `.headline`, `.body` and `.caption`
the first caption. The role's size and weight stand under the tree's
(`TextLook.standing`), and the font is made again at the size and weight that
stand - the system font, or the named family with that weight in its
descriptor; italic is AppKit's italic trait, and digits of one width the
number-spacing feature in its descriptor (`kMonospacedNumbersSelector`). A weight is AppKit's
`NSFont.Weight`, and a font's weight reads back from its descriptor's traits.
A Mac gives an application no text size of the user's to follow.

## The language of the words

AppKit gives a view no language of its own: VoiceOver reads it in the
system's language. A text's words carry one - `.accessibilityLanguage` over
the whole string, which VoiceOver speaks them in - so a text holds the
language its branch is written in on its words (`AppKitTextView.language`),
and a window's language reaches the texts under it. Every other element says
none (`.notPlanned`); a text and a window are `.partial`.
