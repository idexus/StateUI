# Layout on the Web

The Web host lays out with the browser's own layout: CSS places every element,
measuring its words and pictures itself. StateUI's semantics of a layout - a
child's slot, its margin, its alignments, its stated sizes and their bounds
([layout](../../host/layout.md)) - are written as each element's CSS, so the
browser places a child where the host layer's arithmetic would.

## A layout is the browser's

A stack is a flexbox along its axis, its spacing the flexbox's gap along that
axis and its padding the element's own. A page, and the window's room, is a grid of one
cell that its one child stands in. A child of a stack takes its natural size
along the stack and does not shrink: a stack offers its children no less than
they need, as the host layer's stack does - but for a label in a row stating
no width of its own, which gives up its words' width where the row is short
of room, and a spacer or a child that grows, which takes a share of the room
the others leave (below).

A grid uses `place-content: start` on both axes. With the browser's default
alignment, an `auto` track takes a share of the unused space. StateUI keeps
automatic rows and columns at their content size even when a scroll view
offers a larger viewport. Proportional tracks divide the remaining space.

The browser resizes a grid within a range of widths without a change of
CSS tracks or cells. The host intersects the intervals selected by the track
and cell rules at the inner width. It keeps the actual width on every resize,
including within that interval, so a replacement rule takes effect at the
right width. Crossing a boundary or changing the rules rebuilds the interval.

## A row that wraps

A row that wraps is a flexbox that wraps (`flex-wrap: wrap`): the browser
breaks it into lines at its children's natural widths, as the host layer's
arithmetic does ([a row that wraps](../../host/layout.md#a-row-that-wraps)),
its lines the row's line spacing apart (`row-gap`) - the spacing along a row
being `column-gap`, so the two never overwrite each other - and standing from
its top (`align-content: flex-start`) rather than stretched over a taller
room. Each line stands across the row as the row's line alignment says
(`justify-content`: `center`, `flex-end`), and a growing child fills its line
all the same. A label wider than its line stands alone on it and shrinks to it,
and a spacer grows into what its line leaves, as elsewhere.

## A split and its dividers

A split measures its panes in the browser and gives their sizes to the common
split arithmetic. Each pane has a persistent scrolling viewport. A child with
a minimum wider than a fixed pane can scroll within it while its neighbor
keeps its place. The split itself scrolls when the combined slots extend
beyond the available room. A child placed in its panel's frame stands in it
whatever least its own look gives it - an editor's lines - as a platform's
view in a pane does, so nothing of it stands past the split. Frames inside those viewports are physical. The
child retains its reading direction and the right-to-left viewport opens at
its aligned edge.

A pane the arrangement has no place for stands `hidden`, which takes its
boxes away, and a view under it would measure nothing - a tab or a panel's
tools hidden for want of room would never stand again. A view's own size is
read with every hidden holder above it shown for the read alone, as each
toolkit measures a view whatever its holder shows.

An adjustable divider participates in the page's keyboard focus order. Its
DOM element has the separator role, names the pane it controls, and exposes
its orientation, value and limits to assistive technology. A custom drawing
is inert and clipped inside the same pointer target as the standard rule.
A pointer drag places the existing viewports directly under the hand. Other
layout changes use their ordinary traveling places.

## A child's place

A layout writes each child's place as the child's own CSS: its margin - below
nothing too, which shifts the child as it does on every host - its
width and height, their least and most, and its alignment across its slot -
in a grid's cell along both axes. Start, center and end are CSS's start,
center and end; a filling child stretches, unless a stated or a most size
stops it short of its slot, when it stands in the middle, as the host layer
places it - one its most stops takes the slot's length within its margin as
its width or height, which its most bounds: CSS's middle is a box's own size,
which would stand a filling shape at nothing. The least size a control's look gives it - a button's, a
field's, a slider's - is its own size, and yields where the tree states a
size or a most, where the child fills its slot and in an area: CSS's least
wins over a stated size, so a button stated 30 high stood 36. A label in a
row stating no width of its own shrinks by its natural width down to the
least it states, nothing where it states none (`flex: 0 1 auto`, `min-width`
that least, else `0`), so a row short of room takes it from its
words as the host layer's arithmetic does elsewhere (host/layout.md, a row
short of room); a spacer, or a child that grows along the stack and states no
length there, takes an equal share of the room its siblings leave
(`flex: 1 1 0`); every other child of a stack keeps its own (`flex: none`). A hidden child
is `hidden`, which takes it out of the layout: it takes no room and no
spacing.

## A spacer's preferred length

A spacer asking a preferred length along its stack states it as its width in
a row, its height in a column: an intrinsic size - a row measured by its
children, `fit-content` or `inline-flex` - reads a stated size, never a flex
basis. Its flex basis is that size (`flex: 1 … auto`), so in room it grows
from it by the same increment as every other spacer, which the browser adds
alike to every basis, and its least is written, `0` where it states none.
Short of room the browser takes room from each child in proportion to its
shrink factor times its basis: a spacer's factor is a billion
(`WebLayoutView.givesWayFirst`), so spacers give their preferred lengths back
in proportion to them, down to their least, while the row's words lose less
than a millionth of a point - none the browser draws - and only then the
words shrink. A row that wraps breaks its lines at the spacer's preferred
length. WebKit and Chrome give the host layer's numbers to 1/64 of a point
([a spacer](../../host/layout.md#a-spacer)).

## A child's area

A ZStack is one cell its children share; a child naming an area stands out
of the flow (`position: absolute`) in the box the area names: its four edges
are insets from the room's - `left`, `top`, `right`, `bottom`, in points or
in shares of the room within its padding, below nothing too, so an area may
reach past the room's corner. In that box the child stands as in any slot,
by its own size and alignments - the browser aligns an absolutely placed box
within its insets (`justify-self`, `align-self`) - and no larger than the
box within its margin, its most and its least bounded by it, as the host layer places it
(`ZStackArithmetic.places`). A filling child takes the box's length within
its margin as its width or height, which its most bounds, in its middle: the
browser stretches an absolutely placed control - a `select`, an `input` - no
narrower than its own size, and centers a box at its own size. Right to left the box is turned about the
room's middle: its start inset is the room's right, and the ZStack stands
its children again as it turns. A run's place writes over the box, and
takes the foot's inset away.

## A view only measured

A layout choosing among variants measures each and stands one
(`Placement.measureOnly` for the rest). The browser measures only a box it
lays out, and an element hidden by `hidden` - `display: none` - has none: it
measures nothing, and a choice made by its size goes wrong. So a view only
measured keeps its box and is hidden by `visibility: hidden` instead
(`data-measured-only`), everything in it hidden with it - a descendant whose
own rule shows it, a running ring, would paint through an inherited
`hidden` - which also takes it out of the pointer's reach, of
the keyboard's focus and of the accessibility tree; a view the application
hides still goes by `hidden`, taking no room.

## A view's own size

A view's own size is read off the page (`read_fitting`): laid out for the read
alone with its content's width and height, within the bounds offered, its own
style standing again after. Its height is said by name, `max-content`: left to
the browser, a view in a layout's cell is stretched to the cell. A view at a
place of its own - an inset, a card of a layout's - is read with no height and no
lower edge said instead, which is its content's height too: Safari takes a height
said by name there for the whole height of what holds it, and a foot measured so
covered the page above it.

## A layout measured by its program

A layout its program sizes stands in a size-contained box, its size written on
the box once the program says it (`contain-intrinsic-size`): the page measures
such a box as nothing until then. So a layout measured by another layout's
program answers by its own program - its padding and stated sizes around what
the program says - never by the page; and a size written anew tells the
program placing it that its view measures otherwise
(`MountedElement.viewsSizedAnew`), and that program writes its own size anew
at once: its placements may stand as they were, so nothing else would write
it. The trap is a layout in a layout: measured by the page, the inner box
answered nothing, the outer stood 0 high from its first frame and never heard
the inner's size come; then, its words grown, the inner wrote its new size,
the outer measured it again and wrote nothing, standing at the old height
with the inner cut to it (`WebNestedLayoutTests`).

## A change inside a child

An element named by a patch only for what changed below it - an ItemsView's
batch names every element from the application down - places, reads and
writes nothing of its own: where nothing of its own changed and no child moved
(`childrenNeedArranging`, host/tree.md#a-patch-arranges-what-moved), its
`applied` leaves its layout's places, the places read before a travel and its
tabs' titles as they stand, and only hears the user's input again.

## Children in order

The document holds a layout's children in the order they are read, which is the
order written but for an inset ([the order an inset is read
in](../../host/layout.md#the-order-an-inset-is-read-in)): Tab and a screen
reader follow the document.

A layout whose children changed stands each in its place in turn, from the
first: each is put at its index, moving from wherever it stood, and one
already there stays. After the first `n` steps the first `n` elements are the
first `n` children, so the order is right however it was before. Asking which
child stood at an index before a move is the trap: the moves before it in the
same pass shift the elements, and three children turned about - `[a, b, c]`
to `[c, b, a]` - stand `[c, a, b]`.

The element holding the keyboard or a pointer is never the one moved: a
browser takes the keyboard from an element as it leaves its place, and may let
go of a pointer captured to it - a move removes the element first, and
removing it ends its capture; Chromium keeps the capture, Safari on iOS lets
the view go. A field would lose the keyboard to a reorder, and an icon the hand
drags back over the ones before it would stop following the hand. What stands
between its index and it moves past it instead, in order, which leaves the same
order. The relay knows the element it last captured a pointer to and asks the
browser whether it still holds it.

## Places that travel

A stack's, a grid's and a ZStack's children travel to their places by the
host layer's layout motion (`TravelingPlaces`, `TravelingLayouts`): what the
layout says - travel, arrive, fade in as it joins - is the host layer's; the
browser only lays out. So the places are read around each call from the page.
Before a change - a patch reaching an element, an element leaving, a view
hidden or shown, a direction turned, a bound member choosing a child's place
anew on a frame - the children standing in the followed layouts from that
view up to the page's root are read where the browser laid them out
(`WebPlacements.beforeChange(along:)`), each layout once a call: a change
moves its own layouts' children, and a patch is applied from the children
up, so a layout is read before any change below it. A layout elsewhere on
the page is not read - reading every one before each call cost a page of
icons most of its patch. Once the call's changes are all in, each layout the
call arranged is read again - and where it arranged any, a child come, gone,
shown or hidden, so is each layout read above the change, as one the change
reached: the browser stands a change's room at its end at once - a child gone
leaves the flow - so a layout above it would stand its children at their ends
while the changed one's travel, where a toolkit's layout follows what it holds
and the parent of a stack losing a row shrinks on the way on every host. A
change inside a child arranges none, and its box stands at once. The host
layer's motion takes each child from where it stood to where it now stands,
under its own layout's motion. Each read is one call to the
page, of the children's places in their layout from its own layout -
`offsetLeft`, `offsetTop` and their size, which no transform moves. The size
is the computed one, a fraction of a pixel included: `offsetWidth` rounds to
a whole pixel, and words a place bound for 82 when they need 82.1 break onto
a second line for the last frames of its travel. A child standing its words in
a frame on the way is read with them standing by themselves (`withOwnWords`):
the browser lays a box out at the width of the frame in it, so words changed
on the way - a count rising every frame - would be read, and laid out, in the
last words' frame, a line or more taller.

A child is drawn where its place stands on the way: moved from where the
browser lays it out by a translation before its own transform, and sized as
the place passes through, its end margins making up the rest of its slot -
so the room it takes in its layout is its slot's from the first frame, and
everything around it stands where it is going. A size within half a pixel of
the slot's is the slot's: the host layer holds a box's words as they stand
while its size travels that little, and words in a box a fraction narrower
than they are break onto a second line on a dense screen - a count's words,
one digit for another. A view laying out words
stands them in the frame the host layer gives it - laid out where its place
is bound, the box cutting them on the way
([words on the way](../../host/motion.md#words-on-the-way)). Measured inside
that frame, a text answers the box's width as its words' - their element is
the frame's width, its margins the frame's place - so the words are read out
of it (`withOwnWords`). At rest the view's own CSS stands again.

Moved views are drawn once in their creation order (`WebDOMView.serial`),
which remains stable when the relay reuses a released element's number.
Overridden CSS properties are restored in name order. Both steps use the
frames and style values already held, with no further layout reads.

The trap: the place a child sets out from must be read before anything
moves it. Read after the call's changes, every child already stands at its
new place and nothing travels; read from a measurement kept since the last
change, a child the browser moved meanwhile - an image arriving, the room
resized - sets out from where it no longer is.

## A view kept as it leaves

A stack, a grid and a ZStack keep a child that left
([a view kept as it leaves](../../host/tree.md#a-view-kept-as-it-leaves)).
The browser places their children by flow, so a view that only stayed in
the element would go on taking its room. As its holder is arranged without
it, the relay stands it out of the flow where it is drawn
(`stateui_web_stand_out`): `position: absolute`, at the size it was laid
out, and at the corner that draws it where it stood.

That corner is measured, never worked out. Which ancestor an absolute
position is counted from depends on what stands above - a positioned
element, one a traveling place moves, a grid's area - and a difference of
two rectangles on the screen is scaled by a scaled ancestor. So the element
is put at nought and at a hundred pixels, and the two rectangles it is drawn
in say how far a pixel of its position moves it on the screen, across and
down; where it was drawn before follows from that. Three reads, once a
view.

It stands so until its release: `pointer-events: none`, `inert` and
`aria-hidden`, so nothing is pressed, focused or met in it or under it, and
the numbers of its exit - opacity, a move, a scale - reach it as any frame's
do. Its z-index stands it after the view it stood after, the layout told
the mounts of those it keeps
([drawing order](../../host/layout.md#drawing-order)). The element's
deactivation leaves its views on the page where it `staysDrawn`; its release (`releasePresentation`) lets each of them go, the
kept one and everything under it, and the element is off the page with its
number.

The trap is standing it out after its holder's children moved: the flow has
closed over its place by then, and it would be drawn where its sibling now
stands. It is stood out first, as the holder's arrangement begins.

## A placing run

A ZStack whose children a placing run stands - a layout program's - stands each
where the run says - and writes only what moved: each view keeps the place
the run last stood it at (`placedByRun`), its fixed styles written as the
run takes it and its size as it changes, since numbers made words for 48
views every frame cost a browser running WebAssembly with no compiler most
of the frame. What each child states of its own place - its margin, sizes,
alignment, cell - is read when first wanted and kept until the children are
set again (`setItems` takes a reader a child), so a child the run places never
reads it: a new order of 48 icons read 48 children's sixteen values for
nothing. Each stands absolutely, its corner at the layout's and moved to its
place by a `translate` before its matrix, its own layer (`will-change:
transform`) - a run moves its views every frame, and a move the browser
composes is drawn without laying the page out again, where a `left` and a
`top` written each frame laid out and painted every card, which a tablet's
browser could not keep up with. A run standing right to left stands each
view at the layout's right corner and moves it left as far as the run wrote
it right - the mirror of its place, with no read of the room (host/layout.md,
right to left). In its rectangle, unbounded by its slot - a
room lower than a card makes the run scale the card, and a slot's
`max-height` would squash it instead - drawn with the child's own
transform under the run's (`HostDrawingTransform.under`), and as
transparent as the run says over what the author wrote of its opacity. The
run's place counts the child's margins already, so a child the run takes
drops its CSS margins and leasts, which a child placed in the flow again
writes back - the run let go first, so its own opacity alone is drawn, and the
run's absolute position, corner and move with it, whether the flow takes it
again or an inset chain's box: one step lets go of every outer place - a run's,
a chain's, a split's panel's, an area's where the new layout is no ZStack
(`standInTheFlow`) - and a view going to another layout leaves with nothing of the
one before (`leaveLayout`): `grid-area` writes a row and a column too, an inset
beside a new corner pulls the view aside, a slot of the old layout would set its
travel out from there. And a
layered layout keeps the relative box its own children stand in. A chain's
box stands where its place says, left of or above its room too - content
whose margins pull it out of its holder. The matrix turns and scales the child about the middle of the place
the run gives it, so it is written again whenever that place's size changes,
not only its turn: a run worked out before its room was measured - a card half
a point wide - leaves nothing of itself behind once the next one sizes it. A ZStack draws its children back to front in the run's order
(`DrawingOrderArithmetic`) - each child, placed or not, takes its
z-index from it - so a child the run places never rises over a later one it
places none of. A stack writes a z-index only while a shared entry carries
one of its children in front, and takes it away as that one lands. A grid, whose children share a cell, draws them back to front
in their order by the same z-index: the browser draws what stands out of the
page's flow after what stands in it, so a shape - positioned to hold its
drawing - would else stand over every later child in its cell. A child placed in its area again, with no run, takes back
its own opacity: the run's drawn opacity gives way to it, and a placing never
clears it - a ZStack child at opacity nought, a row's hidden press light,
would otherwise stand lit each time its row's look changes under the pointer.
A card the run places - a grid of its face and its shade - wears the run's
shade on its second layer, as every host does: drawn whole, the shade - a
black card in its corners - shows at the face's edges, and the more as a
press shrinks the face.

## Scrolling

A ScrollView is the browser's own scrolling over one document, as tall as its
content and at least as tall as the view along the ways it scrolls, as wide
as the view across them: a track of `minmax(max-content, 1fr)`. A track of
`minmax(100%, max-content)` is the trap - a grid track grows to its maximum
only into room left over, so content wider than the view stands centered over
both its edges. The view's defaults - down, with its bars - stand from its
making, as an applier runs only for a member the tree states.

### A scroller's own size

What a scroller keeps clear - of an inset over it, of its page's bars - is no
padding but a track of its grid on that side, `calc(30px + 0%)`, the document's
own track between them. The browser takes a track with a percentage for `auto`
as it works out a box from its content, so an empty one counts for nothing in
the scroller's own size, and lays it out at its whole length once the box
stands: the document starts clear of the top and scrolls clear of the foot
([scrolling](../../host/layout.md#scrolling)). As padding it would stand in
the size a stack gives the scroller, which would keep it after the content no
longer reached under the band. A track is no padding to a browser that anchors a scroller's rows, either: Chrome
keeps rows in place as a track over them grows, moving the offset by as much and
raising a `scroll` read as the user's, where a padding's change moves nothing - so a
scroller anchors none (`overflow-anchor: none`), its offset counted from its first
content clear as on every host. Several children stand one below another, each
in a row of its own between the two. A list, which has no size of its own along
the way it scrolls, takes it as padding.

Bars always shown are `overflow: scroll`, standing whether or not there is
anything to scroll to; bars never shown are hidden by the page's style.

The scroll binding counts horizontal distance from the left. In a right-to-left
scroller, the browser counts from the right and its `scrollLeft` is nonpositive.
A write subtracts the horizontal reach. Readback and user reports use the same
positive offset as the viewport in a collected frame set. The first layout
distinguishes an explicit zero from an unbound scroller resting at the right.

The user's movement is the host layer's (`UserScroll`): each `scroll` the
page raises moves it, a pointer down holds it, and the display's frames report
where it went and that it came to rest. An offset the tree writes moves the
element as the host layer's rule says (`ScrollerOffset`) - at once where
the browser laid it out or it scrolls neither way, else at its first layout,
which its size observer tells - and the `scroll` the element raises for it is
no movement of the user's: it is taken where it stands, not reported back. Where it stands
is read back once written - the browser stops an offset past the end at the
end, and its `scroll` says that end - and the `scroll` within half a point of
it is the program's move arriving; an offset that moved nothing raises no
`scroll`, so nothing waits for one
([where a scroller stands](../../host/layout.md#where-a-scroller-stands)).

A scroller keeps the user's scrolling to itself only along the ways it
scrolls (`overscroll-behavior-x`, `-y`): reaching its end there, the page
around it does not scroll on. Across them the scrolling goes on to the
scroller around it - a listing scrolling across lets a wheel or a finger
moving down scroll the page it stands in. Kept both ways, a listing across a
page stopped the page under every swipe over it. A list of items keeps the
same rule.

The page itself never bounces (`overscroll-behavior: none` on the document).
The window stands over the browser's, so a finger pulling past a view that
does not scroll - a short list - would pull the browser's page after it, in
Safari and in an application added to the home screen alike; let go, the page
springs back, and the next tap only stops it.

## Where a view stands

A view the tree reads where it stands says so as soon as the page laid it
out - at the end of the call from the page that changed it, the layout read
then, and again when its `ResizeObserver` tells it moved, which the browser
does before it draws - and after a display frame that wrote a value or a
scroll: its box in its layout parent's content - a parent that scrolls
adding how far it scrolled, so a child's place there stays as it scrolls -
its corner in the page, and that
corner from [where its page's safe area
begins](../../host/runtime.md#where-the-safe-area-begins) (`MountedElement.frameNumbers`). What
the report changes is rendered in the same call, so a page sized by its own
frame - the Gallery's tabs - never stands a frame at no width. A view the
browser lays out nowhere - a covered page - says nothing. The trap: a
padding, a spacing or a track on its way moves a child without resizing it,
which no observer of the page tells - so every frame that wrote something
counts as laid out.

A view whose place travels says where the place stands now
(`WebElement.placeStanding`), not its slot: the browser lays it out where it
is going all the while and the host draws it moved
([places that travel](#places-that-travel)), so the slot alone would say a
place already come to beside a corner still on its way. The host layer makes
the two rectangles of a place and a corner read at one moment
([two rectangles](../../host/runtime.md#two-rectangles)).

The trap is a view a run stands ([a placing run](#a-placing-run)). The
browser lays it out at its layout's corner and draws its place as a move, so
its box in the layout says nothing of the place: read so, a card a deck draws
at half its size, kept as it leaves, was drawn from a shared presentation as
far off as its place - fifty points
(`View/Layout.aViewItDrawsSmallerGoesAlongAsItIsDrawn`). A view a run
stands says the run's place - right to left, that place turned about the
middle of the room the run was given, the one read where a report asks for it
(host/layout.md, right to left). Its box as laid out stands every view a run
stands right to left at the room's right corner: read so, with the corner
worked out from the place, the two views of a mirrored run said they stood
as one (`Layout.mirroredRightToLeftItsViewsStandTurnedAboutItsMiddle`).

A view observes its size once (`WebDOMView.followSize`): its box drawn again
where a gradient is in it, its drawing - a shape's, a canvas's - and its
frame read all follow that one observer, for the page keeps one an element,
and a second would take the first's place. The observer's listener is the
view's, let go of as it leaves, as every listener a view hangs on the page
is - its cells' nearness included.

## Values in CSS

Lengths are pixels, which CSS measures in the logical units StateUI's points
are. A number is written whole where it is whole and to a millionth where it
is not, its trailing noughts left off (`WebCSS.number`): worked out with whole
numbers, since a double's shortest spelling - the standard library's - is
long arithmetic a browser running WebAssembly with no compiler pays for every
number of every view a run moves each frame; a millionth of a pixel, or of a
matrix's turn over a thousand pixels, draws nothing apart. An inset's sides are CSS's logical sides: its leading side is the inline
start, so an element laid out right to left - `dir="rtl"` - turns its margin
and padding by itself. A color is `rgb()` in sRGB with its alpha. A box and a
shape draw a brush's gradient; a view's plain background, a run's and a bar's
take its first color.
