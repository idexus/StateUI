# Items

An ItemsView is UIKit's collection view: a diffable data source over the
list's identities, one of its sections for each of the list's, known by its
name - a section added before the others is a new one, its header its own - and a compositional
layout. The host
makes the view itself, since each cell asks the tree for what it holds
through the host layer's `ItemHolders` ([items](../../host/items.md)).
UIKit scrolls, reuses its cells, shows the user's selection and touch - each
cell wears UIKit's list cell background
(`UIBackgroundConfiguration.listCell`) - and tells VoiceOver about the items.

What the list holds for a cell is an entry's subtree: the cell provider
realizes the identity, and the subtree - mounted before the call returns,
or with the turn under way - stands in the cell. A cell that ends showing
lets its entry go. The user's selection is the collection's own - none,
one or many as the tree says - told back in the list's order; what the tree
selects is selected inside `ProgramWrite` and told nobody. An item opened is
the collection's primary action, which a tap performs - but not in a
selection of many (`ItemsTap.opens`): where UIKit performs a primary action,
a tap selects the item alone instead of adding it to the selection.

In single selection, the collection allows cell focus and selection follows
focus. On an iPad with a hardware keyboard, the arrow keys move the
selection and UIKit scrolls the focused cell into view. Return invokes
the cell's primary action. Moving focus alone never opens an item.

`scrollTo` stands the item where its alignment says ([scrolling to an
item](#scrolling-to-an-item)). The end reached is watched as the collection
scrolls and lays out.

## The layout

A list is one full-width item under another, a row one item beside another
as tall as the list, scrolling across, and a grid a group of as many
columns as the width holds (`ItemsGridArithmetic`) sharing it, `spacing` apart both
ways. Every item's size along the list is estimated and then asked of the
entry. A section's header and footer are its supplementary views,
and the list's own header and footer are the layout's; UIKit fixes the
layout's own when it makes the layout, so the layout is made again when the
list gains or loses one. A section gaining or losing a header or a footer
changes the layout's shape, which the snapshot does not say when its items
stay, so the layout is invalidated then - and only then: an invalidation
drops every size the layout measured, and the items a change moves would
travel towards places estimated, then jump to the places measured. As a group
comes after what is read, or the last group gains a footer, the entry read in a
list keeping its place is held in it (`standAgain`): UIKit measures the rows before it again in its
own time, and moves the list by a part of what they turned out to be.

What the list keeps clear at its sides ([between the
sides](../../host/items.md#between-the-sides)) is its sections' and its own
header's and footer's content insets, the layout made again as it turns: the
collection's content inset only moves its content, so a list under a rail
would lay its rows as wide as itself and run out past its other edge. At its
ends it is the collection's inset. The trap is the layout's own guess: a compositional
layout insets its sections by the safe area unless told otherwise
(`contentInsetsReference`), so a row under the bars counted them twice.

Rows measured lower than the estimate shorten the list, and UIKit takes a list
standing at its end back by as much, over some frames. It takes it back from
wherever it stands by then: a bar growing in those frames moved the list to
its new end, and UIKit moved it off again, the last rows under the bar. So a
new clearance ends that motion first where the list stands at its end - never
the user's own.

A layout made again guesses every size it had measured, so the offset the list
stood at is another item's: a list scrolled to its thirtieth row stood at its
forty-sixth as a phone lay down. So as its sides turn the list is told where it
stands by what it shows (`Place`): at its start, whatever its header's height
is now; at its end, which the room's own rule keeps; or its first item in
sight and how far past what is kept clear it begins, stood there again, no
further than the list reaches, as the items on the way are measured. A header
or a footer come makes the layout again at the same width, and UIKit keeps what
it measured.

## An item's actions

A list lays its items out as UIKit's own list (`UICollectionLayoutListConfiguration`,
plain, without separators, on the page's background), so its cells - UIKit's
list cells - swipe: the trailing swipe shows the item's actions, the items of
its context menu the user can choose (`ItemHolders.actions(of:)`), a
destructive one UIKit's destructive style, each running the menu item's
handler. The context menu itself stays the item's long press. A row or a grid
lays out on a composed layout of its own and offers the menu alone.

## A cell

A cell holds its entry's subtree in a single-child view, placed by the layer's
arithmetic, and answers UIKit's question for its size with what the entry asks
for: its height at the cell's width, or its width at the cell's height in a
row. An entry whose size changes has its cell measured again by the cell's own
self-sizing invalidation - UIKit measures the same cell. A whole invalidation
is never the answer to an entry's size: UIKit then configures fresh cells for
the items on screen, and a subtree, which stands in one cell at a time, leaves
the cell on screen empty. An entry mounting for the first time is measured by
the cell taking it, so nothing is measured again for it.

The trap: UIKit hears that word twice before the display's commit and lets the
rest fall, saying nothing, its own guard against a list that never comes to
rest. A scroll to an item lays the list out twice by itself, so an item opened
in the line after `scroll(to:alignment:)` kept the height it had until it
changed again. The list keeps who said it, and once the commit is done
(`UIUpdateLink`, `.afterCATransactionCommit`) whoever stands at another size
than it asks for says it again, once: a frame later at most.

The list itself asks for its width and no height: its room is what its
layout gives it - a height, or a row of a grid that fills.

A cell at rest is clear, and the page shows through the list as it does on
every host. The user's selection and a touch lay the platform's accent - the
cell's tint - over the page at a fifth of its strength; the focus keeps the
list cell's look. The list cell's own colors are the system background at
rest and a gray when selected, which a page of another color shows as
blocks.

## A cell asked for

The collection asks for a cell in its own layout pass - a scroll, a row
coming into view as others move - and the cell's entry is built as it waits
([a cell before its entry](../../host/items.md#a-cell-before-its-entry)):
the turn that builds it renders everything waiting, a change to the list's
own entries among them. UIKit takes no snapshot then - one applied before
the cell it dequeued is returned ends the application, "Expected dequeued
view to be returned to the collection view" - nor a layout flushed: what that
turn brings the list - its entries, its layout, the item scrolled to standing
again - waits, and stands in a job of its own once the collection has the
cell (`UIKitItemsView.wait`). The cell's own entry is not held back.

## One cell an entry

The cell provider, `willDisplay` and `didEndDisplaying` - of an item and of a
header or a footer - are the host layer's three moments, `hold`, `show` and
`endShowing` ([one cell an entry](../../host/items.md#one-cell-an-entry)).
Scrolled back, UIKit shows again a cell that ended showing its item a moment
before without asking the data source for it; its `willDisplay` is what
gives it its entry back.

While it has time UIKit makes cells ahead of the list's sight, some fifty of them,
each asked for and holding its entry, hidden until it shows, at the place and size
it was made with. Such a cell stands nowhere in its list (`standsInItsList`): the
end reached waits for no measure of it, and no place is read of it.

## Scrolling to an item

`scrollTo` stands the item where its alignment says, by the host layer's rule
(`ScrollAlignment.place`), from the item's frame as the layout holds it, within
the room the collection's insets leave and within its reach - gliding there
unless the user asks for less motion; nearest scrolls only where the item is
not wholly in view, the shorter way. Every size the layout holds of a cell not
measured yet is its estimate, and the cells the scroll brings into view
measure only once their entries come, a turn later: at two pixels a point a
text with its padding measures 44.5 against the 44 estimated, and two cells
measured above the item moved it a point down. So the item stands, the
collection lays out what that brought into view, and the item stands again
from the cells measured - and once more after every pass that brings cells
their entries, while the host layer holds it ([scrolling to an
item](../../host/items.md#scrolling-to-an-item)). A scroll that glides
stands its item again as its animation ends; the user's drag lets it go. In its own
time UIKit measures cells it makes ahead of the list's sight ([one cell an
entry](#one-cell-an-entry)), above the item too, and what shows shifts by what they
turn out to be. So the item stands again within each pass that lays the collection
out (`standAgain`) - where the list stands as it was last stood: one anything else
moved, the status bar's tap or the keyboard's focus, is left where it went; a
drag and that tap give the item up whole (`userScrolled`), so a change of the
list's room brings it back no more. The item a list keeps in its place as records
come before it (`.preservesScrollPosition(true)`) is stood again the same way, by how
far past the list's offset it began as the list was moved to it (`ItemHolders.keptEntryStands`):
the ten rows UIKit makes ahead above it, each twelve points shorter than its estimate,
moved it three rows of forty points. UIKit moves the list too as it measures, by what
the rows before the item turned out to be or by a part of it - 22 points of 44, 28 of
252 - within a layout and outside one, on an iPad where an iPhone holds. So the item is
held while the list's move lies between nothing and the item's own move in the content;
a list that went farther, or while the item stood where it was, was moved by the user or
the program, and the item is let go.

The list a page scrolls by - its content, or the one its content holds alone
- keeps the bars over it clear as a ScrollView does
([a bar at the foot](../../host/layout.md#a-bar-at-the-foot)): the clearance
is the collection's content inset (`UIKitScrollClearance`, the one rule both
share), its first and last items scroll out from under the bars, and its end
is kept where they grow. A room that changes - the collection's size, or
the inset - stands the item the program scrolled to again where it put it,
held or stood since (`ItemHolders.roomChanged`): a sheet lays its list out at
the screen's size first, where a conversation's messages all fit and its
last stands at the top, then at its own, and the conversation opened at its
top. Setting the offset for a new inset cuts a glide short where it is and
UIKit tells no end of it, so the glide goes on from there. And a scroll asked
to glide to an item come a moment ago - the collection not having laid it
out yet - owes its glide until the item can stand, whatever stands it then:
a message sent from a field of several lines, the bar shrinking as the field
empties, slid into view rather than jumped there and faded in.
