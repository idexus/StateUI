# Layout on Android

StateUI owns layout on Android as it does on every host: a layout's children
are measured and placed by the host layer's arithmetic
([layout](../../host/layout.md)), and the toolkit contributes only what a
child measures natively.

## A layout is a view group

A StateUI layout is a `StateUIViewGroup`. Android asks it to measure and to
place its children, and it forwards both to Swift with its number: the
measure to the arithmetic's size for the width offered, the placement to the
arithmetic's rectangles. A child is measured through Android's own
`measure`, so a text measures its words and a nested layout answers through
the same arithmetic. Each child is measured again at exactly its rectangle
before placement. A view can move without another layout pass when its
measured size and its bounds both match the target size and no layout is
pending. An intermediate measurement can change the measured height alone.
Android uses that height to center the lines of a `TextView`.

## A view kept as it leaves

A stack, a grid and a ZStack keep a child that left
(`AndroidElement.keepsExits`). The tree hands a layout its active children
as items and, apart from them, the views of those kept as they leave
([a view kept as it leaves](../../host/tree.md#a-view-kept-as-it-leaves));
the layout is told the kept first (`keep(_:)`), then its items, and its
group holds both - the items' views, then the kept (`holdChildren`). A kept
view is no item's, so nothing lays it out again: it stands at the frame it
last had while its opacity, its move and its scale travel to its exit's
effect and the rows around it close over its place. Found leaving, it takes
no touch - one goes to whatever stands behind it - and assistive technology
meets nothing of it. As its exit ends the tree arranges its holder again,
and the group holds it no more. The group draws the kept, held after
the items', each after the view it stood after
([drawing order](../../host/layout.md#drawing-order)).

The trap is the early return of an arrangement of the same items: an exit
ending changes no item, so a change of the kept alone holds the children
again. There is one `setItems`: a scroller, a sidebar view and a stack of
pages set their own, and a second way past them would hold their children
in the wrong group.

## Points and pixels

The arithmetic works in points; the views in pixels. The host converts at the
display's density, each edge of a rectangle outward to a whole pixel - its
start and top down, its end and bottom up - rather than its size, so
neighbors meet without a gap, and a view is never a pixel narrower than it
measured: rounded to the nearest, an edge pair at a density that splits a
point - 420 dpi, 2.625 pixels a point - could take a pixel off, and a label a
pixel short breaks its last word onto a line its height never shows ("Layout"
stood as "Layou"). A text's size is in scaled pixels, so the user's font
scale applies to it as it does to every application's text.

`AndroidPixels` checks the scaled and rounded number before an integer
conversion, through the host layer's `GeometryArithmetic.pixels`. Signed coordinates use Android's `int` range; a measured size
uses `View.MEASURED_SIZE_MASK`, the size bits `getMeasuredWidth` and
`getMeasuredHeight` return. A distance outside that representation
contributes zero. A rectangle's unrepresentable extent is empty on that
axis; a representable negative position stays negative. Frame differences
and padding sums are computed in a wider integer before they cross back.
The measure-spec encoder refuses an out-of-range size instead of masking
its high bits into a different size. These are native representation
bounds, not limits on StateUI's shared distances.

The relay moves an unchanged-size view by an offset only when the complete
delta fits `int`; otherwise it uses the ordinary measure and layout call.
Subtracting two valid coordinates must not wrap into an unrelated offset.

## Measured once

A layout keeps the sizes it measured for each width offered. Anything that
can change a size - a child arriving or leaving, a spacing, a padding, a
property of a descendant that is not only drawn - forgets the kept sizes from
that element up to the root - or, in an ItemsView, up to the cell holding
it, whose list's size never follows its items - and asks Android to lay out
again.

## Children past the edges

A StateUI layout does not cut its children off at its edges: a child moved,
turned, or still on its way to a place a patch gave it, is drawn where it
stands. Android's view groups cut their children off by default, so every
layout view group is told not to, at its content and at its padding - all but
the scroll view, which cuts what it scrolls off at its edges.


## Scrolling

A ScrollView is a StateUI layout like any other to its parent, measured by
the host layer's scroll arithmetic, and inside it stands Android's own scroller: a
`ScrollView` to scroll down, a `HorizontalScrollView` to scroll across, and
the second inside the first to scroll both ways, each axis native. The
innermost holds the document, a StateUI layout that stands the content where
the arithmetic says. The scroller fills its viewport with the document, so a
short content still has the whole room to stand in, and the scroller's
padding is the document's own rather than the native scroller's. Several
children are stacked down inside the document, as one.

The native scrollers take the element's direction rather than the
activity's: one right to left starts at its end, one left to right at its
first column, so a block of code told `.leftToRight` starts at its first
column in a language written right to left. The document, and the stack
holding several children, lay out in that direction too: right to left, the
content stands from the document's right edge.

What the user does is Android's - the drag, the throw, the edge's glow - and
the host hears each move of either scroller and when a finger takes hold and
lets go. The movement says on the display's frame where it went and when it
rested ([a scroller's movement](../../host/runtime.md#a-scrollers-movement)):
a finger let go leaves the scroller to throw on, and it rests once it has
stood still. The tree's offset is written as the program's write, only where
it differs from where the scroller stands, and waits for the first layout
when the scroller has none yet, by the host layer's rule
([an offset the tree writes](../../host/layout.md#an-offset-the-tree-writes),
`ScrollerOffset`); each scroller keeps it within what it can reach, says it
inside the program's write, and is read once it is asked
([where a scroller stands](../../host/layout.md#where-a-scroller-stands)).

## The pull to refresh

A scroller and a list pull through AndroidX's swipe to refresh, in the relay's
`StateUIRefresh` (`AndroidRefresh`). A scroller stands its outermost Android
scroller in one from the first time it offers the pull, inside its own view
group; a list stands its recycler in one from the start - the swipe to refresh
is then the view its parent holds, places, shows and moves (`AndroidView.outermost`),
and the recycler stays the view that takes the list's own calls and tells
TalkBack. The swipe to refresh is enabled while the pull is offered. Its
`OnRefreshListener` is the user's pull, which the host layer reports and
answers whether the spinner stays; where it does not, the relay ends it at once.
`setRefreshing` the application's value writes calls no listener. Never empty
the swipe to refresh whole: it holds its own spinner beside the scroller.

## Where a view stands

A view whose frame the tree reads - a handler for its changes, or a reading
by key - says where it stands on the display's next frame after
Android laid the window out or scrolled it: its frame in its parent as the
view holds it (`getLeft`, `getTop`, `getRight`, `getBottom`), its place in the
window, and that place from [where its page's safe area
begins](../../host/runtime.md#where-the-safe-area-begins), or the window
content's where no page holds it - all in points. The host hears every layout pass and scroll of the window once, and
asks only the views that are read; a view that did not move says nothing. A
view reports on a frame rather than inside Android's layout pass, so what a
handler renders is laid out in a pass of its own. A view not laid out yet, by
the host layer's rule (`MountedElement.isLaidOut`, [where a view
stands](../../host/runtime.md#where-a-view-stands)), says nothing, so its
first report is where it is laid out.
