# Items

An ItemsView is a StateUI layout holding WinUI's own `ItemsView`, its
source an observable vector of the list's identities and its item template
an element factory of the relay's: each entry's cell is a panel of the
host's, stood in an `ItemContainer`, holding the entry's subtree it asks the
tree for through the host layer's `ItemHolders` ([items](../../host/items.md)).
WinUI scrolls, reuses its containers, selects and tells Narrator.
The list is a room: it asks for none, and stands where its layout puts it
([its room](#its-room)).

The factory's `GetElement` and `RecycleElement` are the host layer's `hold`
and `endShowing` ([one cell an entry](../../host/items.md#one-cell-an-entry)).
WinUI asks for a cell again for an entry it shows again, so nothing stands
for `show`. The relay keeps every container it made for the list's life -
each is put aside and taken again by its kind - so the host keeps each cell
for as long as the list stands. WinUI's container cannot refuse to be
selected, so a header or a footer can be: such a selection is not the user's,
and the list shows the tree's selection again; opening one is heard by nobody.

Horizontal rows anchor scrolling at the center of the viewport.
An anchor on the leading edge can cause WinUI to recycle and request
the same variable-width cell repeatedly as it crosses that edge, ending
in a XAML layout cycle. Vertical lists and grids keep their original anchor.

A list is a vertical `StackLayout`, a row a horizontal one, `spacing` apart,
and a grid the relay's own `VirtualizingLayout` ([a grid's
rows](#a-grids-rows)). WinUI's lists know no sections: a header or a footer
stands among the items, in a grid in a cell of its own, and a grid gives every
item the first one's height.

In multiple selection, the native checkbox marks selected items. A
vertical list sets `ItemContainerCheckboxVerticalAlignment` to center the
mark in each row. A grid or horizontal strip uses the theme's placement. The
list supplies transparent selection border brushes in its light and dark
theme dictionaries. Focus and high contrast keep the system's indicators.
Leaving multiple selection removes the local brushes.

The selection is WinUI's own - none, one or many - told back in the list's
order; what the host selects is told nobody. A click opens an item, and
Return the selected one ([a click and a key](#a-click-and-a-key)). What stands in
view is told as the scroller's view changes and as its extent does: entries
changed stand in view only once laid out, and the view may not move at all -
a list cut short under a view standing past its new end is brought back by
WinUI a moment later, and no view change says it. The list hands out its
`ScrollView` once loaded, and WinUI loads the list again each time it comes
back into the window - its tab selected again - so the handlers hang on each
scroller once, or every return would add a pair and tell the same view again
for each.

The relay carries the selection as a count and an array of strings: an empty
identity still occupies one entry, and a line feed is part of its identity.
Native strings own the callback's pointers until it returns; Swift copies
the strings in that callback. Reading the native selection uses its count and
one identity at each index, through the same boundary without separators.

## A click and a key

`ItemsView` would invoke an item by a tap where it selects none and by a
double tap where it selects, and by Enter on any item
(`ItemsView::CanRaiseItemInvoked`, `ItemContainer::OnTapped`, `OnKeyDown`);
its container selects as a click is let go and follows the keyboard's
focus with a selection of one. The container invokes on a tap or a double
tap only where nothing took it, so the cell takes both: the relay hears a
cell's `Tapped` as a run of one and its `DoubleTapped` as a run's second,
and the host opens what the click left selected (`ItemsTap.opens`). The cell
is hit across its whole room - painted clear, as a layout taking its empty
space is - and a tap on a control inside it, a button or a field, is the
control's and opens nothing. Return
alone on a container holding the keyboard is the list's, taken in the
list's `PreviewKeyDown` before the container has it: the selected item of a
list selecting one opens (`ItemsKey`). `ItemInvoked` still comes from
Narrator's invoke, which opens the item; Space stays WinUI's own.

## Scrolling to an item

The list brings an item where the alignment says by its own
`StartBringItemIntoView`, gliding unless the user asks for less motion. Its
container is realized at the first layout after - the item's cell shows it -
before the list moves, so neither that layout nor an idle scroller says the
item stands. The scroller names the scroll it takes for the bring
(`BringingIntoView`, a correlation id) and ends it (`ScrollCompleted`, the same
id) - for a far item it jumps, for a near one it glides, and an item standing
already still takes a scroll of no distance. The relay tells the host as the
last scroll named since the program's bring ends (`itemsBrought`); the host
layer lets the item go and answers the scroll's caller then, or as the
entries of the cells around it come
([scrolling to an item](../../host/items.md#scrolling-to-an-item)). The host
never brings the same item again to stand it from measured cells: a second
bring asked before the first lands left the list where the item was not even
built. So a room that turns while a bring is under way - the list becoming
its page's scroller, a bar growing over it - asks no bring: the view notes it
(`standOwed`), and as the bring ends (`brought`) it brings the item once more,
in the room the list has now, letting it go only as that one ends. A bring
the user takes over ends the wait (`userScrolled`). A bring asked before the list's first frames are composed - a list just
loaded - takes a scroll that ends where it began: the relay compares where the
scroll ended with where `BringingIntoView` said it would stand, within the
scroller's reach, and asks the bring again, unanimated, at most three times.

A list that leaves the tree in a glide ends it by a scroll of nothing
(`ScrollBy(0, 0)`, unanimated, snap points ignored). The offsets the thread reads are
the last it heard, behind the compositor by as long as the thread was busy, so a
scroll to them would throw the list back in sight of the user. A scroll minding snap
points, the default, is worked out from those offsets too, however it is asked for;
ignoring them, it is handed to the compositor as a step from where the list stands.

WinUI brings an item within its scroller's whole viewport, under what stands
over the list too. So each container hears the request before the scroller
does (`BringIntoViewRequested`) and widens the place asked for by what the list
keeps clear at each end (`ItemsView.Padding`): the item then stands where every
alignment says in the room the bars and the insets leave, the program bringing
it or the keyboard moving to it.

## Its room

WinUI's `ScrollView`, the one an `ItemsView` holds, takes its viewport from
the room it is MEASURED in, not the one it is arranged in: measured with no
room the way it scrolls - as a ScrollView's `ScrollViewer` is
([scrolling](layout.md#scrolling)) - it stands 400 tall with a viewport of
0 and realizes one item; measured with no bound it asks for its items'
length and stands that tall. So the list is measured in exactly the room it
is placed in, as it is placed, and in that room again at every measure
after; before it stands anywhere it is not measured. Measured in none, WinUI
still realizes a cell and measures it no wider than nothing - its words a
letter a line - and keeps that height in its estimate of the list's extent,
which then moves under a scroll the program asks for.

The list a page scrolls by tells where it stands as its view or its extent
changes, so a bar beside the page shows its line while items go on
past it ([a bar at the foot](../../host/layout.md#a-bar-at-the-foot)). Where
it stood at its end as its room turns, its view moves on to its end,
unanimated ([a scroller's
end](../../host/layout.md#a-scrollers-end)). A rail beside it turns only the
list's padding, and WinUI arranges no view whose own place stands, so the host
asks for the arrangement itself.

## A grid's rows

A grid is a layout of the relay's (`ItemsGrid`), WinUI's own way to give an
`ItemsView` one: as many columns as the host layer counts in the width
(`ItemsGridArithmetic`), sharing it, and rows as tall as the first item. An item
stands by its place among the items alone - its row and its column worked out
from its index - so the items realized are those of the rows in view, and the
list's extent is exact however far it has scrolled. The first item is laid out in
every pass beside them, wherever the list is scrolled, and with no bound on its
height: it is how tall every row stands, and WinUI measures the grid again as it
grows or shrinks - a caption switched on, larger text. A hidden item takes no
room and keeps its place empty, so the first item that takes some says it; with
none, the rows stand as they last did.

WinUI's `UniformGridLayout` lays its rows out from an anchor instead: the item
the scroller holds on to, the one brought into view, or the last of all where
the room grew past the rows it reaches. As the columns turn it begins a row with
that item, though its place is another column's, and every row above follows it -
until the first item is realized again and the grid jumps. Turning the
scroller's anchoring off does not help: `ItemsView` turns it on again as it
brings an item.

An item brought into view from out of it is realized where it stands
(`RecommendedAnchorIndex`), beside the rows in view, for the scroller to move
there.

The rows in view are those WinUI asks for and those the scroller shows, read
from it. WinUI's repeater hears of no other view while a scroll it saw starting
is under way, and never asks again: a grid whose columns turn meanwhile, as a
window's edge is dragged, would stand empty at its end. A view moved to a row
that is not laid out asks for the layout.

## A cell

A cell is a StateUI panel WinUI places, so it answers WinUI's measure with
the room its entry takes. A cell whose entry is still on its way keeps the
room the list's items last took ([a cell before its
entry](../../host/items.md#a-cell-before-its-entry)): WinUI estimates the
list's extent from the cells it measured, and a cell changing its size as its
entry comes would move the extent under the scroll. An entry whose size changes is measured
again by the cell holding it; the list's own size never follows its items.

## What Narrator reads

Narrator reads a row by its `ItemContainer`'s name alone - with none given it
says "ItemContainer" - so each row is named by what its entry says, the host
layer's words for it (`spokenWords`, [what assistive technology
meets](../../host/tree.md#what-assistive-technology-meets)), and named again
whenever its cell is arranged saying something else.

## Changes wait for the list

WinUI asks for cells while it measures, and a cell asked for makes the tree
render at once - where the entries, the layout or the selection may change. The
relay applies what the host says at once when it can, and otherwise once the
list is done asking, in the order said, from the UI thread's queue.
