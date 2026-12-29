# Layout on GTK

StateUI's layouts place their children by the host layer's arithmetic
([layout](../../host/layout.md)); GTK measures and draws each widget.

## A layout is a panel

Every StateUI layout is a `StateUIPanel`, a widget subclass whose measure and
allocate call the host, which answers with the host layer's arithmetic and measures
and places each child. GTK lays out by asking: a child is allocated only
inside its parent's allocation, so a layout never places a child outside the
pass GTK runs. A child's size is whole logical pixels, and never less than the
least GTK measured it at; its position is a translation, which may fall
between pixels, so a traveling child moves smoothly.

## A view kept as it leaves

A stack, a grid and a ZStack keep a child that left
(`GTKElement.keepsExits`). The tree hands a layout its active children as
items and, apart from them, the views of those kept as they leave
([a view kept as it leaves](../../host/tree.md#a-view-kept-as-it-leaves));
the layout is told the kept first (`keep(_:)`), then its items, and its
panel holds both in the order it draws them, each kept view after the one
it stood after ([drawing order](../../host/layout.md#drawing-order)). A kept
view is no item's, so the arithmetic neither measures it nor gives it a
place; the panel allocates it again in each pass at the place it last had,
with the move and the scale its exit gives it, while the rows around it
close over its place. Found leaving, it takes no pointer - a press goes to
whatever stands behind it - and assistive technology meets nothing of it.
As its exit ends the tree arranges its holder again, and the panel lets the
widget go.

The trap is leaving a kept widget out of the pass: GTK draws only what the
pass allocated, and a move or a scale is part of the allocation, so a
widget left alone would neither travel nor be drawn. The other is the early
return of an arrangement of the same items - an exit ending changes none,
so a change of the kept alone holds the children again. There is one
`setItems`: a scroller, a sidebar view, tabs and a stack of pages set their
own.

## A place between passes

A child is allocated only inside its parent's allocation, so a view keeps the
place it was last given and writes it according to when it comes. Inside an
allocation - the host counts the allocations under way - the place is
allocated at once. Between allocations, as a display frame moves a traveling
child, the view asks the layout that placed it for a new allocation
(`gtk_widget_queue_allocate`); GTK runs it in the same frame, after the tick
that moved the child and before it draws, and the layout's arrangement gives
the child the place it keeps.

## Measured per axis

GTK asks a widget for its size one axis at a time. Most StateUI panels
request height for width so text wraps at the physical width GTK gives it.
A vertical stack with wrapping enabled requests width for height: GTK
offers the height at which the stack must start another column. An
unbounded height leaves all children in one column. Its least is nothing: what fits
where is the arithmetic's decision, and a panel whose least were its natural
size would hold the window at the size of its content. Each measure GTK asks
for measures the children again; GTK keeps each child's own answer until
something about it changes, so asking again costs little.

## Measured again

A child measured again - its words changed, or let go after a slide - has
each StateUI layout above it forget what it kept and asks GTK to measure it
again, the layout itself too: GTK allocates a layout whose own size stays
only when asked, and otherwise lays the re-measured child again at its former
place - a text let go at a sidebar's rest stood at the height it was bound
to, in a page-filling stack whose size never changed.

## Measuring a widget

Explicit zero padding clears the theme's padding. Omitting the modifier
restores the theme. A row button with zero padding can place a separator
at the same edge as its hover background.

A widget's size counts its CSS margin, border and padding: a button measured
34 high draws its caption in the 24 inside that box. `gtk_widget_measure` and
`gtk_widget_allocate` both speak of the whole box, and where a widget stands
is read back with `gtk_widget_compute_bounds`, which does too;
`gtk_widget_get_width` and `gtk_widget_compute_point` are the box's inside.
A widget is measured at its natural width, no wider than offered and no
narrower than its least, and then at its natural height for that width - a
label wraps to the width it is given. Its first baseline is measured at that
width too, and at no width where GTK's 32-bit pixels cannot hold it.

## A view only measured

A layout choosing among variants measures each and stands one
(`Placement.measureOnly` for the rest). GTK measures a widget that is not visible as
nothing, and a choice made by its size then goes the other way each time it is asked.
So a view only measured stays visible and its parent maps it not
(`gtk_widget_set_child_visible`): GTK measures it, draws it nowhere, and neither the
pointer nor the keyboard reaches it; assistive technology is told it is hidden
(`GTKView.setMeasuredOnly`). A view the application hides is not visible, and takes
no room.

## Where a view stands

A view whose frame the tree reads - a handler for its changes, or a reading
by key - says where it stands in the frame that lays it out or
scrolls it, in the frame clock's layout phase: its frame in its parent, its place in the window, and
that place from [where its page's safe area
begins](../../host/runtime.md#where-the-safe-area-begins), beneath the page's own
header bar, all in logical pixels. The host hears every StateUI panel GTK
allocates and every scroller's movement, and asks only the views that are
read, in the order they were made; a view that did not move says nothing. It
speaks after GTK's allocation rather than inside it, and what a handler
renders is laid out again before the frame is drawn: the frame clock repeats
its layout for it. The views say once a frame, by the clock's frame counter
(`GTKWindow.reportLaidOut`): the layout repeated for what they said hears
nothing more - a layout that is no fixed point would otherwise ask again
until GTK gives the frame up - and a frame whose layout moved nothing is one
they said in too. A view in no window, or one not laid
out yet by the host layer's rule (`MountedElement.isLaidOut`, [where a view
stands](../../host/runtime.md#where-a-view-stands)), stands nowhere and says
nothing: a frame's tick comes before its layout, so a view made just before it
would otherwise say it stands at zero.

A scroll moves where a view stands in its window with no layout of its own:
the adjustment changes first, and the viewport moves the document in the
frame's layout after it, by a transform alone, which allocates nothing of
StateUI's. So the scroller asks for its document's allocation again as its
adjustment changes; allocated where the viewport now puts it, the document
says it moved, and the views read say where they stand on the next frame.

## Scrolling

A ScrollView is a StateUI layout holding GTK's `GtkScrolledWindow`, which
holds the document the host layer's scroll arithmetic lays out - never smaller than
the viewport, and several children stacked down. GTK puts the document in a
`GtkViewport`, which the host tells to give it its natural size along the ways
the view scrolls and the viewport's own size across them; the document's
least is nothing, so a viewport giving it its least would scroll nothing. A
way the view does not scroll holds the document to the viewport; a bar asked
never to show still scrolls.

The scroller says where its view stands through its adjustments'
`value-changed`, and that the user holds it - a touchpad's fingers down -
through a scroll controller's `scroll-begin` and `scroll-end`. The user's
movement is joined up to the display's next frame, which reports it to its
state and its handlers, and rests once it has stood still, as on every host
([a scroller's movement](../../host/runtime.md#a-scrollers-movement)). The
program moves the view by setting the adjustments, which GTK tells inside the
program's write: the host layer takes that word as the program's move
([where a scroller stands](../../host/layout.md#where-a-scroller-stands)). An
offset written before the first layout waits for it.

A viewport owns its child: a view whose parent is not a StateUI panel is not
taken out by the view as it goes, and the scroller takes its document out of
the viewport before it goes itself.

GTK's scrolled window and its viewport cut what they hold by themselves. A
split's pane is such a scroller, and a pane cuts only while it scrolls
([resizable splits](../../host/layout.md#resizable-splits)): while its child
fits, the pane shows no bar - so GTK asks no room for one and the pane stands
no larger than its place - and both widgets are told to cut nothing.

## Whole pixels

GTK measures, allocates and places in 32-bit whole pixels, and keeps a
widget's margin in 16: `gtk_widget_set_margin_*` refuses a margin past
32767 with a critical and keeps the one before. `GTKPixels` converts every
distance through the host layer's `GeometryArithmetic.pixels`
([finite distances](../../host/layout.md#finite-distances)). A size outside
32 bits, or negative, is empty; a coordinate outside them stands at zero; a
margin past 16 bits is none. These are GTK's representation bounds, not
limits on StateUI's shared distances: a view asked 3e9 points wide stands
empty, and the rest of the page stands around it.

## Right to left

A layout mirrors its children by the host layer's arithmetic, never by GTK's
direction ([right to left](../../host/layout.md#right-to-left)). What a widget
draws of itself - where a field's words start, which end a slider fills from,
the side a check box's mark stands on - follows GTK's own direction, which
each element's widget takes from the element as it is made and as it turns.

GTK hands a widget's direction to none of its parts: below it, every widget
keeps the language's. So the host hands it on where words are written: to
the text a field, a search field or a stepper edit by, which GTK names
publicly as the editable's delegate (`gtk_editable_get_delegate`); to an
editor's text view; to the box a button stands its picture and caption in,
made in the button's direction whenever it is made again. An editor's
placeholder is laid over its text at a place from the left edge, and stays
there.
