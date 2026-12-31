# Items

An ItemsView is AppKit's collection view in a scroll view: a diffable data
source over the list's identities, one of its sections for each of the
list's, known by its name,
and a compositional layout. The host makes the view itself, since each cell asks the tree for
what it holds through the host layer's `ItemHolders`
([items](../../host/items.md)). AppKit scrolls, reuses its items, holds the
selection and tells VoiceOver about the items. The list is a room: nothing
inside it changes what its own layout measures.

The item provider, `willDisplay` and `didEndDisplaying` - of an item and of a
header or a footer - are the host layer's three moments, `hold`, `show` and
`endShowing` ([one cell an entry](../../host/items.md#one-cell-an-entry)).
The user's selection is the collection's own - none, one or many as the
tree says - told back in the list's order; what the tree selects is set
inside `ProgramWrite` and told nobody. A click opens an item, and Return the
selected one ([a click and a key](#a-click-and-a-key)). A selected item is drawn on a
rounded band of the platform's accent at a fifth of its strength, over the
page, as every host's list shows the user's selection; an item at rest draws
nothing, and the page shows through. The selected content color is the
accent at full strength, which stands as a block against a page of another
color.

## A click and a key

The collection selects as a click is let go, not as it is pressed: its
`mouseDown` returns at once and its `mouseUp` selects the item under it. So
`AppKitCollectionView` decides a click after `super.mouseUp`, where the
button is let go on the item it was pressed on, with the selection AppKit
just made: the host layer's `ItemsTap.opens` opens the item of a list
selecting none, the item the click left selected in a list selecting one,
and nothing in a list selecting many, past the first click of a run, or
where ⌘ took the item away ([a tap](../../host/items.md#a-tap)). The way a
click selects stays AppKit's own: it replaces a selection of many, ⌘ adds
or takes away, ⇧ extends.

Return - or Enter on the keypad - pressed alone while the collection holds
the keyboard is the list's (`ItemsKey`): it opens the selected item of a
list selecting one, and nothing else hears it; any other key goes on to
AppKit. The arrows are
AppKit's, which move the selection and bring it into view. The window
offers a key to its key equivalents before the view holding the keyboard,
so a button whose key is Return takes it first.

## The layout

A list is one full-width item under another, a row one item beside another
as tall as the list, scrolling across, and a grid a group of as many
columns as the width holds (`ItemsGridArithmetic`) sharing it, `spacing` apart both
ways. A section's header and footer are its supplementary views,
and the list's own header and footer each the one supplementary view of a
section of its own, which holds no items and is known by their identity:
AppKit takes the layout's own boundary views down while it animates a change
of the items and stands them again only once it ends, so a header the
layout held would vanish with every change. A new layout forgets the item classes
registered before it - the collection then refuses to make an item, "must
register a nib or a class for the identifier" - so the classes are
registered again each time the layout is set.

Every change of the records makes AppKit guess the height of each item out of
sight again, one added at the end too: the same offset is another item's then, six
rows on in a list of rows of three heights. So the list notes the first item in
sight as it takes the records and leaves it where it was at once, where the list
keeps its place or nothing up to the item changed (`ItemHolders.stands`). AppKit
measures on over the next frames, and a list keeping its place is brought back by
those too (`laterRecordsMoveItems`) - but not under a hand scrolling it, which it
would take back: each move of the user's gives up what is still on its way.

## A cell

A cell holds its entry's subtree in a single-child view, placed by the
layer's arithmetic, and answers AppKit's question for its size with what the
entry asks for: its height at the cell's width, or its width at the cell's
height in a row; a cell whose entry is still on its way keeps the size AppKit
estimated. AppKit tells a cell's view its size may have changed as it merely
places it, so the list measures the entry again only where it asks for
another size than its cell stands at, and invalidates that item alone: a
whole invalidation makes AppKit ask for every item again, and the measure
that follows loops until AppKit gives up on the window's constraint passes.
A cell stands a point long at least, so a hidden item's asks for a point:
asking for nought it would ask for another size than it stands at in every
pass, and the list would never rest.

The trap: a header or a footer said to be stale is placed again and not
measured - a compositional layout asks its view for a size once. The list
hands the layout the size the view asks for now, by the road AppKit takes
itself as it first measures one
(`invalidationContext(forPreferredLayoutAttributes:withOriginalAttributes:)`).

## A row to accessibility

Each cell stands in the list's accessibility tree as a group holding the
row's own elements, below the section AppKit puts between the collection
and its cells: VoiceOver reads a row's words, and a driver presses a row by
them. A row stands about eight levels below its window, so a reader that
stops shallower - `axtree` stops at six unless told - shows the cells as
empty groups.

## Scrolling to an item

AppKit's own scroll to an item goes by the sizes it estimated, and lands
short once the cells on the way are measured. Where the user asks for less
motion, `scrollTo` brings the item near first, lets the layout measure what
it shows, and then stands the clip view where the alignment says from the item's
frame as the layout holds it ([scrolling to an
item](../../host/items.md#scrolling-to-an-item)); otherwise the clip view
glides to where the alignment says from the frames the layout holds now, and
settles once more as it stops. The cells take their entries a turn later and
measure then, so while the host layer holds the item, every pass that brings
entries stands it again; a live scroll of the user's lets it go, and a glide a
later scroll took over stands nothing.


The list a page scrolls by keeps the bars over it clear as a ScrollView does
([a bar at the foot](../../host/layout.md#a-bar-at-the-foot)): the clearance
is its scroll view's content insets, AppKit's own guess turned off, its
offsets counted from its first item clear and its end kept where the bars
grow (`ScrollArithmetic.keptAtEnd`); it says where it stands, so a bar or an inset
over it shows its edge while items pass under. An item is scrolled to
within the room the insets leave, and a room that changes - size or inset -
stands the item the program scrolled to again (`ItemHolders.roomChanged`), a
glide going on there.