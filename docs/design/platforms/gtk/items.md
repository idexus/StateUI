# Items

An ItemsView is a StateUI layout holding GTK's own list view in a scrolled
window - a `GtkListView` down or across, a `GtkGridView` in columns - over a
`GtkStringList` of the list's identities, its rows made by a signal factory.
Each row's child is a panel of the host's, holding the entry's subtree it
asks the tree for through the host layer's `ItemHolders`
([items](../../host/items.md)). GTK scrolls, reuses its rows, selects and
tells the screen reader. The list is a room: it asks for
none, and stands the scrolled window over the place it is given.

The factory's `bind` and `unbind` are the host layer's `hold` and
`endShowing` ([one cell an entry](../../host/items.md#one-cell-an-entry)):
GTK binds a row again for an entry it shows again, so nothing stands for
`show`. A row is `setup` with its cell and `teardown` lets it go. A header's
or a footer's row is neither selectable nor activatable. GTK binds rows far
beside its view - up to two hundred around where it stands - and maps some
beside it while it measures rows it has not yet, so neither says what is in
view: once GTK has laid the list out, the entries of the cells standing
within the list's own bounds - the list is its own viewport - are what the
host layer hears as shown.

A selection model over the string list holds the selection - none, one the
user may take back, or many - told back in the list's order; what the host
selects is told nobody. A click opens an item, and Return the selected one
([a click and a key](#a-click-and-a-key)).

GTK's list views know no sections and a grid view shares its width equally
among its columns, so the host layer places every entry without spanning
([a collection without sections](../../host/items.md#a-collection-without-sections)):
a header or a footer takes a cell of a grid as an item does, and each
cell's margins are its entry's room. A grid's columns follow the width the
list is given.

## A click and a key

A row's own click selects as it is let go and activates the row on a second
press, and Return on a row activates the row holding the keyboard
(`gtklistfactorywidget.c`, GTK 4.22). `single-click-activate` would activate
on one click, but it also selects the row the pointer passes over, so it
stays off. The list listens itself, around its rows:

```text
  press      the list, capturing        a second press marks a double-click's:
                                        the row's activation on it opens nothing
  release    the row                    GTK selects (Ctrl adds or takes away)
             the list, bubbling         the click opens what it left selected
                                        (`ItemsTap.opens`): the first of its run,
                                        not moved past the drag threshold, let go
                                        on the row it was pressed on
  Return     the list, capturing        alone, on a row holding the keyboard:
                                        the selected item of a list selecting one
                                        opens (`ItemsKey`); the row's own
                                        activation never runs
```

A click on a control inside a row is the control's: its gesture claims the
press, and the list hears no click. GTK's `activate` signal then comes from
a screen reader's activation of a row alone, which opens it. The arrows stay
GTK's own, which move the focus and select.

## Behind the rows

A collection paints nothing of its own behind its rows, as on every host:
what it stands on shows through, so a list matches the page or the card
around it. GTK's theme paints a list view in its own view color and an item
selected in the desktop's accent, which matches no page of an application's
own; so the list and the grid wear a class of the host's style sheet that
takes the view color away and shades an item selected in the color of its
words, as GNOME's sidebars shade theirs - over any page alike. The same class
takes away the padding the theme gives a row and a grid's child, so an item
stands where StateUI's spacing puts it and is as wide as the list.

## A cell

A cell is a StateUI panel GTK places, so it answers GTK's measure with the
room its entry takes, and the list stands each row at its natural size (the
scrollable's natural policy): at its least, a panel's nothing, every row
would stand in view at once. A cell whose entry is still on its way keeps the room
the list's items last took ([a cell before its
entry](../../host/items.md#a-cell-before-its-entry)): measured of nothing,
every cell would fit in view at once and the list would bind every entry. An entry whose size changes is measured again
by the cell holding it; the list's own size never follows its items. The
cell names its list item by what its entry says (`spokenWords`,
`gtk_list_item_set_accessible_label`): the screen reader reads a row by its
name alone.

GTK moves a bound row to another place without a word as entries come and go
before it, so a cell asks its list item where it stands each time
(`GTKItemCell.place`). A place kept from the binding opened another item's
entry than the one clicked, and left a grid's items the room of the columns
they stood in before; the rooms are written again with every change of the
entries (`keepRooms`).

## Changes wait for the list

GTK binds its rows as it allocates the list, and a row bound makes the tree
render at once - where the entries may change. The host changes the string
list at once when it can, and otherwise once GTK has laid the frame out,
in the order said.

## Scrolling to an item

An item laid out already glides to where the anchor stands it, unless the
user asks for less motion, by the host layer's rule
([scrolling to an item](../../host/items.md#scrolling-to-an-item)):
libadwaita's timed animation of the scrolled window's adjustment, a quarter
of a second easing out, which stands the item again as it ends. The
animation does not read the desktop's setting itself - the rule has read it
already, and one decision has one owner. A scroll of the user's stops it
where it stands.

An item further off is not laid out - GTK lays its rows out only as it comes
to them - so GTK brings it into view at once, the shortest way; once it is
laid out, the scrolled window stands where the alignment says. The item
is laid out over the next frames, not in the next idle moment - its cell is
bound before it has a size - so the host looks for it every 16 ms, on a GLib
timeout, sixty times at most, and stands it on every frame it is laid out on
while the host layer holds it; entries coming to the cells start the frames
again. A scroll of the user's - a wheel's, a touchpad's - lets it go.

The list a page scrolls by tells where it stands, so a bar beside
the page shows its hard edge while items go on past it ([a bar at the
foot](../../host/layout.md#a-bar-at-the-foot)). Where it stood at its end as
its room turns, it stays at its end ([a scroller's
end](../../host/layout.md#a-scrollers-end)): what the list keeps clear is its padding
in the style sheet, worked out as it is written, for GTK would work it out only
after the pass that lays the list out. The item
the program scrolled to stands again in the room that changed, until anything
else moves the list ([scrolling to an
item](../../host/items.md#scrolling-to-an-item)); and a list GTK has not
given its room yet - an adjustment with no page - has laid nothing out, so a
scroll asked as the list is made waits for it.

## What a list keeps clear

A list pads itself by what stands over it - a page's bar, an inset it runs under
- as a class of the style sheet, the padding GTK lays its rows by. Such a depth
is not one of a few, as an author's paddings are: a hand dragging a foot over the
list turns it every frame, and an inset growing with its words too. So the list
owns its one rule in a sheet of its own (`GTKClearanceRule`), written again as the
depth turns and taken away with the list; in the shared sheet each depth would
leave a rule for good, the whole sheet read again with every one.
