# Items

What a platform's collection holds of one ItemsView, and what it tells the
tree, is decided once in the host layer (`ItemHolders`); a host's half is the
toolkit's collection and its calls. A collection paints nothing of its own
behind its rows, so what it stands on shows through: AppKit, UIKit and GTK
clear the background their toolkit paints there; Android, WinUI and the Web
set none and keep their collection's default.

The entries cross as one property, every identity in order. A host takes
them as they change (`takeEntries`) and shows one cell for each. When the
collection asks a cell for an entry (`hold`) that the tree has not built,
the host tells the tree which entries to build - the ItemsView's
`itemsReachChanged` - and the turn that follows builds them as children of the
list before the call returns: the cell shows its subtree at once. Asked
while a turn is under way - the toolkit calling back from inside a patch -
the entry arrives with that turn instead, and the host puts it in its
cell as it appears.

What the user selects is told in the order the items show, and a selection
the tree already holds is not told again; what the program selects, inside
`ProgramWrite`, is not the user's. An item opened is told by its identity; a
header or a footer is never selected or opened.

## One cell an entry

A subtree stands in one cell at a time, and a collection does not promise
one cell an item: it may ask a second cell for an item before the first has
ended showing it - a row measured again, an item fetched ahead - and it
shows again, without asking, a cell that ended showing its item a moment
before, when the user scrolls back. So `ItemHolders` keeps the one cell
holding each entry (`ItemHolder`), and three moments decide it:

- `hold` - the collection asked a cell for an entry: the cell takes it,
  from a cell before, which then shows nothing;
- `show` - a cell comes on screen: one that no longer holds its entry takes
  it again;
- `endShowing` - a cell ended showing its entry: the cells stop holding it
  only while that cell still holds it. Let go by the cell it left, the
  entry could leave the tree under the cell showing it - a hole.

After every patch to the list, `childrenChanged` holds each cell to the
subtree its entry has now: one built with the turn under way, or built
again after the one before was let go.

## A cell before its entry

A cell keeps, before its entry is measured, the room the list's items last
took along it - their height down a list and a grid, their width across a
row - and before any item was measured the room the host layer says
(`ItemHolders.estimatedExtent`): a row's 44 points down, an item's 100 points
across. Measured of nothing, every cell would fit in view at once and the
collection would ask for every entry; an estimate too narrow across would
make a row ask for more entries than it shows.

A collection that reuses its cells gives a cell another entry as it scrolls,
and the tree builds that entry a render later. A cell answering then
anything but what the items take changes its size under the collection's
estimate of its extent, which moves the view under the collection's own
scroll: at 125% on WinUI, a row of 43 points answering 44 lost a scroll to
the list's end. So a cell the host measures answers through
`ItemHolders.contentSize`, which keeps the room an item - not a header or a
footer - measured, on its own axis. UIKit's and AppKit's layouts keep the
estimate for an entry not yet measured, and the Web's cells, each its own
entry's, keep the room their entry took.

## An entry turning in its cell

A cell holds its entry as any layout holds its child: by the entry's view and
what the layout reads of it - its margin, its stated size, its alignment, its
visibility. Each time the list's entries change, every cell held is handed
its entry again (`ItemHolders.childrenChanged`); the cell compares the two
and answers whether it holds another now, and only such a cell measures and
places again. An entry whose content changed size inside it is told apart:
its measure is asked for again from inside (`invalidateMeasurements`).

The trap: the same element is not the same entry. `Text("1").height(tall)` is
one element at every height, and a cell comparing elements alone kept the
height it first took, while the same text inside a stack grew.

## Within reach

Every render walks the whole tree, so a render a cell would make a scroll
cost as much as the application is large. The tree builds the entries
within reach of the cells instead: as many before and after each cell as
the cells hold, eight at least. A cell coming on screen finds its entry
built and costs no render; one coming within half a reach of the end of the
built entries tells the tree, before any cell finds its entry unbuilt, so
each render of a scroll builds about half a reach - short renders, often,
rather than long ones a reach apart. A cell that ends
showing its entry tells nothing: the entry stays built while it is within
reach, and leaves with the next render once the cells have moved away.
Cells far apart, after a jump, build around each and nothing between.

## Cells told together

A collection that learns which cells came near its view and which went away
once a frame - a browser - tells them all at once
(`ItemHolders.hold(_:endingShowing:)`): the cells gone let their entries go
first, the cells near take theirs, and the tree is told once, for where the
cells stand now. A collection asking for a cell in its own layout pass tells
one at a time, a batch of one.

The trap: told one by one, a fast scroll keeps the cells gone held while the
cells near ask - each render builds a reach around where the list stood a
frame before, and each cell costs a render and a layout of its own. The list
chases where it was, and the cells in view stand empty until it stops.

## Changes one by one

A collection that applies a snapshot works out its own changes. One told its
changes one at a time - a recycler's adapter, a list model - takes them from
`ItemsChanges`: the positions removed from the old list, last first, then
the positions inserted into the new one, first first. The identities in both
that keep their order against each other - the longest rising run of their
new places - stay; every other one is removed and inserted, which is how a
move is told. `removedRuns` and `insertedRuns` gather neighbors into runs,
each told in one call, in the same order.

## The end reached

`EndReachedWatch`: the end is told as the last item in view comes within
`endReachedWithin` items of the last one, once. It is told again only after
the user scrolls away from the end, or once items came or went, so a list
waiting for more is not asked for more on every frame. A view showing no item -
one not laid out yet - reaches no end however short the list, and leaves the
watch as it stood: the end is told as the rows come into view, and a moment of
an empty view is no scrolling away. The cells tell the
watch that items came or went as they take the entries, where the items are
others than before: as many others count - a page of results swapped for
another of the same length asks again - while the same items in another order
or a header come do not.

The trap: what a toolkit holds in view is a guess until it has measured it. It
takes an item it has not measured for a low one, so a list of tall items holds
its last one in view as it is made, or as another layout is made of it, and an
application would load its second page as its first appears. So the toolkit's
word (`showing`) only raises the question, where an item near the end is in it.
The list is asked once its toolkit has laid it out, in the same frame, or a
frame later where there was nothing to lay out (`FrameFollowers.asksForItsEnd`):
the end is told where an item near it stands in the uncovered viewport and every
cell of the list has its entry, laid out at its own size (`findEnd`). Until then
the question stands, asked again with each layout and as a cell takes its entry,
and no frame is spent on it meanwhile. An end told is left the same way: a
toolkit laying out names fewer items for a moment, and that is no scrolling
away. While an end stands told every scroll asks again (`viewportMoved`): one of
less than a row may leave the end and come back with the same cells. A list out
of sight, or one where no item is found in view or ahead, says nothing either
way: the question stands. A hidden item stands nowhere, and a toolkit may neither name it nor ask a
cell for it, so the user sees it with the item before it, by its built entry: a
list whose last ones are filtered out ends by the last that shows, and among
hidden ones alone the user is as far as the next that shows. A toolkit that keeps a cell aside with
its view at the place it last had says so (`ItemHolder.standsInItsList`). A test's
window asks the same way of the rows it stands (`TestPlacement`).

## The view moving

A toolkit moves a list's rows as it scrolls, often laying nothing out: a
view in a row stands elsewhere in its window though no layout placed it, and
a scroll of less than a row brings no row in whose layout would say so. Each
host tells the entries in view (`showing`) once the list's view has moved,
and the host layer then says that whoever reads a frame says it on the
display's next frame (runtime.md, `Where a view stands`). A host keeps no
road of its own for it.

## A grid

`ItemsGridArithmetic`: a grid holds as many columns as fit items at least the
narrowest width, `spacing` apart, and one at least; the columns share what
is left of the width. A spacing or a width below nought, or not finite, is
nought (`ItemsLayout.length`) - the layout crosses so, and every host reads
it so - and any numbers count the columns, none narrower than a point, so no
count traps. The width the columns share is what nothing covers of the list
([between the sides](#between-the-sides)): a grid 300 wide under a rail of 100
stands two columns of 95 where its items are 90 at least, and not three of 60.

## Between the sides

A list keeps clear of what stands over it two ways (`ItemsLayout.parts(of:)`).
At its ends - above and below a list's items, before and after a row's - its
items scroll under what covers it, the first and the last clear of it at rest.
At its sides nothing scrolls: the items are laid between them, a list's as wide
as what is left, a row's as tall, a grid's columns sharing it
(`ItemHolders.uncoveredWidth`). A toolkit that lays out inside its own padding -
AppKit's insets, Android's and GTK's padding, the browser's - does so by itself,
but the count of columns is StateUI's; UIKit's insets move where its items are
laid and not how wide ([its layout](../platforms/uikit/items.md#the-layout)). The
columns are counted again as what the list keeps clear turns, its own size
the same.

## A collection without sections

A recycler and a grid view know no sections, and share a grid's width equally
among their columns. `ItemsSpans` stands the entries in one run for
them: in a list or a row the items of a section stand `spacing` apart and a
header or a footer keeps no room; in a grid each entry keeps room beside it
that makes it a column's width, `spacing` from the next, and a row after the
first keeps `spacing` above it. Where the collection lets an entry span
columns, a header or a footer spans them all and a section's last item what
its row has left, so every section starts a row; where it does not, every
entry takes the next cell.

## A tap

A click opens an item on every host, as a tap does on a phone. A collection
that holds no selection of its own - a recycler, the page - hears a tap and
nothing more. `ItemsTap` decides it: a list selecting none opens the item; a
list selecting one selects it and opens it, the selection standing on the
state as the opening is heard; a list selecting many adds the item to the
selection or takes it away, and opens nothing. A tap past the first of its
run - the second click of a double-click - does neither: the first did, so a
double-click opens an item once. A touch's tap starts its own run.

A collection that selects on a click itself keeps its own way of selecting -
a click replacing a selection of many, the platform's key adding to it - and
tells what it holds (`userSelected`); `ItemsTap.opens` says whether the
click opens the item: the first of its run, in a list selecting none, or
where it left the item selected in a list selecting one - a click taking the
item away opens nothing.

## A key

A list holding the keyboard takes two keys (`ItemsKey`): Return opens the
selected item of a list selecting one, and down and up move a selection of
one in a list to the next and the previous item, from none to the first and
the last, stopping at the ends. In a list selecting none or many Return
opens nothing - none is selected, or which of many is not said - and the
arrows are the toolkit's. Return is the list's whole whatever it opens: a
toolkit's own list would open the row holding the keyboard, whatever the
list selects, so nothing else hears it. An arrow that moves nothing goes on
to whoever takes it next. The order is the list's own (`ItemHolders`), never the
cells on screen, so a header, a footer or an item not yet built is never
skipped to or missed; the host brings an item a key selects into view.

## The selection highlight

Where a host draws the highlight behind an item the user selected from the accent,
it draws the accent's hue at a fifth of its strength (`SelectionHighlight`): AppKit over
the platform's accent, UIKit over the cell's tint, Android over the theme's
accent, the Web over its own. GTK shades a selected row in the color of its
words, as GNOME's sidebars do, and WinUI's item container draws its own.

## Scrolling to an item

`ScrollAlignment.place` says where the scroller stands for the item to stand at
the start of the room, its center or its end. Nearest leaves an item wholly
in view where it is; otherwise it moves it the shorter way - to the start
when it stands before the room, to the end when after it. The scroller keeps
the place within its reach.

A host that works the place out itself does so from the frames its layout
holds, and those are estimates for the cells not measured yet. The cells a
scroll brings into view take their entries a turn later - the tree builds
them - and a cell measured as its entry comes moves the items after it. So
the host layer holds the item scrolled to (`ItemHolders.scrollTarget`) until a
cell shows its own entry and no cell waits for one - the cells near the place
it was scrolled to may come after a pass, as a browser tells them: the host
stands it again after every pass that brought entries (`laidOut`), once more
as the last one comes, and then lets it go. The user moving the list lets it go at once, and so does the next
scroll; a scroll that glides stands its item again as it stops.

The program's scroll is awaited (`try await list.scroll(to:)`), and the host
layer answers it, once, where it lets the item go (`ItemHolders.laidOut`):
its cell shows its entry and none waits, so the handler's next line finds the
item's row built and standing. The answer comes as the host stands it the last
time - it resumes the caller after that pass returns. Anything else that ends
the scroll first ends the call as its caller's cancellation
(`HostBoundary.cancel`): a later scroll, the user moving the list, the item
leaving the entries, the list leaving the page (`MountedTree.deactivated`), an
item the list no longer holds as the call arrives. A host whose toolkit stands
the item itself - Android's recycler - says when it rests laid out after the
program's scroll, and stands it again from the cells measured until the host
layer lets it go; WinUI's list says when the scroll its bring took ends.

Whether a scroll to an item glides is one rule,
`ItemsScrollTarget.glides(reducingMotion:)`: it glides unless the user asks
for less motion, and stands there at once when they do.


Once let go, the item stands where the program put it while nothing else
moves the list: a room that changes - the list's size, or what it keeps
clear of the bars over it - stands it again (`ItemHolders.roomChanged`), until
the user scrolls, the program scrolls elsewhere, or an entry comes or goes.
## An item's actions

An item's actions are its context menu (`.contextMenu` on the item's view):
declared once, offered where the platform offers an item's actions. Every
host offers the menu as it offers any view's; a list whose platform swipes an
item - UIKit's - offers the menu's items the user can choose as the item's
swipe actions too, in order, a destructive one marked
(`ItemHolders.actions(of:)`). A line and a submenu stand in the menu alone: a
swipe shows neither.

## The visible rows

A collection opts into geometry reports when it has a visibility observer
or preserves scroll position. `ItemHolders` intersects the frames of held
items with the uncovered viewport in window coordinates. It sorts by
record order, excludes headers and footers, and suppresses repeated IDs.
The nearby range is larger than this set. An item without a measured
frame cannot contribute a hit.

For a change of records, keep the first visible ID and its leading offset, read as the records
change (`recordsWillChange`): what the last frame told may be a scroll old. Where nothing up to that item
changed - a message added at the end - nothing is brought back, and a list under a scrolling hand is left to it.
One toolkit guesses the rows before it again even then, and asks for the correction (`laterRecordsMoveItems`):
AppKit, outside a live scroll, which also puts what is read back as it takes the records
([the layout](../platforms/appkit/items.md#the-layout)). UIKit measures them again as a group, a header or a footer comes or goes, and holds the
first entry in sight itself ([the layout](../platforms/uikit/items.md#the-layout)). An item on its way back keeps its target through a second change.
If the ID disappeared, look forward in the old order, then backward.
The toolkit can bring the record into view and correct the offset as
estimates give way to measurements. After bringing the item into view,
the host waits for held entries and pending cell layouts before accepting
or correcting the offset. The next layout reports the new frames.
The list is moved within its reach alone (`ScrollArithmetic.moved`): filtered to fewer rows than its room holds, or its
header gone from over them, its rows begin at its start, whatever distance the item stood at.
Waiting for a cell spends no correction; each request to bring the item into sight or to move the list spends one, one the
list's reach leaves nothing of too. A new scroll takes over: an item on its way back is given up. What was read last
stays what is kept, as a key or a press a toolkit tells for a scroll may move nothing.
A change before the item stands keeps the item that was on its way, or the next one, where it was to stand. Verify the item's frame relative to the viewport.
The host layer says each time it moved the list to the item, and as it finds it standing (`keptEntryStands`): a toolkit
that measures entries out of sight in its own time, as UIKit does, holds it there itself, within the pass that measured
them. Left to the budget alone, rows measured between two moves would spend it, and the item be given up out of sight.
Found standing, what is held is the first entry in sight, a header before the item too: one that grows pushes the
rows down, as in any list, and what grows above the sight moves nothing in it.
The absolute scroll offset can include estimates for unmeasured rows.

## A list with no room

A list with entries that its toolkit laid out with no room shows nothing,
and nothing on the screen says why. The host layer says it once, under
`Complaint.Code.emptyViewport`: the list's size, its entries, its parent,
and who gave the room - a stack along the list's axis gives a child the
room it asks for and a list asks for none, a scroller gives room without
end, any other parent gave none. On AppKit, UIKit and Android a list in a
column with no height of its own stands at nought; on WinUI, GTK and the
Web the same column gives it room.

One rule decides (`ListRoomWatch`), and every host and the test model
keep it through `ItemHolders`, reading the list's size from its view
(`frameNumbers`). It speaks only for a list in sight - shown, on the page
shown, not a variant laid out only to be measured - with entries, and not
for one its author folded to nought with its own width or height, nor for
one in a split view's pane the user dragged shut: where every element from
the list up to the pane that has a frame - one with no view of its own is
passed over - stands with none of the side the list lacks, across or down,
the nought is the user's choice (`ItemHolders.inAPaneShut`). It
speaks once while the list stands so, and again only after it had room.

Only a settled layout counts. A layout's word (`frames.laidOut`) marks the
lists to check, and the toolkit's word after its own pass
(`frames.reportLaidOut`) checks them where the host is at rest, else at
the rest that follows (`DisplayCycle.isAtRest`). A frame's presenting
comes before the toolkit lays out, so it never checks on its own: a list
not yet given its room is not accused. The test model lays out and rests
at once, and checks when its work comes to rest (`frames.checkRooms`).

