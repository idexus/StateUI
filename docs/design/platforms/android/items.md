# Items

An ItemsView is AndroidX's `RecyclerView` in the relay's
`StateUIItemsView`, its adapter over the list's identities. The recycler
scrolls, reuses its cells and tells TalkBack; each cell holds one entry's
subtree, which it asks the tree for through the host layer's `ItemHolders`
([items](../../host/items.md)). The list is a room: it measures as wide as
it is offered and as tall as it is given, never by its items, so the
recycler never lays out every item to learn its size.

The adapter's bind, a cell attached to the window and a cell recycled are
the host layer's three moments, `hold`, `show` and `endShowing` ([one cell
an entry](../../host/items.md#one-cell-an-entry)): the recycler attaches a
cell it kept aside again without binding it. The relay keeps the identities
as the Swift view last gave them and hands the bound one over with each
call.

The recycler holds no selection of its own and hears a tap and nothing more,
so a tap on an item's cell goes to the host layer's rule
([a tap](../../host/items.md#a-tap)). A selected item is drawn on a band of
the theme's accent ([the selection highlight](../../host/items.md#the-selection-highlight)),
the cell activated; TalkBack hears it selected, or
checked where many may be selected. An item takes a touch - the theme's
ripple - only where a tap does something: where items may be selected, or
something hears one opened.

## The layout

A list is a vertical `LinearLayoutManager`, a row a horizontal one whose
cells are as tall as the row, and a grid a `GridLayoutManager` of the
columns the width holds. The recycler knows no sections, so the host layer
places every entry ([a collection without
sections](../../host/items.md#a-collection-without-sections)), spanning: the
span lookup gives each entry its columns, and an item decoration its room.
The columns are worked out from the width the list's layout gives it,
before the recycler lays its cells out in that width.

The trap is the room the recycler keeps for each cell it has laid out: another
count of columns asks for a layout and leaves that room as it was, so the cells
stand in the new columns with the old ones' room between them, until something
binds them again. The room is let go of with every placement written
(`invalidateItemDecorations`), the columns turned or not.

## Cut at its edges

A StateUI layout draws its children past its edges (`StateUIViewGroup`
clips none), and Android cuts a view off at its edges only where its parent
clips its children - so a recycler in a StateUI layout would show the cells
scrolled half out of it over the views around it. The list cuts them off
itself: its clip bounds are its own rectangle, set again as its size changes
- what a platform's own layout would do around it. A scroll view does the
same through the group it stands in.

## A cell

A cell is the relay's `StateUIItemCell`, a StateUI layout the recycler
measures and places, holding the entry's subtree as a page holds its child.
A cell whose entry is still on its way keeps the room the list's items last
took ([a cell before its entry](../../host/items.md#a-cell-before-its-entry)):
measured of nothing, every cell would fit in view at once and the recycler
would ask for every entry. An entry whose size changes is measured again by the cell
holding it; the list's own size never follows its items.

The recycler's pool keeps every cell it is given. A cell it dropped would
leave its Swift view behind, so the list owns each cell it made for as long
as it stands, and a cell whose view is still moving is recycled all the
same.

## Changes wait for the recycler

The recycler refuses a change to its items while it lays out or scrolls,
and a cell bound there makes the tree render at once - where the entries,
the layout or the selection may change. So the relay applies what the Swift
view says at once when it can, and otherwise once the recycler is done, in
the order said. The entries and their room change together, and the
changes are told as runs (`ItemsChanges.removedRuns`, `insertedRuns`),
animated unless the list was empty or motion is reduced. The items in view
are told once a scroll or a layout is over, never from inside the
recycler's scroll callback: a list that loads more there would change the
recycler while it scrolls. Where a change has items still moving to their
places, they are told once more as the recycler's animator is done.

## Scrolling to an item

With motion, an item laid out glides where the host layer's rule says
([scrolling to an item](../../host/items.md#scrolling-to-an-item)) by the
recycler's own glide over a distance, its length the recycler's. An item not
laid out yet - a message come a moment ago past the end - is laid out first,
the next layout reaching a room past the list's own each way, and glides
there the same; the recycler's smooth scroller, made to fly to a far
position, crosses a row in a frame. Only an item farther than that flies,
the smooth scroller asking the rule where it stands as it comes. Without, an item laid out
is moved there at once; one far off is brought to the start first and
stood where it was asked once the recycler has laid it out, found by its
identity then: entries changed meanwhile may stand it elsewhere, and it is
brought there anew, in a layout of its own - the recycler drops one asked for
while it lays out. A list the
recycler has not laid out yet - a scroll asked as it is made - has nowhere
to glide from: it stands the item as one far off is, motion or not.

The recycler tells the Swift view each time it rests laid out - its scroll
state idle, no glide flying, nothing waiting for a layout - while the view
holds an item the program scrolled to (`itemsAtRest`). The view stands it
again from the cells measured (`standItem`), and the host layer lets it go
and answers the scroll's caller once its cell shows its entry
([scrolling to an item](../../host/items.md#scrolling-to-an-item)); the
answer `false` ends the telling.

The smooth scroller crosses a row a frame, so a glide to an item a thousand
rows off would take seconds. An item farther than a screen's rows from those
in view is jumped to first - the list stands a screen short of it, on the side
it comes from - and glided to the rest of the way, as long as a near glide.

The list a page scrolls by keeps the bars over it clear as a ScrollView does
([a bar at the foot](../../host/layout.md#a-bar-at-the-foot)): the clearance
is the recycler's own padding, its items drawn through it, so its offsets and
its reach count from its first item clear. The page's bars stand beside it, and
the recycler lays out again from its first item as its room turns: where it
stood at its end, it scrolls on to its end ([a scroller's
end](../../host/layout.md#a-scrollers-end)). Its
reach is exact while its last item is laid out - the recycler's own range is an
estimate from the items it measured. It says where it stands as each scroll or
layout ends, so the bar's line shows while items go on past it. The recycler
fits an item scrolled to within its padding itself.
