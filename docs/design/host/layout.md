# Layout in the runtime

StateUI owns its layouts' semantics: where a child of a stack, a grid, a
ZStack or a page goes is StateUI's arithmetic, the same on every native host,
where a toolkit only measures its own views and moves them; the Web host
writes the same semantics as each element's CSS, and the browser places it
([Web layout](../platforms/web/layout.md)). [The
runtime](runtime.md) draws where layout sits in a frame; [motion](motion.md)
says how a child travels to the place this arithmetic gives it.

## The layout arithmetic

```text
  MountedElement.layoutValues      margin, alignments, stated sizes,
          |                        grid cell, area
          v
  LayoutChild                      the toolkit's child: those values, whether
          |                        it shows, and its size for an offered width
          v
  StackArithmetic   GridArithmetic   ZStackArithmetic   SingleChildArithmetic
          |                        pure: the same children in, the same
          v                        rectangles out
  [Rect?]  one per child, nil for a hidden one
          |
          v
  the toolkit's layout view        stands each child there, or on its way
                                   there through TravelingLayouts
```

A layout's values are read off the element once, by the host layer
(`MountedElement.layoutValues`), so every host
reads the same margin, alignment and stated size. An element saying no
horizontal alignment fills its slot across, but a link, which stands at its
words' size at the slot's start - read and clicked on its words, as every
platform's own link is. The toolkit supplies only
what it alone knows: whether the child is shown, and how big its view is for a
width it is offered - a text wraps, an image keeps its ratio. The arithmetic
is pure, so a host calls it from its own layout pass - `layout()` on AppKit, a
`ViewGroup`'s layout on Android - and a test calls it with plain values.

## Finite distances

A distance is finite and may be negative. A padding or margin component
that is not a number or is infinite contributes zero (`GeometryArithmetic`).
The mounted element applies this rule when a host reads a described value
or one carried by a plain channel, so typed registrations and layout
arithmetic see the same sides. A channel's complete lanes are already
validated by the core: a nonfinite image is refused, leaving the described
fallback and no destination. The state itself keeps its authored value.
Finite values have no toolkit's pixel limit in this layer.
An adapter checks the range of its own coordinate and size representation
when it converts these distances to native units. The 32-bit whole pixels
most toolkits take come from one rule, `GeometryArithmetic.pixels`: the
distance at the density, rounded as the adapter asks, or nothing where
`Int32` cannot hold the result; the adapter decides what nothing stands as
in its own representation.

## A length below nothing

A width or a height below nothing - and a least or a most - asks for the view
to be measured, as one not said does: a toolkit takes no negative size. That
is what the author says, never what a way passes through: a spring whose
damping is under 1 goes past its end, so a length on its way to nothing is a
little below it for a while. Read as unsaid, a view closing to no width would
stand at its words' own width until the spring came back, and a most would be
no bound at all. So where the shown length is below nothing the layout asks
where it is going (`MountedElement.stated`): to a length, it is nothing; below
nothing itself, the view is measured. Alike for a described change, a bound
state and an engine's.

## One axis of a slot

Along each axis a child has a slot: the room its layout offers it, less its
margin. A size the child states wins over every alignment and is held by its
own least and most size and by the slot. Without one, a filling child takes
the slot and any other takes its natural size, never more than the slot.
Where the least size is larger than the most, the least wins, so
contradictory bounds cannot leave a child with no answer. A child placed at
its start sits at the slot's start; at its end, at the end; centered, or
filling but stopped short by a stated or a most size, in the middle.

The layout owns the margin both ways: it takes the margin out of the width it
offers a child and adds it to the size the child answers, and a toolkit's
child measures its own view alone. A margin taken out twice narrows the
offer - words wrap where they had room, and on WinUI a label measured at two
widths in one pass keeps the pass from settling.

## A layout that does not settle

A host whose toolkit gives up laying a window out - its layout measured and
placed again at every pass - says so once, as a complaint
(`LayoutComplaint.didNotSettle`), and the application goes on, the pass ended
where it stood. On Windows such a layout is WinUI's layout cycle, which ends
the process unless it is handled ([a layout that does not
settle](../platforms/winui/layout.md#a-layout-that-does-not-settle)). A
layout that never settles is a defect of the host's to find and mend; the
complaint keeps the application standing until it is.

## Measured once

A view keeps the sizes it measured, by the width and height its parent offered, until
something that can change them happens: its own content, its arrangement, or a
change beneath it. A parent offers a child one or two widths in a pass - its
natural width and the width it then lays it out in - so four kept answers
cover a pass and the next. The host forgets them upward from the change,
every layout to the root - on AppKit to the nearest room - and an
ItemsView's entry stops at its cell, which measures it again
(`MountedElement.measuredUpward`); nothing beside
the change is measured again. A view come, gone or made anew in its place is
the host layer's to tell (`MountedElement.heldTurned`): the layout holding it
has no property changed, and the ones around it would keep the size it had - an
inset whose heading lost a row kept its depth. A list's rows and an
arrangement's pages turn no size of theirs, and a word said on a layout alone
measures nothing. Which change is which is one list on every
native host (`MountedElement.arrangedProperties`,
`unmeasuredProperties`): a property a parent reads into its child's place
arranges the parent again, and one that is only drawn - an opacity, a color,
a transform, a toggle's position, what assistive technology meets - measures
nothing. A toggle whose label reads its state is handed the other words or the
other picture beside the turn, and those measure.

## The user's text size

The user's text size changed while a page stands - Dynamic Type on iOS -
every view's words stand at another size, and a size a layout kept was
measured at the old one. The host tells the tree once,
after the toolkit's views have taken the new size - each is told in the same
pass as the host, in an order the toolkit chooses, and a size measured before
a view took it would be kept again (`HostRuntime.textSizeChanged`, a task
later; `MountedTree.textSizeChanged`): each layout's program forgets the sizes it
was answered and measures its views again - a program choosing a variant by
its views' sizes chooses again - and every view still in the tree forgets
what it and the layouts around it measured, as a change beneath them does. A
list's entry is its cell's to measure: the cell forgets what the entry's own
view measured with its own. The trap is a toolkit that draws its words at the new size by
itself: the words look right while every kept size is the old one - a
variant too wide stands cut to its old height, a paragraph overlaps the next.

## Words in a wider room

Words measured with no width offered stand on their natural lines, and in
any room at least that wide they stand the same: no line breaks earlier. So
a label's kept answers hold its natural size for every wider width
(`MeasurementCache(holdsWhenWider:)`, `MeasurementCache.holds`), and only a
narrower room asks its toolkit again. A host whose toolkit lays words out on
whole pixels asks nothing more of words offered their own width, which the
toolkit could break onto a second line there ([WinUI's words, measured every
pass](../platforms/winui/layout.md#measured-every-pass)). A page whose width changes every frame - a sidebar sliding
beside it - measures its words once, not once a frame at each new width:
measuring large words is the costliest call a toolkit makes, and a frame that
makes it at every width stalls. A view that is not words keeps one answer a
width.

## Words across their room

Words aligned to a line's start or end stand at the edge the layout direction
reads (`TextAlignment.side(in:)`): the start is the left left to right and
the right right to left, the end the other way, the middle either way - the
same on every host, so no host leaves the start to its toolkit's guess from
the words themselves. A canvas's words stand in the canvas's own coordinates
instead ([text in a box](../types/drawing.md#text-in-a-box)).

## A child measured

A layout measures a child the same way on every host: at its stated width,
within its bounds and the width offered - the width the layout places it at,
so its words wrap to it - else at the smaller of the width offered and its
most width, held within its bounds as its place is, so a least width past its
most one, or past the room, wins its measure as it wins its place; and its
size is its stated width and height before what it measured, each within its
bounds (`LayoutValues.offer`, `sized`). A host
measures its native view at that width and nothing more.

The trap is a child measured at one width and placed at another: a stated
width wider than its room - a `GeometryReader`'s width a frame late as a
window is resized - wraps its words for the stated width while it stands
in the room. Most toolkits show the words cut; WinUI, which measures until
its layout settles, finds the words' size changing at every pass and ends
the application (`0xc000027b`, a layout cycle).

## Stacks

A stack sets its shown children one after another with its spacing between
them, inside its padding. Along its axis each child takes its natural size;
across, its slot's rule. A vertical stack offers each child its own width, so
wrapped text is measured at the width it will have; a horizontal stack offers
none, because the width is what the children decide. A hidden child takes no
room and no spacing.

## A row short of room

A row with less room than its shown children, their margins and the spacing
need takes it from its words: a label (`LaidOutWords.bare`) that states no
width of its own (`LayoutValues.yieldsInARow`) shares what the others leave
with the other labels, in proportion to their natural widths and within
their bounds - once every spacer stands at its least; every other child keeps
its natural width (`StackArithmetic.rowWidths`). A label narrowed is measured again
at its width, so its words wrap to it, and a row measured for a width works
its labels out at the widths it would place them at: it is as tall as they
stand there, and its natural width is still its words on one line, as a
grid's is - no label is measured at one width and placed at another, which
WinUI would measure until it gave up. Every host runs the arithmetic but the
Web, which hands its rows to the browser: a label there is a flex item that
shrinks by its natural width down to nothing (`flex: 0 1 auto`, `min-width:
0`), the same share.

## A row that wraps

A row that `wraps` goes on onto a further line where its room ends
(`StackArithmetic.Lines.wrapped`). Its shown children are taken in order,
each line as many as its content's width takes at their natural widths with
their margins and the spacing between them, and at least one, so a child wider
than the room stands alone on its line; a growing child counts the length it
asks ([a spacer](#a-spacer), `StackArithmetic.broken`). Each line is then one row in a room of its own
across the content, as tall as its children stand there: everything a row
does - words giving up width where a lone child is wider than its line, a
space taking what its line leaves, children resting on a first baseline -
it does line by line, with the same arithmetic. The lines stand from the
top, `lineSpacing` apart, and the row is as wide as its widest line; offered
no width, it stands on one line. A line shorter than the row stands where
`lineAlignment` says - its start, its middle or its end, the room it leaves
on the other side or split - unless a growing child fills it. Right to left,
each line fills from the right, and its start is the right. Both orientations use
the current item spacing between lines until an explicit line spacing overrides
it. Zero is a valid override. The Web hands
the row to the browser's flexbox, which breaks its lines the same way
([web layout](../platforms/web/layout.md#a-row-that-wraps)).

## A stack in its own room

A stack no parent stretches is given the length it measured, and hears it back
through a toolkit: in a phone's whole pixels over its density, or in 32-bit
numbers. The sum of its children's lengths and that length differ in their last
digit - at three pixels a point for one row in five - so a stack takes its room
for full only past a thousandth of a point (`GeometryArithmetic.exceeds`), for a
line that breaks, a column that ends and a row whose words yield alike. Compared
exactly, a row breaks onto a second line its parent kept no room for, and stands
over what comes under it.

## A column that wraps

A vertical stack with wrapping enabled packs its children into columns when
the parent offers a finite height. Without a height limit it measures as one
column. A vertical scroller gives its document unbounded height. A viewport,
a grid cell, and a child's own height can supply a finite limit.

Each child is measured at its physical width before packing. Its measured
height, margins and the spacing determine when the next column begins.
Each column takes the width of its widest child including margins. The
columns follow reading order, so the second stands to the left in a
right-to-left interface. A growing child is packed at the length it asks and
shares the space left in its own column. A line's alignment places its children along the vertical axis.

The sum of the column widths may exceed the offered width. Dividing that
width among the columns after packing would change where text wraps and
could change the number of columns on the next measure.

## A first baseline

A child aligned `.firstBaseline` down a row rests its first line of words on
one line with the row's other children aligned so: each answers how far below
its top that line rests at the width the row places it
(`LayoutChild.firstBaseline(offered:)`, a requirement, so every host's item
answers), a child with no words its foot; the line stands as low as the
lowest of them, margins included, and the row is as tall as what stands above
the line and below it beside its other children (`StackArithmetic`). A stack
answers its own as its first shown child with one does, where that child
stands (`StackArithmetic.firstBaseline`), so a column holding a label rests on
a row's line by that label. In a column, and in a grid, a ZStack or one child's
room, it reads as the near edge. Each host reads a child's own from its
toolkit: AppKit a control's `firstBaselineOffsetFromTop` (a label below its
padding), UIKit a text's font's rise below its padding, Android `getBaseline`
once measured, WinUI a text block's `BaselineOffset` below its border, GTK a
widget's natural baseline as `gtk_widget_measure` answers it; the Web lays a
row out as the browser's flexbox, `align-self: first baseline`.

## A spacer

A child that grows - a `Spacer` - takes the room the stack's shown children
leave along its axis. It asks its preferred length there
(`preferredWidth` in a row, `preferredHeight` in a column), held within its
least and most, none where it states none: a stack measured by its children
counts it, and a row that wraps breaks its lines at it
(`LayoutValues.askedLength(along:)`). Within a line the stack's length less
the other children's natural lengths, their margins and the spacing is the
spacers' room (`StackGrowth`):

- where it is at least what they ask, every spacer grows from its preferred
  length by one increment alike, each held within its least and most - a
  spacer at its most leaves the rest to the others, one below its least waits
  there until the increment reaches it, so spacers asking nothing share the
  room alike;
- where it is less, the spacers give back in proportion to their preferred
  lengths, each down to its least - before a row's words yield any of theirs
  ([a row short of room](#a-row-short-of-room)), which then stand the spacers
  at their least.

A spacer that states its length along the axis grows no more: it is a child of
that length like any other (`LayoutValues.grows(along:)`), and across its
stack, or outside any stack, its preferred length means nothing. The
arithmetic is the host layer's, so the room a spacer takes is the same on
every host. The Web hands its stacks to the browser, so there the same rule is
written as CSS: a spacer asking nothing is a flex item growing from nothing
(`flex: 1 1 0`), which the browser shares alike; one asking a length states it
as its size and gives way first
([a spacer's preferred length](../platforms/web/layout.md#a-spacers-preferred-length)),
the browser's numbers the arithmetic's. Each host stands a spacer in the view
its `ZStack` stands in, so what it is made of, its outline and its shape are
drawn as a surface's are.

## A surface

A surface is a region that holds nothing and takes the room it is offered: in a
ZStack, a grid's cell or a page the whole room, and across a stack its
breadth, as every child whose alignment fills. Along a stack it measures as no
room of its own and grows no more than any other child does, so it is as long
as it states, and none where it states nothing. Each host stands it in the
view its `ZStack` stands in and draws its background, its outline and its
shape there as a layout's box (`LayoutMembers.regionMembers`, a layout's box
without the cut, as nothing stands inside to cut), so a blur or glass is drawn
where the platform draws one; it takes no padding.

## A separator in a stack

A `Separator` is a view: the toolkit's own line, across its stack and as thick
as the toolkit draws one. A `Separator` among a menu's entries is another
node, `MenuSeparator`, one of the entries a menu draws itself
(`NodeType.viewlessTypes`), so it never gets a view
([builders](../views/builders.md#a-separator-among-a-menus-entries)).

Each host draws the line its toolkit offers: AppKit's separator box, a hairline
in UIKit's separator color, the Android theme's list divider, WinUI's divider
stroke, GTK's separator - turned to run down a row - and the document's rule
on the Web. A hairline is one pixel, a third of a point on a dense screen, so
a test reads its thickness unrounded.

## Resizable splits

`SplitView` places its children in reading order. The renderer matches the
children first, then places a semantic divider after each panel that has a
successor. A divider follows its preceding child's identity. The host resolves
its next visible neighbor at layout time. The patch order is also the logical
order for navigation and accessibility.

`SplitSizing` allocates the length left after padding and visible gaps. Fixed
slots reserve their length. Automatic slots use the panel's measured size.
Proportional slots share the rest by weight, redistributing room from shares
that reach a limit. An unbounded offer uses natural lengths. A pane that
cannot fit in a fixed slot scrolls locally (`SplitPanePlacement.overflows`),
and only a pane that scrolls cuts what it holds: a pane its child fits shows
what the child draws past its edge, as the split itself does where it does
not clip. The split scrolls when the slots themselves need more room. Each viewport belongs to the mounted pane through
resizing and axis changes. A pane the user scrolled keeps their position as
its aligned offset moves - a right-to-left pane narrowed by ten points moves
ten from where the user left it - on every host by one rule
(`SplitPanePlacement.offset(following:from:)`); the toolkit keeps the result
within its document.

A panel shut to nothing (`SplitPresentation.shuts`) - its share nought and no
least said - stands hidden in its place: a field in it lets the keyboard go,
so nothing is typed where nobody sees it, and takes it again once the panel is
open. A split with no room itself, for a moment, shuts none.

`SplitPresentation` owns one interaction across the hosts. A drag previews a
delta against the allocation at pointer down. Only adjacent panes exchange
length. Physical movement is converted to logical movement once, including
in a horizontal right-to-left layout. The native views follow the hand
directly. Release commits a single adjustment to the renderer, naming the
panes in the order they stood when it began (`SplitViewAdjustment`); one made
against panes standing otherwise now - another order, a pane between the
pair - records nothing. Once the commit's handler has run the host takes the
record the renderer answers with - at once where nothing is left to render,
else from the patch the render applies - so a refused commit puts the panes
back and an accepted one never steps back on its way. Cancellation
restores the committed allocation. The renderer remembers adjustments by pane
identity and axis. Programmatic placement uses the layout's regular motion.

### A split view's layout kept

What the renderer remembers is a `SplitViewLayout`, the one a split is lent or
its own (`SplitSizeRecord`): one road. A panel is named in it by its key - its
`.id`'s own text or whole number, or the raw value of the case it is, else its
place among the panels (`SplitPanelKey`) - never by a hash, which a process
seeds anew, so text another launch wrote names the same panels. The layout is
read for the panels standing now: a size whose panel is gone, or declared
otherwise along the split's axis, is not shown, and an axis's share left at
its end only while every panel it sized stands so. A resize with trailing
space records the full panel list when fixed or unchanged panels have no
adjustment of their own. An application can also set that share explicitly,
which applies it to the panels the application chooses. A render writes nothing
into the layout - a lent one is the application's state - so a size that fits
no panel now stays until the user's next completed resize of that axis, which
writes the axis anew and drops the other axis's sizes of panels no longer
standing; it is written as the user's (`WriteOrigin.user`). The split's
description reads the layout, so the split alone is its reader: a resize
rebuilds no body that only lends it.

The visible divider occupies the declared thickness. `SplitDividerInfo`
derives its wider hit area within the neighboring slots and the rectangle of
the native rule. A custom decoration is centered, clipped and hidden from
accessibility inside the same handle. A hand moving the handle leaves the
keyboard where it stands, as a platform's own split view does: no host and no
shared rule focuses a divider on a press or a drag, and Escape still puts the
panes back while the hand moves - `KeyPresses` sends it to the divider a hand
holds, wherever the keyboard stands. The keyboard reaches the handle as it
reaches any view, and the handle then exposes the allowed range and takes the
arrow keys, Home and End. Each custom drawing receives discrete changes in hover, focus,
drag and reveal, so animating its color does not require rebuilding
the panels.

### The standard looks

What draws inside a split view's dividers is chosen once, as
the differ lays them: the element's own drawing (`divider { }`), else its
standard look (`DividedElementContract.dividerLook`), else nothing - and a
divider with nothing drawn keeps the platform's own rule, on every host. A
look is StateUI composition over the same context a custom drawing reads, so
no host knows the looks:

```text
  look      at rest                          lit: hovered or dragged
  .line     the platform's rule (no drawing) a 2-point line in the accent
  .capsule  a quiet 3 x 24 capsule           the capsule in the accent
  .dots     three quiet 2-point dots         the dots in the accent
            (the capsule and the dots half as large again on a phone or a tablet)
```

Dots take a narrower divider of their own, 4 points where no thickness is
written (`DividedElementContract.defaultThickness`, read alike by the differ
and every host), instead of the usual 6. On a phone or
a tablet - the device's form factor, which every host reports before the
first render - a finger adjusts the divider, so the dots, the room between
them, their divider's room and the capsule stand half as large again, from
one factor (`DividedElementContract.lookScale`) the room and the drawing both
read; the lit line keeps its 2 points.

A capsule and the dots stand on every divider while the reveal holds - the
pointer moving over the element, a touch adjusting - and go transparent after
it; a drawing kept transparent keeps the platform's rule away. A drawing that
draws nothing is the rule's: a line at rest is the platform's, not a copy of
it in a guessed color.

## Grids

A grid resolves every width rule against the same inner width before
counting tracks. A finite proposal loses its horizontal padding, down to
zero. An unbounded proposal selects the base choices. Placement uses the
actual width, which can select a different arrangement than measurement.
Only the cell values change. The original children still measure their own
content and keep their identities. On the Web the browser sizes those cells
[between changes of the selected rules](../platforms/web/layout.md#a-layout-is-the-browsers).

A grid has as many rows and columns as it defines, or as its children reach,
whichever is more; an undefined track is a proportional track of one share.
A child's cell is its row and column, clamped into the grid, spanning its
spans - read once for measuring and placing alike (`GridArithmetic.cell`): a
row or a column before the first is the first, a span of none is one, and no
cell reaches past a thousand tracks, so a grid always holds a track for every
child and no index runs past its tracks; the core says such a cell once as it
is written.

## Tracks

A fixed track is its length. A child asks of the tracks it spans what they
lack: its size less theirs and the spacing between them. Taken from the
children spanning the fewest tracks, a child spanning no proportional track
shares its lack alike among its automatic tracks, so an automatic track
spanned alone is as large as its largest child. A proportional track divides
what the fixed and automatic tracks and the spacing leave, by its share;
measured with no room given, the proportional tracks share the least
remainder whose shares hold every child spanning one - its lack over the
shares it spans - so the grid placed at its natural size, or wider, holds
every child at the width it was measured for. A share of nothing still counts
as a sliver, so no division is by zero, and asks for no room. A track whose
length or share is a number that is none - NaN, infinite - stands as one the
grid does not define, one share: an infinite share left the others NaN.

The trap is a natural size taken track by track: two shares of 95 beside three
of 300 make a remainder of 395, which placement shares as 158 and 237, and the
words measured on one line at 300 stand wrapped at 237 - on WinUI a layout
cycle that ends the application. A child left out because it spans two tracks
is the same trap: two proportional columns holding only a button across both
measure as the spacing between them, the button's row is measured at that
width, its words a column of letters, and the row stands that tall however
wide the grid is placed.

The columns are settled first, and a row measures each of its children at
the resulting widths. When a finite height is offered to a grid with both
automatic and proportional rows, the initial column widths first give the
automatic rows their height. The resulting row offers then also reach
children whose natural width depends on their height, such as a wrapping
vertical stack. If the widths hold, that finishes the negotiation. When
the wider stack narrows a multiline header, its automatic row grows and
leaves less room below. The grid verifies the smaller budget against the
heights at those new column widths. When they still disagree, it bisects
between zero and that budget, keeping a measured fit whose proportional
rows receive at least the height their columns assumed. The range halves
until it is at most 1/64 logical unit. Text fits at the final physical
width during this calculation, before the native layout pass.

A grid measured for a width narrower
than its natural one shares that width among its columns as its placement
would, and its rows are measured at those widths; its natural width stays
its children's.

## Layers

A ZStack stands each shown child in its area and places it there as one child
stands in its room: by its alignments, margins and stated sizes. The area is
the room within the stack's padding, or the rectangle the child names - in
points from the room's top left, or in fractions of the room. The stack's
natural size is the room its neediest child needs at its natural size: a
rectangle in points to its far corner, a fraction as much as leaves the child
its natural size in its share, and anything else its size and margins.

## Custom layout

A custom layout takes no size from where its children stand: its views
stand where arithmetic of its room puts them, so a size taken from them, as
a ZStack takes its children's, would feed the very room the arithmetic is
worked out from - a scroller's content is the room plus how far the run
reaches. Its size is its padding and what its program says
(`MountedElement.programSize`): nothing, where the layout takes the room
its layout gives it, as a shape does; the size its `measure` answers, in the
width offered within the padding and the height the tree knows
([a known height](#a-known-height)), where it says one. Each host stands the
layout on its ZStack and measures it by
`ZStackArithmetic.size(of:padding:width:height:isCustomLayout:program:)`; on the Web
CSS's size containment says the layout has no size from its content, and
the program's size is written as the size a contained box has
(`contain-intrinsic-size`, [a size written on the view](#a-size-written-on-the-view)).

A layout worked out again may say another size. The host layer keeps the
width the program was last asked in and what it answered, and has the
toolkit measure the layout again only where a working-out, or a program
come since, answers otherwise (`measuredAgainWhereItsSizeMoved`).

## A known height

A custom layout's own measure is handed a height, and never the one its
toolkit's pass offers. Through the one call a host's view is measured by
come three things the view cannot tell apart:

```text
  a constraint        a stated height, the room of a ZStack stating its own
  a place handed back the layout's own answer, on Android; a row's line, everywhere
  a natural ask       WinUI asking one layout at one width with its height and
                      with none; GTK asking along each axis
```

A program answering by that height would say two sizes in one width, which
no toolkit's pass settles on. So the height is the tree's
(`MountedElement.knownContentHeight`): the element's stated height, or - a
ZStack's child naming no `area` - the ZStack's known height less the child's
margin and no more than the most the child takes, each less the element's
padding; nil everywhere a pass decides it - a column's share, a row's line,
a scroller's axis, a page's room, which the host layer does not hold.
`programSize` hands it beside the width the toolkit offers: one width has
one answer on every host by construction, and the Web hands the same height
with no read of the browser.

A source of it written - a height, a most height, a padding, a margin, an
area - by a render or on a frame has each program standing in that room,
through ZStacks, measured again where it now answers otherwise
(`knownHeightMoved`). The trap is widening what is known by what a pass
offers: a share in a column of stated height is known to the column's
arithmetic alone, and saying it means every arithmetic telling, with each
offer, whether the side is definite.

## A size written on the view

A native toolkit asks the layout its size in each width its pass offers.
The browser asks nothing: it takes the size written on the box, and lays
the box out by CSS. So the Web writes two answers as one size
(`MountedElement.writtenProgramSize`): the width the program says by itself,
asked with no width, and the height it says in the width the browser last
gave the box, within the padding - read off the frame the view reports
(`laidOutRoom`), which it does at the end of the call that changed the page
and whenever its size moves, before the page draws. An inset beginning a
chain writes the size the chain asks the same way
(`MountedElement.writtenInsetChainSize`), and again each time its holder works
the chain out, as tall as the chain asks in the room it works it out in -
a band or the content measured anew, or the browser resizing the holder,
changes it with no frame read; an inset beginning no chain any more lets its
size containment go. A size written anew has a layout program measuring the
inset measure it again, as a program's own written size does, and the views'
measurements forgotten - the text size turned - have the chain worked out
again, its holder's box the same. The browser measures the chain's views as every host's
layout child is measured: offered and sized by each view's stated sizes and
bounds.

```text
  the box stretched across a column       as tall as the program says in the column's width
  the box as wide as it is by itself      asked in its own natural width: its natural height
  the window made narrower, no patch      the frame reports the width; the height is written again
```

The width asked is always the browser's, never one this answer gave: the
width written stays the natural one, so writing a height moves no width and
the round ends at the second report. The host layer keeps the size written
and holds the program to the whole of it (`measuredAgainWhereItsSizeMoved`):
a layout answering another height in the same width - two fields one under
the other, the shorter grown - is written again though its natural size
stands. The trap is writing the width the fitted answer gave: a box sized by
its content would then take that width, be asked in it, and narrow again.

## A placing run

A layout program's answer for a ZStack's children - a placing run - stands
each child where the run says, no size below nothing, drawn at the run's opacity within
0 and 1, and draws them back to front by their z-index, the earlier first
among equals, the children it places none of after them in their order
(`DrawingOrderArithmetic`, `HostPlacements.place(of:in:)`, `drawnOpacity`).

## A layout program

An element whose patch names a layout program (`MountedElement.layoutProgram`,
[the core's note](../core/layout-program.md)) is told the room its toolkit
laid it out in, and reads its children's places from the program, the same
on every host:

- It says where it stands as an element whose frame is read does
  (`readsOwnFrame`), so every host reports it on the road it has, and
  `reportFrame` hands the width and the height to the program. A program
  that comes after the toolkit laid the element out is told the room that
  stands (`laidOutRoom`). The core's cycle and every report wait for a turn;
  only the program's places are asked inside the toolkit's layout pass,
  where the room is new ([placed in the pass](#placed-in-the-pass)).
- After each cycle the display's frame takes every slot the cycle stirred,
  finds its element (`MountedTree.mount(ofLayout:)`), asks its program
  ([asked in the host's frame](#asked-in-the-hosts-frame)) and presents its
  `area` only where the places changed (`takeProgramPlaces`) - a layout at
  rest costs a frame nothing.
- `placement` is what the element presents: where the element shows each
  child of the program's answer ([bodies](#bodies)), standing in the run's
  direction. A host draws it as a placing run.
- It tells the program how its children are measured once it runs it: a
  child by its place among the children as written, measured by its native
  half (`NativeElement.measured(width:height:)`), which every host answers
  from the layout item it measures the child by anywhere - its stated
  sizes and bounds in the answer. It tells it again where the tree changed
  what a child measures: other children, a child asking to be arranged
  again, a child sized anew on a frame - from that child up to the nearest
  element running a program (`measuredAgainForItsLayout`).

A hand over a mirrored layout is turned about the room laid out, not about
a frame some reader was told.

## Asked in the host's frame

The element asks its program where the children stand
(`MountedElement.askProgram`, `HostLayoutProgram.place`) with three things
of its own: the numbers its parameters stand at this frame, where its
motion set out, and the room its toolkit laid it out in.

```text
  samples  where the parameters' channel shows them; no channel: where they are written
  from     where the motion set out - kept while something moves the parameters
  room     the room laid out
```

It asks in two places of the display's frame. After the cycle, for every
slot the cycle stirred: the room, a new build, a state the arithmetic
follows, the parameters written. And after the frame's channels were
animated, for every layout whose parameters' state one of them moved
(`MountedTree.layouts(movedBy:)`): that frame of the way is no cycle of
the core, and the children stand where the sample the frame shows puts
them, not a frame behind. A layout placed by no parameters is asked at no
numbers, its change measured as any other's. A program that answers at none
of the host's, a layout whose parameters stand nowhere yet and one with no
room are read where they stand (`answered`).

Where the motion set out is kept on the element (`LayoutProgramRequest.from`,
`programSetOut`). While nothing moves the parameters - no hand holds one
of their numbers, and their channel shows them where they are going - it
is where they stand. While something does it stands, until an axis passes
one of the marks its program names (`HostLayoutAxis.passed`): then the
motion sets out from that mark, either way
([where a motion set out](../views/layout.md#where-a-motion-set-out)).

A change of the layout is measured as the element asks (`LayoutProgramRequest`).
It keeps what it last asked - the build, the samples, the place set out
from, the room - and each child's place by key. Handed a program of
another build or another layout, or another place the motion set out from, it first asks
where the last frame stood - those samples, that room:

```text
  a key answered elsewhere than it was   the change's: the place its way is measured to
  a key never answered                   the change's: it joins there
  a key answered as it was               not the change's
  no key the change's                    no change: the one before it stands
```

A change that moved a child has a number of its own (`LayoutProgramChange`),
which the presentation sets out once ([bodies](#bodies)). Then the frame's
own places are asked, so the arithmetic is asked last where the parameters
stand. The parameters moving and a new room are asked once and are no
change: the layout follows both at once. Only while a presentation change waits for its
numbers is it asked once more, for what that change moved ([a way waited for](#a-way-waited-for)).

The trap is measuring a change against where the children are shown. A
child on its way is shown between two places, so every frame would be a
change; the measure is place against place, and where a child is shown is
the body's alone.

## Placed in the pass

A program is asked in the display's frame, and a toolkit lays a layout out
before it: a layout a patch made, or one a patch gave another child, is laid
out once before the frame asks, and a layout a split's divider or a window's
edge widens is laid out in its new room before the frame. So its view stands
its children by the run the host layer gives it in the room of that pass
(`MountedElement.placementInRoom`):

```text
  the run shown places every child it holds,   that run
    asked in this room (within half a point)
  else, in a room of some size                 its program asked now, in that room
                                               (`MountedTree.takePlaces`): the room said, the
                                               places taken, a child on its way stepped in the
                                               display's frames
  kept as it leaves                            the places it last showed
```

Every child's first place - where its entry is decided - is then the
program's, and a layout widened under the hand keeps its children where the
program puts them in the room drawn, not a frame behind - a panel's bar
keeps to the divider dragged beside it. The host takes the run in that pass
without asking for another: it stands the children by it and draws them in
its order at once. What the pass runs is the program's arithmetic alone -
the application's placements and its views' measures, nothing written - and
the room said to the core, whose cycle waits for its turn; no report is made
there: a report renders, and a render inside the pass starts the pass over.

The traps are a room of nothing and a room read twice. A program shows no
place in a room of nothing, so the children stand as a stack stands them,
across the room, until the program is asked in a room of some size - and a
view made with the layout is no partner of a
[shared presentation](motion.md#a-shared-presentation). And the frame reads
the room from the element's frame where the pass reads its bounds: rounded
otherwise by a pixel, the two would ask in turn for ever, so a room within
half a point of the one the places were asked in is the same room
(`SharedPresentationsTests`, `testALayoutLaidOutInAnotherRoomPlacesForItInThatPass`).

## A view its toolkit sized anew

A view may come to measure otherwise with nothing the tree changed: a
picture arrives, and its toolkit sizes it by itself. A layout its toolkit
places hears of it in the toolkit's own pass; a layout a program places
would stand its views by the sizes they answered before. So an element
remembers what each view last answered its program - by the view's place,
in the room it was offered - and a host says when its toolkit laid the
layout's view out, or sized a view under it anew
(`MountedElement.viewsSizedAnew(in:)`): the nearest program from that
element up measures its views again in the display's next frame, where a
remembered view now answers another size.

```text
  every view answers as it did     nothing: no measure said, no arithmetic, no frame
  one answers another size         the measure is said again; the program is asked after the next cycle
  a layout that measured nothing   remembers nothing, and is never asked
```

The comparison is what lets a host say it from every pass. A program asked
again places its views, the toolkit lays the layout out for that, and the
host says so once more - where every view answers as it just did, and the
round ends. A native host says it at the end of the pass of the view a
custom layout stands on; the Web, whose browser runs no pass a host hears,
says it where a picture tells it has loaded.

The trap is remembering the size instead of asking: a view asked in
another room answers another size with nothing changed, so each answer is
kept with the room it was offered, and asked again in that room.

## Bodies

A layout program answers where each child goes
([the answer](../core/layout-program.md#the-answer)); the element running
it shows the child there, shifted by its body
(`LayoutProgramPresentation`, a value the element keeps):

```text
  shown = held                      where the hand holds the child
        | target + the body's shift  a child on its way
        | target                     a child at its place
```

A shift (`LayoutShift`) is how far a child stands from its place, lane by
lane: the bounds' place and size, the transform's five drawn numbers apart
- its move, its turn the short way, its two scales - the opacity and the
shade; the drawing order is the place's at once. A body (`LayoutBodies`)
is a shift and how fast each lane goes, pulled onto nought on its spring.

- A child is the body it says itself (`HostLayoutChild.body`), else its
  layout's for every child (`LayoutElementContract.layoutBodies`, read off the
  element), else a spring answering a change.
- A change the element has not set out yet (`LayoutProgramChange.number`) sets
  each child it names out: its shift is where the element showed it against
  the place the change measures to (`LayoutProgramChange.places`) - a child never
  shown joins from nothing, its opacity from nought - at the speed its body
  had, or the hand's.
- A child that follows its place is carried: the place having moved under
  it since the last answer, it keeps where it was shown and its spring
  pulls it after. A child answering a change alone goes with its place.
- A child of no body, a child gone from the answer, and every child under
  less motion is a body no more: it stands at its place.
- The first answer an element takes sets nothing out: nothing was shown
  for a change to be measured from.

The bodies are worked out at a fixed step - 240 a second, each step the
motion law's own closed form for one lane (`MotionLawArithmetic.spring`) - with
an accumulator, so other frames or another rate bring a body to the same
place; a frame works out at most 32 steps, and bodies further behind let
the rest go. A body as near and as slow as an animation counts arrived is
one no more, and one still moving the longest a spring animates lands.

While a child is on its way the tree keeps the element among those it
steps (`MountedTree.stepLayoutBodies`): the display's frame steps them
after the cycle's stirred slots, presents the `area` of each whose children
stand somewhere new, and holds its clock (`layoutBodiesMove`). No cycle of
the core runs for such a frame.

## A way waited for

A presentation change waits for the views it moved, each by itself
([a change and what it started](motion.md#a-change-and-what-it-started)). It takes the way a
view is on by a number (`LayoutBodies.way(of:)`): the view's body as it stands then, stepped
beside the bodies and carried by nobody.

```text
  the view's body   set by a change, a jump of the room, a hand; carried by its place's moves
  its way           the body as it stood when the way was taken, pulled onto nought on the same spring
```

A spring is linear, so what several causes do to a body adds up, and the way is the part
of it that was the change's own. Where nobody carries the view on, the two are one, step
by step, and end in one frame. Where the parameters somebody else moves carry it, the body
never rests, and the way does. A way ends at rest as it lands, as its view stands at its place
with no body, or - its view gone from the answer - otherwise; one whose view a description
sends elsewhere is let go of by that description (`dropWays`). Nobody waiting, no way is
kept.

A body notes the changes whose numbers sent it on its way or carried it along
(`Body.senders`), as long as they wait for anything, and none where a press, a hand or the
room did; a way keeps the change it
was taken for, and ends otherwise as that change's numbers, sent on by something else, put
its view elsewhere. So as the program is asked, the changes that wait for its parameters'
numbers are named (`PresentationChanges.watches(of:)`, those whose render is still to come
among them), and the request finds which views each moved (`LayoutProgramMoves`):

```text
  nobody waits                            nothing is asked
  no view follows its place, the motion   nothing comes on behind: nothing is asked
  set out from where it did, the room
  stands, and nothing is described anew
  only the change's own numbers moved     what moved, it moved
  something else moved too                asked again without what the change sent: what stands
                                          elsewhere then, the change moved
                                          and with what it sent alone: a view that needs no one
                                          of them is each one's whose numbers bring it there
```

The question is whose change, not which number: held back one by one, two numbers either of
which is enough both look idle, and a third that moves beside them looks as guilty as they.
The trap is asking it at two moments apart - where a number set out and where it arrived. A
ring turned once around stands where it stood, and every view followed it all the way.

## At rest

A layout rests where nothing moves it, and the element running its
program sees all of that (`MountedElement.cameToRest`):

```text
  no hand holds a number of its parameters   the state's channel says none held
  the parameters stand where they are going  the channel's value is its destination
  no child is on its way                     the presentation has no body
  no hand holds a view of its own            no child is held in its place
```

After each frame is presented the tree asks every layout whether that
changed since it was last asked (`MountedTree.takeRestedLayouts`). One
that came to rest is told once, with the numbers its parameters rest at
(`LayoutContract.settled`), through the handler its layout wrote
where something listens (`onSettled`); one set moving tells nothing, and
one laid out at rest was at rest already. Whatever moved it - the
program's write, the hand's throw, a change, a view let go - the rest is
one event, told after the frame that shows it.

The trap is a rest the core works out. It would need the host's word for
each of the four - a hand, the bodies - and a cycle to notice; the host
layer has them all in the frame that brings the layout there.

## A placed child

A child a run places is drawn moved, turned and scaled by the run over what
its own properties say, and a toolkit keeping one translation, rotation and
scale for a view takes the two composed, the same on every host
(`HostDrawingTransform.under`): the turns add, the scales multiply, and the
child's own move is turned and scaled by the run's before the run's is
added, all about the child's center. That is exact while a run's scales are
the same on both axes, which is what a run draws.

## Drawing order

A grid's, a ZStack's and a custom layout's children can overlap, so their
order is the order they are drawn in: by `zIndex`, lower first, and children of the same
`zIndex` in the order the view wrote them. The mounted element keeps
`children` in that order and remembers the order written, so a sparse change
or a bound `zIndex` moving in a frame restacks them and arranges the layout
once; a runtime hands `children` to its toolkit in that order and needs no
`zIndex` of its own. A stack's children never overlap and keep the order
written.

A host draws what a layout presents in the order `DrawingOrderArithmetic` gives, back
to front: its children by a placing run's ranks where the layout runs one,
the tree's order otherwise; each view kept as it leaves after the view it
stood after ([a view kept as it leaves](tree.md#a-view-kept-as-it-leaves));
and last any view a shared presentation carries in front, kept or not
([drawn in front](motion.md#drawn-in-front)). A host tells the host layer
every view it presents by its mount, in the order they stand, and which are
kept (`MountedElement.presentedMounts`, `TravelingPlaces.drawingOrder`), so a
kept view stands in one place on every host. Told to draw them again
(`NativeElement.orderChildren`), it does so at once, by its toolkit's own
way of ordering what it draws - subviews brought to the front, a drawing
order, a z-index, the order a panel draws in - with nothing placed again.

## One child

A page or a pane holds one child in its room, within the child's margin; the
space inside a page is its view's own padding. The child is measured only where
its natural size places it - on an axis it does not fill and states no size
for - so a child that fills both ways takes the room whatever it would measure.
A container with no shown child takes no room.

## A field's own width

A one-line field nothing sizes - a `TextField` or a `SearchField` in a row -
asks for at least the width of twenty digits and of its placeholder, each
measured in the field's own font with what it draws around its words
(`FieldWidthArithmetic`). A platform whose field asks for more keeps its own width -
one growing with its words grows on. Twenty characters is what GTK's entry
and the Web's input ask for by themselves; an editable `NSTextField` asks for
no width, and a field two points wide is never what an author meant. Where
the layout gives the field a size - a width, a `.fill` column, an area -
that size stands.

## A toggle's content

A toggle holding content stands it where its words stand: a switch at the
row's end and the content in the rest from its start, a box at the start and
the content after it - the start and the end as the row reads, so right to
left mirrors both. The row measures the content, the gap and the mark side by
side, as tall as the taller; the content is offered what the mark and the gap
leave of the row's width, and its room is the row's whole height, the mark in
the middle of it (`ToggleContentRow`). A host whose toolkit stands the mark
beside a child of its own - a check button's child, a label's descendants -
leaves the row to it; one that composes the row itself, or lays the content
over the room its control keeps for its words, places it so.

## A button's picture and words

A button's picture beside its words stands with them, the two together in the
middle of the room inside its padding, however wide the button is laid out. A
control that draws its picture at its own edge and its words in the middle is
given, on each side, half of what the picture, the gap and the words leave
(`ButtonArithmetic.sideRoom`) as more padding where it is placed; it is not the
button's, so it is left out of what the button measures. A picture above or
below its words is already in the middle with them. Beside its words a
picture stands at its own size, smaller where the button is, never stretched
over them; alone it fills the room as its aspect says - but an icon, which
stands at its own size alone too, as the platform's icon buttons do.

## A row beside a page

An arrangement's own row - a tabbed view's tabs where they stand in no window
row - stands across the top or the bottom of its room (`RowEdge`), and the
page takes the rest, never less than none; the arrangement's size is its
page's with the row's height added.

## A box

A box - a layout's, a button's, a rectangle's - is read the
same way on every host (`BoxArithmetic`). The contract keeps logical start
and end pairs, top then bottom. A change of inherited direction presents
the rectangle's corners again. The drawing path receives physical radii clockwise
from the top left, the order toolkits take them in, each never below nothing;
a corner is round and no more than half the shorter side, so a radius past
half a wide box's height rounds its ends whole - a capsule, not an oval; its
outline is a rectangle where the tree asks none, a rounded one's radius never
below nothing; a capsule's corners round by half the shorter side at whatever
size the box takes - one radius for a box's size, `BoxArithmetic.cornerRadius`,
which a host asks again as the size changes - and an oval is an oval on every
host, never a capsule, though a toolkit's control rounds only corners; a
`Capsule` shape is a rectangle drawn with `BoxArithmetic.capsule`, a radius
past any room - in a display's pixels too - which the rectangle's own drawing
fits to half its shorter side, so its ends round whole at every size without
a host asking its size; an outline is a rounded rectangle, its corners
clockwise (`BoxArithmetic.roundedCorners`), but for an oval of two lengths -
a circle is one, half its side round - which a toolkit shaping a view by its
corners alone, as glass is, cannot draw; and the
outline is drawn one wide where the tree gives it a color and no width, and
not at all without a color. A control's own outline - the frame a theme draws
around a button or a text field - stands where the tree says neither a color
nor a width of nought (`BoxArithmetic.keepsPlatformOutline`); a width of nought
takes it away too, so a plain button or text field stands without a frame on
every host. A fill is read as the tree
sends it (`HostBrush`): a bare color is one color, a gradient's stops stand
between 0 and 1, a gradient given no geometry runs top to bottom, or from
the middle to the edge, and a gradient of one stop is its color, of none
nothing - whatever a toolkit makes of one that short. A line drawn in one
color takes the brush's first.
A fill a host draws for a control itself - a button's background, an accent -
keeps nine tenths of its opacity under the pointer and eight tenths pressed
(`PressedFillArithmetic`), as the platforms' own controls fade theirs.

## A button's role

A button's role draws as each platform draws it where the tree draws nothing
of its own (`ButtonRoleLook`): the main action filled in the platform's
accent, an action that destroys something with its words in the platform's
color for one - the red its alerts and menus give such an action - and the
way out, like a button of no role, as the platform's plain one. A fill or a
color of words the tree states, by a style or on the button, wins: a role's
look is the platform's, and an application drawing its own buttons draws
their roles too (`Style<Button>(role:)`).

## The safe area

Every room a page stands in - a window, a sheet, a popover - has a safe area:
the part of it clear of what stands over the page. That is the platform's - a
phone's status bar, notch and home indicator, the keyboard - the room's - a
popover's arrow, a sheet's grabber - and the arrangement's own bars over the
page: a stack's, the tabs', a sidebar view column's part of the bar. A page's
content stands in it (`SafeAreaArithmetic.room`); on each edge the content's
own layout ignores the safe area on (`ignoresSafeArea`, the start and the end
as it lays out) its room reaches out to the room's edge, so a background or a
gradient runs behind a bar or the status bar. What stands over an edge is one
answer whatever it is: no platform keeps a page clear of one thing over an
edge and under another. A column beside a page - a sidebar view's sidebar
standing beside its detail - is no part of what the page runs under: where a
toolkit lays the page under that column, the page's room starts at its edge. A scroller let under keeps clear, on each edge it reaches under,
the depth of what stands over it there (`SafeAreaArithmetic.clearance`): its
content scrolls under the bars and its first and last rows stop clear of
them, as the platform's own lists do, and its offset counts from its first
row clear (`offset`, `native`) - the tree's nothing is that row in place.
Across the ways it does not move its content stands clear of them: a
scroller moving only down lays its content between the sides it keeps clear,
one moving only across between its top and foot (`ScrollArithmetic.viewport`).
The trap: a phone's page scroller in landscape stood its content as wide as
the screen, moved in by the left side, past the right edge. A
host gives each room's insets as its toolkit has them; a bar its platform
stands beside the page rather than over it insets nothing, and a desktop
window with nothing over its content has its whole room safe. The page's
background stands behind everything over it either way.

## The content path

A room finds its content's scroller, and the edges its content ignores the
safe area on, along one path. A view wrapping its content - an identity
scope, an inset - says so through the host boundary
(`HostPatch.wrapsContent`): its first child as written, past an anchor, is
its content, and its other children - a scope's parking place, an inset's
layer - are its own and never content (`MountedElement.wrappedContent`).
Nothing else is a wrapper: a ZStack holding two views, one of them hidden,
is a layout, whatever it holds. A room's scroller is sought through each
wrapper's content and through the one view a layout holds alone, to a
scroller (`pageScroller`). The edges the content ignores are gathered along
the same path through a view that passes them on, a scope; an inset stands
its content in a room of its own and applies its content's edges there. Each
edge stands on the side the view saying it names by its own direction, and
the room names it by its own: content laid out right to left ignoring its
start runs under the right of a page laid out left to right, its end there.

## The content's room

A view lays its content in a layout space (`LayoutSpace`): `whole`, where the
content may draw, `safe`, what stands clear of everything over the room, and
`ground`, how far an inset's ground may reach. A room hands its space to its
content path, and the insets along it are allocated once, outermost first, as
one list of bands (`MountedElement.insetChainPlaces`): an inset nested in
another is a band inside it, never a room of its own counted again. The
content stands in what they leave safe, reaching out to `whole` on each edge
it - or a scope on its path - ignores the safe area on, and its scroller keeps
one clearance, from that room to what stays safe: under two top insets of 30
and 20 below 60 of bars, 110, each counted once. A scroller keeps two parts
clear (`ScrollClearances`) - its room's, and what the chains reaching it take
together - handed to it at once (`MountedElement.keepClear(chain:)`), and
applies their sum, keeping its position and its end in that update
(`ScrollArithmetic`), never a sum on its way. A child
takes the space as it stands at its frame (`LayoutSpace.localized`), each
rectangle cut to it in its own coordinates. An inset touches
what it leaves where it says no spacing, and one whose layer shows no view
takes nothing.

## An inset chain

The insets along a view's content path are one chain, worked out from its
first inset (`beginsInsetChain`) by one walk (`InsetPath`): through each
anchor to what it holds, each scope to its content, each inset to its content,
to the content the author wrote. The walk gathers the bands, outermost first,
and the sides the content runs under, each edge resolved by the direction of
the view saying it. Asked its size, the chain is measured by one arithmetic
(`insetChainSize`, `SafeAreaInsetArithmetic.size`): each band in what the
bands outside it leave across its side, the content in what they all leave
but on the sides it runs under - so content under two top bands asks its own
height, not theirs added. Placed in its bounds, handed a space or its bounds
alone (`insetChainPlaces`), every band is allocated once in that working
out; each view on the
path stands in the whole room, each inset's layer at its band's place, and the
content in the room left it by its own size, margins and alignment - the
single-child arithmetic, aligned in the direction its holder lays out, as every
single child is (`InsetChainPlaces.frame(of:)`). A scroller the content is, or
holds alone, keeps clear what of the bands covers the content where the content
stands: a margin standing it below a band, or a narrow content centered beside
a rail, keeps nothing clear of it; a scroller deeper in the content keeps
clear what covers it where the views holding it stand it, each by its own
arithmetic - a ZStack and a scope by the scroller's area and alignment, a
stack along its axis and on its lines, a grid in its cell, a layout program
where it last stood it (`MountedElement.place(_:by:in:measure:)`), a deeper
chain where its own bands leave its content: a heading 30 outside an inner one
20 covers the first 10 of a scroller the inner chain keeps clear of its
heading, and 30 of one let under it; any other layout by its padding and the
scroller's margins, the rest filled (`MountedElement.viewport(from:at:within:measure:)`) - and only
what of it shows: what stands in the chain's room and in each view on the way
that clips what it holds, which nothing covers past. A scroller a stack stands
at its measured 600 in a room 180 tall keeps clear the 30 of a band at the
room's foot, its own size its content's alone ([scrolling](#scrolling)); one
its stack pulls 20 up under a heading 30 tall by its margin keeps
20 clear, the stack clipping nothing, and none where the stack clips; one
standing wholly out of the room shows nothing and keeps nothing clear. What
covers it is never more than it: one 10 tall wholly under a heading 30 tall
keeps 10 (`SafeAreaArithmetic.clearance`). A scope's parking place and an inset's layer
are never on the path. Each holder on the path works the chain out from its
first inset, in that inset's whole room, which is its own, with the
measurements as they stand: the working out is arithmetic, a native view
reuses what it measured for a proposal it still holds (`MeasurementCache`),
and a window with no toolkit keeps one pass's measurements
(`InsetMeasurements`). The layer is the inset's own `ZStack`: it stands the
author's view by its margins and alignment, so a margin is measured once, in
the layer's depth. A window with no toolkit places by the same operation
([A window with no toolkit](testing.md#a-window-with-no-toolkit)).

## A chain's places turning

The window of a chain's scroller turning lays the chain out again too, though
nothing of the holder's size turned: a view the window is read through
standing what it holds otherwise - a layout program moving the scroller, its
first places or those of a new room, a clip turned - has each first inset
whose chain reads through it lay out again (`windowTurned`), so the scroller
keeps clear what covers it where it stands now. So does another scroller come
to stand there, or none: a view holding it stands at the frame it stood at,
so no toolkit lays the chain's holder out for it, yet the new scroller must
keep the bands clear, and still content stand under their grounds
(`chainScrollerTurned`).

A band turning - a heading grown, a spacing changed, a layer hidden - moves
every view under it on the path, yet leaves each of their frames as it stood:
each stands in the whole room. A toolkit lays out again only a view whose
frame or contents changed, so the holder that places by the turned chain says
it to those below it (`placesChildren(by:)`). Each holder keeps where the
chain stood when it last placed by it (`chainStood`); placing by a chain
standing otherwise, it has every view below it on the path lay its children
out again as they stand (`NativeElement.layOutAgain`), before it places a
child of its own. The word goes down the path alone, never up to a holder
above, and only where the chain turned, so the words end: the holders below
place by the chain the one above them placed by, which stands as they
remember once they have. When each view lays out again is its toolkit's: each
marks a view to lay out where its parent places it next - AppKit's `needsLayout`, UIKit's `setNeedsLayout`, Android's
`requestLayout`, which the parent's place honors by measuring and laying the
view out even at the frame it stood at, WinUI's `InvalidateArrange` and GTK's
`queue_allocate`. The Web places a call's layouts as one batch and the layouts
told so in another round of the same call, until none is; there a chain's
holder works the chain out again as its children are set, as a layout under
it is laid out anew, a view in it writes the size it works out itself - a program's, a
chain's of its own - or a picture in it takes its size, and as the browser
resizes it (`WebPlacements.sizedAnew`), and stands each child at an absolute
box of its place (`WebLayoutView.standByChain`) before the browser's places
are read, so the children travel there as every layout's do. Whichever holder places, the
chain's clearance is the scroller's one chain part (`placesChildren(by:)`),
kept under the scroller's own key: a chain taking it on - a first inset added
outside, taken away, two chains trading their scrollers - replaces the part in
one update, never nothing nor both on the way, and a room's chain lets the
room's own part go in that same update. Two live chains reaching one scroller
across a layout between them - an outer inset 30 at the top, an inner one 20
at the foot - each keep their own contribution, by first inset
(`keepLiveChainPart`), and the part is the widest of them on each side: each
covers the scroller from its edge, so the widest is all they cover together,
where a sum would count overlapping bands twice. Whichever places first, the
scroller keeps 30 and 20; the inner chain gone, the outer's 30 alone. A
contribution lives while its first inset reaches the scroller as the tree
stands now - active, still the first of its chain, out of a scope's keeping,
its content the scroller or holding it alone - not by where it last placed: two
chains trading their scrollers, one 20 at the top and one 30 at the foot, hand
each scroller straight from the one to the other, never both; and a parked
first inset placing stands nothing. A first inset reaching another
scroller lets go of the part on the one it reached before where no chain
reaches that one any more, and once each patch is applied the tree lets go of
every part on a scroller no chain reaches - a chain taken away, its successor
never placed, the scroller parked alone or with its whole chain - a scope's
keeping is on no path (`MountedTree.letGoOfUnreachedChainParts`). A scroller
leaving by an effect keeps what it kept, whatever chain it stood in: its panel
is drawn as it stood until it is gone, its rows never dropping under a header
that fades with them.
A view wrapping its content touches the page's chrome where the children holding a declaration on its path turn in
a patch (`declaringOnItsPath`), told by where each was written before it and
after; a declaring branch a scope moves - into its keeping, out to another
holder - touches it as it leaves the page's path, before its former holder
lets it go, which then holds nothing of it to compare.

## A room's chain

A room - a page, a popover - whose content path reaches an inset stands that
chain by the room's own layout space. Its host says the space as it lays the
room out (`standsContent(in:)`): the whole room the content may draw in, what
stands clear of its bars and keyboard, and how far the ground reaches, in the
coordinates of the room the content is placed in. The chain's first inset
then stands where what the chain holds runs under (`contentIgnoresSafeArea`
reads its path's sides through the chain), and the chain takes the room's
space as its first inset stands in it (`LayoutSpace.localized`) - each view on
the way placed by the single-child arithmetic, as its holder places it: its
bands are allocated in what is safe - below the bars, above the keyboard - and
the content stands in what they leave, out to the whole room on each side it
runs under. A chain of its own size takes what of the bars covers it: one 240
wide in a page 300 wide still stands its heading below bars 60 deep, one wholly
below them nothing, one 45 down the bars' last 15, one 40 tall wholly under
them all its 40 at the top and nothing elsewhere: the room's space is cut to
the first inset one axis at a time, so a safe area it does not meet stays an
edge of nothing on its own side (`LayoutSpace.localized`) - and each of the
room's rectangles, its ground among them, stays as far from each edge of the
holder's bounds as from the first inset's frame: a chain a scope stands 20
above the page under bars 60 deep stands its heading 80 down in it, on the
bars' foot. Each view on the
way to the first inset stands where its holder stands it, by the same step the
scroller's window is found by (`MountedElement.place(_:by:in:measure:)`): a
scope is the ZStack it is, so a chain in its area 45 down under bars 60 deep
stands its heading 15 down and keeps 45 clear. A holder laid out at another
size than the room's now - a sidebar's resting width measured while it slides -
takes the same depths of the bars on each side at its own size. The scroller the content is keeps the one clearance the chain
works out - under bars 60 deep and two headings of 30 and 20, 110 - as the
chain's part, and the room keeps none of its own, so nothing is counted twice;
a heading gone, 90, in one more update. The room and its chain trade the
clearance in one update each way (`keepsScrollerClear(measure:)`): the room keeps
its own - 60 under bars 60 deep - while no chain's part stands on its scroller,
whichever chain stood it, and takes it back in the update the last part goes,
never nothing on the way nor both: an outer heading gone from a kept inner
inset hands 110 straight to 80. The room's own part is worked out from the
space its host last said and its content's edges as they stand
(`ownClearance`) - a chain leaving as the content stops ignoring the bars
leaves nothing kept clear at once - and covers the scroller where it stands in
that room, as a chain's does: a plain page standing its scroller in an area 40
down under bars 60 deep keeps 20, and one the page holds at once with 45 of
margin over it keeps 15: the page's child stands in the room by its margin, its
size and its alignment, as its host places it. Every host says its space and
keeps this part in numbers, the Web's read off boxes the browser lays out
([a chain at a page's content](../platforms/web/pages.md#a-chain-at-a-pages-content)),
so what a scroller keeps clear is one sum, its end kept as it turns, and a row
behind a bar is behind it on every host. A room keeps what it last stood its content
by (`ContentStanding`): its scroller, and the room its content's edges leave
it. Where either turns with no property of a view that stays - rows come in
place of words, a scope showing content that ignores other edges, a direction
turned - the room lays out again (`contentPathTurned`), and a scroller that is
its page's no more, moved beside a detail, lets the page's part go. A panel's
own chain on the page's scroller takes nothing from the page's bars: only a
chain at the page's content stands their part. A space standing
otherwise - a keyboard come up, the bars turned - lays the chain out again.
Until a room's host says a space, the room stands its chain as any other
content, in what is safe.

## An arrangement's insets

An inset written on a stack, tabs or a sidebar view is the arrangement's own
([what an arrangement declares](../views/pages.md#what-an-arrangement-declares)):
it stays as the pages change, so a field in it keeps the keyboard through a
push. The host layer stands the insets around the whole of the arrangement, its
bars and its pages alike (`MountedElement.arrangementPlaces`): each in its band,
the last written outermost, in what stays safe of the room - and hands the
arrangement what they leave. Past an inset nothing more covers it: under a
banner below the status bar a stack's bar no longer reaches under the status
bar. On a side with no inset it reaches the room's edge, under what covers that.
No page runs under an arrangement's inset, so it draws no edge.

A host whose arrangement is a view holds it in a frame with the insets' views
around it - Android's, GTK's and WinUI's `…ArrangementFrame`, a CSS grid on the
Web, a container on UIKit - made as the arrangement is first shown, whether it holds an
inset or none yet (`standsInAFrame`), and shows the frame wherever a window, a sheet or
another arrangement would show the view (`standingView`): an inset written first on an
arrangement shown already then finds it standing, with nothing taken out of its window. A host whose window shows
every arrangement's bars itself - AppKit's toolbar - stands the insets of all
the arrangements around the page in the one room under them, the outermost
arrangement's first (`placesAroundPage`); a bar of the window's stands beyond a
top inset then, and shows no edge over it (`standsPastAnArrangementsInset`).

## The order an inset is read in

An inset is written after what it stands along, and drawn over it; the page is
read as it is seen. So an inset along the top or the start is read before its
content, and one along the foot or the end after it: an arrangement's from the
outermost in, its pages, and out again (`MountedElement.inReadingOrder`). Next
on a keyboard goes by it (`NextField`), and a host whose toolkit goes through
views in the order it holds them - the Web's document - holds them so, and
draws them by a z-index of their own ([drawing order](#drawing-order)). A
toolkit that goes by where views stand needs nothing.

## A bar at the foot

A page's bar at its foot (`.toolbar(.bottom)`) stands across the safe area as
tall as it lays out, its foot on the safe area's foot (`FootBarPlace`): above a
phone's home indicator, its ground running down to the room's edge, and on the
keyboard while one shows. What stands over a room's foot is the keyboard while
it is the higher, else the system's bar - never both
(`SafeAreaArithmetic.bottom`).

The page's safe area ends above the bar: its content stands clear of it, and
a scroller let under scrolls under it, its last row stopping clear. A host
stands the bar as its platform's bars stand: over the page where they stand
over it - the page keeping clear what the bar and what stands under it take
(`safe`) - else beside it, the page's whole room the one above the bar
(`above`). Any other view at a page's foot is an inset of its content
([a room's chain](#a-rooms-chain)), above the bar.

## A scroller's end

A scroller standing at its end stays at its end as what it reaches moves with
its content the same - its room shrinking beside a growing bar, what it keeps
clear growing under one, the keyboard rising (`ScrollArithmetic.keptAtEnd`) -
whoever writes what it keeps clear, a chain's part as much as the page's: the
reach before the change is read before the change is written, on the Web
around each write of what stands around the scroller's or a list's document, on
Android before the first change since its last layout; one
elsewhere stays where it is, and one that reached nothing stays at its start,
so a field at the top of a short form stays in sight. The keeping is the
scroller's own move, told to the tree as the user's is, so the state says
where it stands. Content growing at the end moves nothing: a list that loads
more as it is reached must not follow what it loaded.

Android's recycler, GTK's and WinUI's list and WinUI's scroller tell their new
reach only after their own pass, and the lists lay out again from their first
item; GTK's scroller tells at once a reach its room and its content moved together. There
the reach is worked out from the room the content scrolls in - the
scroller's own less what it keeps clear (`ScrollerRoom`): an inset grown by 60
over a list's foot takes as much of it as a list made 60 shorter, and either
way the list scrolls 60 on. Nothing is read of the content come in the same
pass, so an item added there is left to the scroll the program asks for.

AppKit's, UIKit's and the browser's scrollers move by what they keep clear at once,
and move nothing as their own room turns: they are asked once they stand in it
(`ScrollerRoom.turned`), the reach they had worked out from the room they had - none along
an axis they neither moved nor could move, whose content may fit with room to spare. A
browser rounds an offset to a pixel, UIKit to a part of one, so within a point of the
end is at it. A list that guesses the heights of items out of sight has its last item
brought to the end again, as one scrolled to is (`ItemHolders.keepsItsEnd`): the end
moves as the items are measured. AppKit's works those heights out again as its size
turns, so where it stood is read before, and UIKit's is moved before its cells are laid
out - the last cell, out of the smaller room a moment, would end showing.

A room narrower alone, or a rail beside it, takes nothing of a list's way and still
moves its end: a grid stands its items in fewer columns and more rows, words wrap
onto more lines. The turn therefore says whether the scroller stood at its end
(`ScrollerRoom.Turn.wasAtEnd`), and a list brings its last entry there again
wherever it stands now - as long as no entry came after the one it ended by when
its host last told what shows - before that, by the last of the entries it began with, as a busy host tells
the first of it only later (`ItemHolders.endStands`): a list still follows nothing it loaded. The browser
has laid the entries out anew by the time it tells the size, so its list remembers
the entry it last stood at its end by.

## A bar at the top

A page's bars - the window's or a sheet's at the top, its own at its foot -
stand on what is under them while nothing of the page is, and show the edge
its rows make as they pass under ([a scrolling
boundary](#a-scrolling-boundary)). The host layer tells the page's native half
(`NativeElement.showBarEdges`, `MountedElement.barEdges`): for each side its
bars' edge shows at, the look and whether the bar holds the edge's line -
an inset touching it, further in, holds it otherwise. A host decides nothing
of it and follows no scroller for it. Beside a sidebar each part of the bar
shows its own page's.

`.automatic` is the platform's own where its bars draw one - UIKit's scroll
edge effect, macOS's over a sidebar, GNOME's flat bars, which show their shadow
while the content scrolls - else a blur in the page's hue (`InsetGround.blur`,
`tint`), on the Web, and on AppKit under the toolbar over a detail, a page or
a sheet, where macOS draws none for StateUI's content; and the theme's line
where the bar stands beside the page (Android, WinUI). The bottom bar
on Windows also shows the same in-app acrylic as an inset for either
`.automatic` or `.hard`. `.hard` is UIKit's hard
edge, the blur with a line along the bar on the Web and on AppKit, the theme's
line, GNOME's raised border. `.none` shows the rows as they are, but macOS and
GNOME keep their own edge. A soft edge drawn by StateUI itself is no road yet: a
masked blur crossfades sharp rows into blurred ones rather than blurring them
more, and iOS 27 draws no soft edge at all.

A bar standing outside the room its page's content has - Android's, WinUI's
and GNOME's beside the page - is no part of that room's space, so a room is
taken to have a bar touching it at its top and its foot wherever nothing
stands over it (`ScrollEdgeSurfaces.bars`): its edge shows while the rows go on
past it. A host with no bar there shows none.

## Words on a painted band

Words on a band the tree paints - a bar, a row of tabs - take the color the
tree writes for them; where it writes none, a band is dark where its relative
luminance, by Rec. 709's weights, is below a half - a gradient's band the
mean of its stops' - and its words are white on a dark band, black on a light
one (`BandTextColor.color`). Every host decides it alike, whatever
its toolkit's own idea of a dark color.

## A picture

An application's picture is the file its name stands for, looked for in one
order (`PictureArithmetic.files`): the name, then - for a PNG - an SVG of the
same name, which a host drawing vector pictures reads in its place. In the
dark theme the tree asks for a file's dark file (`logo_dark.png`), which
stands, after its own files, for the files of the name it darkens: a picture
with no dark file is found under its own name, at the cost of the looks that
miss. A host
drawing no SVG reads the SVG's drawing made as the application is built,
`<name>@3x.png`, at three pixels a point (`PictureArithmetic.drawnFiles`). A
host drawing the picture itself stands it in its room by its aspect
(`PictureArithmetic.place`): fitted in or covering the room with its
proportions kept, or at its own size - each in the room's middle - or
stretched over the whole of it. A picture on a bar or a tab stands at the
platform's icon height, as wide as its shape makes it, whatever size it is
drawn at elsewhere (`PictureArithmetic.glyph`): the platform draws its own
pictures there at that size, and one at its file's size stands far taller. A
host drawing an SVG draws it at the size it shows at, in the display's pixels
- a stretched one at its room's own size, sharp both ways - taken up either
way to the next of four steps that double its own size
(`PictureArithmetic.vectorPixels`): a growing picture is drawn as it crosses
a step, a few times on its way, and covered by its drawing a step over at
most. A view holds the drawing it shows and the one on its way
(`PictureRasters`): it asks again only for more pixels than either holds,
shows what it holds while one is on its way, and takes a drawing that lands
only while it is the one on its way. The trap: drawn for every pixel more, a
ring of eight cards growing under two fingers on WinUI was drawn eight times
a frame and stood blank through each. A host keeping the pictures
it made for asking again - beyond the ones shown, which stay found while they
show - keeps them within one budget of pixels, forty million
(`PictureArithmetic.keptPixels`), the one asked for longest ago going first.

## A picture's frames

A picture with frames - a GIF, an animated WebP - runs them as its view's
`isAnimating` says, and runs them where its view says nothing
(`HostPicture.runsFrames`): a host realizing the member starts and stops its
control's frames by that one rule, whether the value was never written or
was written and taken away. A view holds the rule's answer from the start,
for a member never written reaches no registration. A host whose toolkit
cannot start and stop a picture's frames shows the picture as its platform
does - GTK its first frame, a browser its frames running - and its
matrix says the member is not realized there.

## An icon

A picture is a file, an icon or bytes (`HostPicture`), read alike on every host
from the member's value. An icon is one of a closed set (`PlatformIcon`), each
drawn as its platform draws its own: an SF Symbol on AppKit and UIKit
(`PlatformIcon.sfSymbol`, in the module both share, StateUI.Apple), Material
Symbols on Android - its own applications' icons, which the host brings, as
Android ships none - a glyph of Segoe Fluent Icons on WinUI, the theme's
symbolic icon on GTK, and on the Web a drawing of StateUI's own.

An open lock needs to read at label size. Its free end reaches past the right
edge of the body. Apple supplies that shape. Web and GTK use
`PictureArithmetic.openLock`, a filled outline on a 24-point canvas.
Android's vector drawable and WinUI's [16-DIP outline](../platforms/winui/controls.md#icons)
match the stroke and keyhole of each platform's closed lock. The host
tests measure the overhang in the rendered image.

An icon takes
the color of what it stands in: standing alone, the platform's primary words
color, as a label beside it; in a button, its words' - the platform's, its
role's, the tree's own; in a bar, the bar's. Where nothing gives it room, it
stands at the platform's own icon size. Bytes are a picture encoded whole - a
PNG, a JPEG - read where they are given, at one pixel a point.

Where a button's icon size is written, the icon stands in that square
(`PictureArithmetic.iconRoom`). A platform whose icons keep their drawing to
the middle of their canvas - Android's Material Symbols and the Web's own
drawings, 20 of 24 - says the share, and an icon's canvas is drawn larger
about the square's middle so that middle fills it; any other picture stands in
the square itself (`PictureArithmetic.iconCanvas`). An image of an icon does
the same in the square the icon is fitted in where a side of the image is
written - its width or height, the tree's, a style's or a state's - and an image
at its icon's own size keeps the whole canvas (`PictureArithmetic.imageCanvas`).
Its place stays as laid out: Android draws the canvas past the image's frame
by an inset drawable whose inset is negative, its layouts clipping no child,
and the Web scales what the image shows about its middle inside its own
transform (`WebDOMView.innerScale`), which its box as the page reads it
includes.

## A shape's own geometry

A line, a path, a polygon and a polyline draw a geometry of their own
numbers, which every host places in the room the shape's layout gives it by
one rule (`ShapeArithmetic`): scaled by the shape's aspect - to fit keeping
its proportions, to cover, each axis on its own, or not at all - and centered;
then moved by the shape's own transform, as a transform moves a view after
its layout, so a translation shows under every aspect. A geometry flat along
one axis, a straight line, fits by the axis it has.

A polygon's and a polyline's points are joined by lines - the same curve
commands `PathGeometry` produces - closed where the shape is, a point that is
no number left out; a stroke's dashes and gaps are measured in stroke widths
(`ShapeArithmetic.curves`, `dashLengths`). A host drawing in Swift takes the
commands as they are; one whose relay reads numbers hands it each command's.

## Right to left

A layout works its places out left to right, then turns each about the
middle of its room when it lays out right to left. That one rule is every
mirror a language written right to left needs: a row fills from the right, a
column's start stands at the right, a grid's column 0 is the rightmost, a
ZStack's area counts from the right edge, a scroller's content stands from
the right of its document, and padding and margins swap sides.
Nothing vertical changes, and no transform or drawing is turned.

An inset says its sides as `start` and `end`, never left and right, so the
same words are true both ways. A toolkit's own control that pads its content
by left and right - a text, a button - is given its padding's start and end
by its element's direction (`Insets.sides(in:)`), and given them again
whenever that direction turns; where a toolkit names its sides logically
(the Web's CSS) or mirrors a control whole (WinUI's `FlowDirection`), the
start goes as its leading side. The safe area's edges a layout lets its
content under take their start and end by the content's direction too
(`SafeAreaArithmetic.room`).

A custom layout's placements are written left to right and stand as written,
unless the layout mirrors (`LayoutContract.mirrorsRightToLeft`): then,
laid out right to left, they stand turned by the same rule - each place about
the room's middle, its move along and its turn the other way
(`HostPlacements.place(of:in:)`, `drawing(of:)`, the placements carrying their
direction) - and the hand over them is told as the arithmetic reads it: its
moves and velocities the other way along, a view's point about the room's
width, two fingers' turn the other way round
(`MountedElement.placementDirection`). A direction that turns presents the
placements again. A toolkit that stands a view
from the room's right edge itself - the Web, by CSS - takes the place as
written (`writtenPlace(of:)`) and moves the view left from the right corner,
reading no room.

The direction is the element's own `layoutDirection`, or - left at
`.inherited` - its parent's, and at the root the language's, as the host
reported the locale (`HostUserLocale.writingDirection`). The mounted element
answers it (`MountedElement.layoutDirection`), and a runtime hands it to the
arithmetic with the room: each layout view keeps the direction its element
answers as it arranges its children, and the arithmetic takes it on every
call, with no default to forget. A place on its way is turned as the place it leads
to is (`HostPlacements.stands`), so what is read of a carried view says the side
it will stand on. A direction that turns lays out again what
follows it - an element's own, every layout under it that inherits it; the
language's, the whole tree (`MountedTree.followTheLanguagesDirection`, which
a runtime calls after it reports the locale) - and nothing else.

## Scrolling

A scroller's content is held to the scroller's width when it scrolls only
down, or not at all, and offered no width when it scrolls across, where its
width is its own to decide. A filling child stated no width takes the width
it is held to. The document the content stands in is never smaller than the
viewport: along an axis the scroller scrolls it is as large as the content
with its padding and margin, and along any other it is the viewport's.

The viewport is what the scroller's box leaves inside what it keeps clear, on
every side (`ScrollArithmetic.viewport`). A host whose toolkit adds the
clearance outside the document - AppKit's and UIKit's content insets - lays
the document in that, not in the box: laid in the box, one row under a foot of
40 would stand in a document as tall as the box and scroll by the 40 it has no
rows for.

A scroller's own size is its content's with the author's padding, never with
what it keeps clear of a view over it. What it keeps clear follows from where
it stands, and where it stands from its size: a size counting the clearance
keeps what the scroller once stood under. Content of 600 points shortened to
100 above a foot of 30 would leave the scroller 130 tall, where one made with
100 stands 100 tall. So every host measures it apart from the clearance
(`ScrollArithmetic.contentSize` is given the author's padding alone).

## An offset the tree writes

An offset the tree writes moves a scroller the same way on every host: one
that scrolls neither way stands at its origin; no offset, one that is no
number, or one it stands at already - within half a point, as the user's own
scrolling comes back as the state it wrote - moves nothing; any other moves
it, kept between its origin and what it reaches. An offset written before
the scroller's first layout waits for it, the last one written winning, and
one that scrolls neither way stands at its origin at once
(`ScrollerOffset`). A host moves its toolkit's scroller there as the
program's write.

## Where a scroller stands

`ScrollerOffset` holds where a scroller stands as its host last knew it, and
tells what the toolkit says apart, the same on every host. A word said inside
the program's write is the program's move, wherever the toolkit stopped the
scroller - the synchronous toolkits say it there - and so is the toolkit
settling it after, within half a point of where it stood it: AppKit's layout
pass aligns a clip view a program moved to a fraction to its pixels, and that
word, read as the user's, would take the program's glide. A toolkit that says the
move later - WinUI's view in a later frame, a browser's `scroll` event - is
heard arriving within half a point of where the program moved the scroller:
a scroller lands a fraction off, and half a point is less than a pixel. A
toolkit that keeps a move within what it reaches itself - Android's
scrollers, a browser - is read once asked, and its word to come is to say
where it stopped (`programLanded`). Any other word is the user's, from where
the scroller stood; the user taking hold makes a move of the program's still
on its way theirs. A move to where the scroller stands within half a point
moves nothing.

## Insets along a view's edges

A view's insets stand along its edges by one arithmetic on every host
(`SafeAreaInsetArithmetic`). A room comes as two rectangles: `whole`, where its
content may draw, and `safe`, what stands clear of everything over it - a
page's bars, a notch, the keyboard - with a third, how far an inset's ground
may reach (`ground`), which a host gives as its toolkit's bars allow. The
insets are taken from the outermost in: each stands against the edge of what
the insets outside it left of `safe`, measured across that - a top inset as
wide as what stays safe, a side rail as tall - and takes its depth, no deeper
than that room, and then its spacing, never below nothing
(`SafeAreaInsetArithmetic.reserved`): a spacing below nothing lets what it
leaves overlap the inset alone, never the bars or another inset outside it.
An inset hidden or with nothing in it takes nothing and gives no spacing, and
still stands somewhere, nothing deep, so a host places every view. The order
decides the corners: the outer of a top inset and a start rail runs the whole
of its edge, the inner stands within what the outer left. What every inset
took is gone from `safe`; `whole` stays, so content ignoring the safe area on
an edge runs under the insets and the bars alike, and its scroller keeps the
whole depth clear (`InsetAllocation.room`, `SafeAreaArithmetic.clearance`) -
nested insets over one scroller keep their sum, counted once.

An inset owns a ground: its layer out to the room's edges that the insets
outside it left of `ground` - the outermost out to the room's foot under a
home indicator, an inner one stopping where the outer's spacing ends, beside
a rail at the rail. The gap of a positive spacing is no ground. At the foot
the keyboard is what stands over the room while it is the higher
(`SafeAreaArithmetic.bottom`), so every inset there stands on it in its
order. A view's start and end are resolved once, by its direction, into the
physical side it stands on (`RoomSide`); the arithmetic works on physical
sides.

A view asks room for its insets and its content alike
(`SafeAreaInsetArithmetic.size`): each inset measured in what the insets
outside it left of the proposal across its side, then the content in what
they all left - so a start rail narrows the width a heading wraps in - but on
a side the content runs under, where it reaches out under them.

## A scrolling boundary

What an edge of a scroller's room shows as its rows pass the surfaces over
it - a bar, insets - is decided once (`ScrollBoundary`). The surfaces, from
the outermost in, that touch or overlap one another share one ground; a gap a
positive spacing leaves between two is no ground, so each side of it is a
group of its own. One line stands along the edge, at the innermost surface's
inner edge. A group is covered - its ground shows - while the rows' edge
stands past its inner edge: their resting edge, taken back by how far they
have scrolled past it (`ScrollBoundary.scrolled`, read from the top or left
as how far they went on and from the bottom or right as how far they stand
short of their end). So a bar over rows resting clear below it shows its edge
once they scroll past their rest by more than half a point; a heading 16
apart from its rows only once they scroll past the gap; one they overlap at
rest. Content that does not scroll stands under every surface it runs under.
Surfaces standing beside the rows rather than over them show the innermost
one's edge while the rows go on past their rest.

How the edge shows is a word of the views around the scroller
(`ScrollEdgeDeclaration`): each edge on its own, the nearest view naming it
says, the last it wrote naming it, its start and end as that view lays out; a
view saying `.automatic` says it, and nothing further out is heard. With no
word, `.automatic`. The views heard stand from the scroller up through its
page and the arrangement showing it, to the window, a sheet or a popover,
each of which begins anew: a page in a sheet hears nothing of the page under
it (`MountedElement.scrollEdgeLook(at:)`). An arrangement keeps what is
declared on it apart from its pages, so the words are read from all it holds.
The word says a page's bars too, so a bar and the inset touching it show one
look. A word turned, come or gone is
heard at once - the scrollers under its view show their edges again, and the
bars with them.

A scroller's edges are worked out from one origin, the edge of its window
(`MountedElement.scrollEdges`): each chain reaching it gives, with what it
keeps clear, the surfaces it stands over each edge - its room's bars where it
is a room's chain, each band from the outer edge of its ground to the inner
edge of its layer - as far in from the window's edge as they stand
(`ScrollEdgeSurfaces`), and a room no chain keeps clear gives its own bars. A
surface beside the window ends at its edge and stands from as far out as it
reaches, less than nothing. The rows rest by what the scroller keeps clear on
that side - or, where the host pads it itself and no number is told, by the
room's own space (`padsItsScrollerItself`, the Web's page) - and stand where
it scrolled to. Bars 60 deep and a heading 30 below
them make one ground 90 deep, its line at 90; a heading 16 below that one,
a second ground. A scroller shows its edges where they turn and nowhere else
(`scrollEdgesTurned`, `NativeElement.showScrollEdges`): a chain or its room
keeping it clear otherwise, its rows standing elsewhere - a scroll, or a
shorter list or a keyboard leaving them elsewhere with no scroll of their own,
which every host tells as it tells a scroll (`scrollEdgesChanged`) - or a word
on its edges turned, which shows the edge alone and lays nothing out. The
scroller hears its edges before its insets hear their grounds, so a toolkit
drawing the ground itself has its layers named by then. It
follows its scrolling by a follower of its own, which nothing it keeps clear
lets go of: an edge beside it keeps nothing clear.

An inset draws its own ground (`InsetGround`, `NativeElement.showGround`),
under its layer and over what passes there. Insets touching one another draw
one, by the innermost of them - its layer stands under the others - out to a
bar outside them, which draws its own: a heading 30 and a heading 20 right
below it, one 50 deep; 16 apart, one each, the edge's line along the lower
alone (`InsetGround.lineFrame`), which a host stands over the inset, as an
opaque heading would hide one under it. The ground takes its page's hue
(`InsetGround.hue`), as the page's bars take theirs, and shows again as the
background of the page, its arrangement or its window turns
(`pageGroundTurned`). A layer is told as its ground comes, turns or goes, and
none for `.none`. What passes under is told by where things stand, not by what the
content ignores: a heading whose spacing of -10 stands it over its rows draws
its ground at rest, and content that scrolls not at all stands under every
inset reaching over it (`stillSurfaces`).

Each host draws the ground as its toolkit stands a bar over content:

- UIKit draws a scroller's edge itself, by the scroller's own edge effect
  under every view an interaction names as standing over it: the scroller
  names the layers over each of its edges (`UIKitScrollEdges`,
  `MountedElement.insetLayers(over:)`) and shows the look, and the layers
  draw nothing. Only over content that does not scroll does a layer draw a
  blur of its own (`UIKitInsetGround`), told again as a scroller comes to
  pass under it or goes.
- AppKit and the Web draw the blur their pages' bars draw, in
  `InsetGround.tint`'s share of the page's hue, and a line along a hard
  edge alone (`AppKitInsetGround`, `WebInsetGround`). A bar's edge says the
  hue its ground takes, as an inset's ground does (`BarEdge.hue`), so both
  turn with the page's background, told again with no scroll; a popover's say
  none and stand on the platform's own surface.
- Android and WinUI, whose bars show a divider for either look, stand
  the theme's divider along the edge; the ground is the page's color on
  Android, which blurs nothing behind a view (`AndroidInsetGround`), and the
  in-app acrylic on Windows (`WinUIInsetGround`). A tinted inset uses one
  acrylic brush over the content. A second acrylic underneath would give
  the blur a gray background. WinUI uses an opaque tint color, so the
  brush takes the tint blended with the blur's base color (`HostMaterial.painted`).
  The original alpha scales the tint's strength. Clearing the local brush
  restores the theme's brush through the border's style.
- GTK draws in the layer itself what libadwaita gives a raised bar: the
  header bar's color, and past its inner side the bar's shadow, or its border
  for a hard edge (`GTKInsetGround`).

The ground and its line are the host's, never the layer's children: they stand
beneath and over them whatever order the layer draws those in, take no input,
and are made with the first ground the layer shows.
