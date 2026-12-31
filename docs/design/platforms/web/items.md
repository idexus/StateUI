# Items on the Web

An ItemsView is a scroller over one cell for each of its entries, laid out by
the browser: a column down, a row across, or a grid of as many columns as fit
items at least the narrowest width - CSS's `auto-fill` over `minmax`, the
host layer's rule (`ItemsGridArithmetic`) in the browser's own terms - with a header
and a footer across the whole grid. What a cell holds, which entries the
tree builds and what the user selected are the host layer's (`ItemHolders`,
`ItemsTap`); the browser scrolls, and says which cells are near the view. The
list is a room: it asks for none (`contain: size`), and stands where its
layout puts it.

## A cell an entry

The page has no collection of its own that reuses its rows, so every entry
has a cell - an empty one costs a `<div>`. A cell holds its entry's subtree
while the browser says it is near the list's view - within half the view's
size before and after it (`IntersectionObserver`) - and lets it go as it goes
away; the tree builds the entries within reach of the cells held, and lets
the others go with its next render ([within
reach](../../host/items.md#within-reach)). A cell whose entry never came
keeps a row's room, 44 points; one that lets its entry go keeps the room the
entry took along the list's axis - its height down, its width across - so the
cells after it stand where they stood. A list whose layout turns gives every
cell its axis anew, and a room kept along the other goes.

The browser tells nearness once a frame, every cell it saw in one call, and
the cells take their entries together ([cells told
together](../../host/items.md#cells-told-together)). The cells going read
the room they keep before any of them changes: a read after another cell's
change makes the browser lay the whole list out for it.

The margin is the lead a fling has: a cell is told near a frame after it
came near, and shows its entry a frame after that, so a list moving faster
than about half the margin a frame shows the strip it reveals empty - half
the view holds a fling of 8 000 points a second. A wider margin holds more
cells, the reach grows with them, and each render builds that much more: the
whole view held a fling of 20 000 points a second, and made a frame without
a JIT a third longer.

The trap: the browser's own skipping of what is off screen
(`content-visibility: auto`, with a size kept for it) measures nearness
against the page's view, not the list's. Cells of no height all stand at
the top of the list, near that view, so none is ever skipped and none takes
the size kept for it: a thousand rows stood in 863 points.

## A tap

A tap on a cell, but for one on a control inside it, is the list's
(`ItemsTap`): it opens the item, or selects it as the list selects. A
finger's tap is its press's, each a run of its own; any other is the cell's
`click` - the pointer's, counted in its run by the event's `detail` as the
page counts a double-click, so the second click of one opens nothing; the
keyboard's or a screen reader's, a run of one. A counted click needs a
pointer press released over the same cell. A finger has already opened the
item on release. Cancellation, scrolling during a press and release
outside the cell leave no tap for a later click. A list
that selects is a listbox, each item an option, the selected ones marked
`aria-selected` and tinted in the accent color
([the selection highlight](../../host/items.md#the-selection-highlight)).

## A key

The list takes the keyboard (`tabindex` 0), as a desktop's own list does.
The relay hears an arrow up or down, or Enter, pressed alone on the list's
node itself - not on a control inside a row (`listKey`) - and the host
decides it (`ItemsKey`): Enter is the list's whole and opens the selected
item of a list selecting one, and an arrow moving a selection of one is
taken and brings the item into view, nearest. A sheet an item opened is the
browser's `<dialog>`, which gives the keyboard back to the list as it
closes.

Each option has a DOM ID derived from its cell's serial number. Reordering
the list keeps that ID, and the same record in two lists has separate IDs.
In single selection, `aria-activedescendant` names the selected option
while it belongs to the list. Clearing the selection or removing the item
clears the reference. A list left out of the accessibility tree gives up
its tab stop and its active descendant. Hiding the list alone still lets
assistive technology reach the controls inside it.

Keyboard focus stays on the list. In single selection the selected option
shows the focus outline inside its bounds, so it travels with the selection
and the scroller does not clip it. With no selection or with multiple
selection, the browser outlines the list itself.

## Scrolling to an item

An item scrolled to is scrolled to at once, and again as the cells near it
come and as their entries are built - after every batch of cells taking
their entries - while the host layer holds it ([scrolling
to an item](../../host/items.md#scrolling-to-an-item)) - a cell keeps a row's
room until its entry takes its own size. A wheel, a touch, a press or a key on
the list is the user taking it, and lets the item go. A scroll gliding there
would bring every cell it passed near the view, each would take its entry's
own size, and the item would stand elsewhere when the scroll arrived: row 500
of rows a little smaller than a row's room stood 47 rows away.


The list a page scrolls by keeps the bars over it clear as a ScrollView does
([the safe area](pages.md#the-safe-area)): their depth is its padding, so
its first and last items scroll out from under them, and its scroll padding
too, the region `scrollIntoView` aligns an item in - padding alone left an
item scrolled to the end under the bar at the foot.
## Scrolled

A list the user scrolls moves every item in the window, which no observer
of the page tells: each scroll of the list counts as laid out, so an item
whose frame the tree reads says where it now stands.
