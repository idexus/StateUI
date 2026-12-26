# Layout on WinUI

StateUI's layouts place their children by the host layer's arithmetic
([layout](../../host/layout.md)); WinUI measures and draws each child.

## A layout is a panel

Every StateUI layout is the relay's panel, a `Panel` whose `MeasureOverride`
and `ArrangeOverride` call the host, which answers with the host layer's arithmetic
and measures and places each child through the relay. WinUI lays out by
asking: a child is placed only inside its parent's arrangement
([a place between passes](#a-place-between-passes)).

## A view kept as it leaves

A stack, a grid and a ZStack keep a child that left
(`WinUIElement.keepsExits`). The tree hands a layout its active children as
items and, apart from them, the views of those kept as they leave
([a view kept as it leaves](../../host/tree.md#a-view-kept-as-it-leaves));
the layout is told the kept first (`keep(_:)`), then its items, and its
panel holds both - the items' views, then the kept (`holdChildren`) - and
draws each kept one after the view it stood after, by z-index
([drawing order](../../host/layout.md#drawing-order)). A kept
view is no item's: no pass measures it or places it, and it stands where it
was last arranged while its opacity, its move and its scale travel to its
exit's effect and the rows around it close over its place. Found leaving, it
takes no pointer - a press goes to whatever stands behind it - and
assistive technology meets nothing of it. As its exit ends the tree
arranges its holder again, and the panel holds it no more.

The trap is the early return of an arrangement of the same items: an exit
ending changes no item, so a change of the kept alone holds the children
again. There is one `setItems`: a scroller, a sidebar view and a stack of
pages set their own.

## Measured every pass

WinUI keeps each element's measure itself, and a child left unmeasured in a
pass that marked it stays marked, which sets the pass going again - a pass
that does not settle ends the process. So each measure the panel answers
measures every shown child; WinUI answers a child it measured at the same
size from what it kept, and measures one it did not.

A native control is measured at each width the arithmetic offers it inside
a measure - a label in a row short of room at its natural width and at its
share - and keeps what each gave until its content changes; inside an
arrangement it is answered from those, and WinUI is not asked again: a
control measured inside an arrangement at a width other than its last marks
its layout for another pass, and two widths a pass never settle
(`WinUIView.measured(width:)`). A layout of StateUI's asks for no room, so it is measured at the width of the
place it stands in: WinUI measures it again only where a change beneath
marked it. Put in a place of another width, it is measured there first, which
measures its own children at the widths its arrangement then gives them - a
control arranged at a width other than the one it was last measured at would
mark its layout again. That measure runs inside its parent's arrangement, and
it is a measure all the same: the kept answer belongs to the innermost pass
being an arrangement (`WinUIView.inArrangement`), never to an arrangement
somewhere above. Answered from what it kept there, a control keeps WinUI's
measure from the width it left, and WinUI stands it at no less than that,
cut to its place: words laid out at the old width, or a line too tall. Its size at any other width is the arithmetic's, kept
per width until WinUI measures it again or a change forgets it on the way up.
Measured at every width asked of it, a layout would forget its sizes each time
and measure its whole subtree again.

That nested measure forgets the layout's kept sizes too, so a layout measured
at its place inside an arrangement sizes its children again at the width it was
just sized at, in the same pass: words changing six grids deep take 68 sizings
where 60 did before (`WinUIMeasurementTests`). Keeping the sizes there brings
the 60 back and leaves a text standing at the width WinUI last measured it at,
wider than its place (`WinUIPagesTests`' words in their boxes): the repeat is
what keeps each text's last measure at its slot.

A line that never wraps - a label's, a button's caption - is measured at no
width and keeps its natural size. One cut short is measured in its room too
([a line cut short](#a-line-cut-short)). Wrapped words keep the natural size the
layout's own measure at no width gave them in a room at least as wide ([words
in a wider room](../../host/layout.md#words-in-a-wider-room)), WinUI not
asked again there - unless WinUI's last measure of them was at a width,
which it would stand them at: then they are measured at no width again, in a
measure, never inside an arrangement; only a narrower room is measured, and
the size is forgotten as anything the words stand in changes. WinUI rounds the words'
natural width to a whole pixel and takes a room as a float it lays out on
whole pixels: offered their own width back - 490.399994 at 125%, 612.99999
pixels there, floored to 612 - words that took 613 break onto a second line,
their size changes between the measures of a pass, and WinUI gives up on the
layout. The words are never measured at no width only to tell: inside an
arrangement a measure at a width other than the last marks the layout for
another pass, and a label a pixel narrower than its words would mark it at
every pass.

A layout whose place travels lays its children out at the size it is bound
for ([a layout bound for a size](../../host/motion.md#a-layout-bound-for-a-size)),
so it is measured at that width while its box passes through the others.
Measured at the widths it passes through, words that fit the destination on
one line would break onto two inside the layout's measure and stand on one
inside its parent's: their size would change with every pass, and WinUI ends
the process over a layout that never settles (`AG_E_LAYOUT_CYCLE`).

## What ends a pass

XAML ends an arrange pass where an element comes to need its measure again,
goes back to measuring, and reaches the elements after it in the pass after. A
property written as an element is placed does that where it bears on its size -
a picture's source, a figure, a corner's radius, a line's width - be it the
value it held. A page written so took a pass for each picture, shape and round
corner on it, the Gallery's first page forty-seven where it takes a few. XAML
gives up after some hundred steps, the windows of a thread together, and an
application brought back with two such windows ended at its start.

So what follows a view's size is written once the pass placing it is over, for
all the views it placed at once (`WinUIView.oweDrawing`, `drawPlaced`): WinUI
says so in `LayoutUpdated`, before the frame is drawn, and one more pass lays
out what the writing moved in that same frame. A view placed between passes is
drawn as it is placed. The trap: a view drawing by its size adds what it writes
to `drawAtItsPlace`, never to `layout`.

## A line cut short

A line told to end in an ellipsis where it does not fit is one that never wraps,
and its size is its natural one in any room, as every such line's is. WinUI
ends it with the ellipsis only where it last measured it: stood narrower than a
measure at no width, the line is cut at its place in the middle of a letter. So
in a narrower room WinUI measures it once more at that width, inside a measure,
and the answer - an ellipsis's worth shorter than the room - is read by nobody:
fed back into the room offered, it would measure the line for ever. Inside an
arrangement the size is the kept one and WinUI is asked nothing.

## A place XAML rounds

XAML arranges an element in whole pixels: a stack given a column of 347.5 points
is arranged 348 wide at 100 %. The stack's children were measured in its own
measure at 347.5; placed for 348 they would be measured again inside the
arrangement, which marks the layout for another pass, whose measure is at 347.5
once more. A text box holding words never settles so, and the window draws
nothing from there on. A layout another layout of StateUI's places therefore
arranges its children in the place it was given, where XAML's size is that place
rounded (`WinUILayoutView.roomGiven`).

## A layout that does not settle

WinUI measures and arranges until a pass changes nothing, and gives up after
some hundred passes with a layout cycle (`E_LAYOUTCYCLE`, `0x802B0014`;
its own stowed `AG_E_LAYOUT_CYCLE`, `0x88000FA8`), which ends the process as
an unhandled exception (`0xc000027b`) - a whole application, and on a scale
where the sizes it hands back stand a hair off what it was given, at its start.
The relay's application hears `UnhandledException`: a layout cycle is handled
there, told once as the host layer's complaint ([a layout that does not
settle](../../host/layout.md#a-layout-that-does-not-settle)), and the
application goes on, the pass ended where it stood. Any other exception goes
on to end the process as before.

An explicit `UpdateLayout` returns its HRESULT through the relay. The
conformance driver keeps the first failure of a test frame until it
replaces or closes the runtime. Reading placement or focus then reports
the failed call and its code. The adaptive row waits for the field to
have a nonempty native frame before requesting focus.

## A place between passes

A child's `Arrange` written outside its parent's arrangement does nothing, so
a view keeps the place it was last given and writes it according to when it
comes. Inside a pass - the host counts the arrangements under way - the place
is arranged at once. Between passes, as a display frame moves a traveling
child, the view asks the layout that placed it to arrange again
(`InvalidateArrange`); WinUI runs that arrangement before it draws the frame,
and the layout's arrangement gives the child the place it keeps.

A label or a button whose place travels is arranged at the frame the host
layer gives it, its words laid out where the box is bound - a button's cut
by the box on the way, a label drawing no ground arranged at its words'
frame, whole ([words on the
way](../../host/motion.md#words-on-the-way)). WinUI would keep a text's
words on one line anyway - it arranges nothing smaller than it measured -
but it cuts an element to the place it is arranged in, so the words' ends
would not be drawn until the place arrived.

## A place filled

A control's style aligns it inside the place its parent arranges it in - a
`Button` to the left and to the middle, at the size it asked for - where a
StateUI layout decides the place itself. So every element the host holds is
told to stretch across whatever place it is arranged in, once, as it is made:
the layout's place is the control's size.

## No room asked

WinUI arranges an element at no less than the size it last asked for in
`Measure`, and cuts it to the place it was given - so a child placed smaller
than its content would be laid out at its content's size and clipped, where
StateUI places it at its place and lets it draw past its edges. A StateUI
layout that another StateUI layout places therefore asks WinUI for no room:
its parent reads its size from the host layer's arithmetic (`naturalSize`), and
WinUI arranges it exactly where the parent puts it. A layout WinUI itself
places - the window's content, a scroller's document - answers with the room
its children take, within the room offered. A native control keeps its own
measure, and WinUI clips it as it clips any control given too little room.

Measuring a child again inside an arrangement, at its place, is no answer: the
child's new size tells its parent to measure again, the next measure asks for
the whole content, and the pass never settles.

## A figure's room

A shape is placed first and drawn for its room after ([what ends a
pass](#what-ends-a-pass)):
drawing writes its figure's size, which asks WinUI for a measure, and a view
waiting for one in a pass that only arranges - a band closing under a view that
fades - keeps the size it stood at, though its panel told it another. Drawn
after, the figure is measured in the same frame and stands in the room given.

## A change told upward

WinUI hears of a child's new size only as a change in what the child asks
for, and a StateUI layout placed by another asks for no room, as a picture
does. So a layout WinUI measures by itself - a picture read below it, words
changed - whose natural size has changed tells the layout placing it, which
measures again, and so on up; a layout measured inside its parent's own
measure is read there and tells nothing. A picture read after its layouts
were measured tells the layout holding it through the relay.

## Where a view stands

A view whose frame the tree reads - a handler for its changes, or a reading
by key - says where it stands on the display's next frame after a
layout pass or a scroll: its frame in its parent, its place in the window's
content, and that place from [where its page's safe area
begins](../../host/runtime.md#where-the-safe-area-begins), all in DIPs. The host hears
every StateUI layout WinUI arranges and every scroller's movement, and tells
the host layer every change of an ItemsView's view, which says it - WinUI's
compositor moves a list's rows and lays nothing out (host/items.md, `The
view moving`); it asks only the views that are read, in the order they were
made; a view that did not move says nothing, and one not laid out yet, by the
host layer's rule (`MountedElement.isLaidOut`, [where a view
stands](../../host/runtime.md#where-a-view-stands)), says nothing either, as a
display frame can come between its joining and the pass that places it. It
speaks on a frame rather than inside WinUI's pass, so what a handler renders
is laid out in a pass of its own.

## Right to left

A layout mirrors its children by the host layer's arithmetic, never by
WinUI's `FlowDirection` ([right to left](../../host/layout.md#right-to-left)).
WinUI hands an element's direction down to everything in it, and an element
told right to left under one left to right is drawn mirrored whole: a panel
would mirror its places a second time, and a picture, a figure or a gradient
would be turned. So a control takes its element's direction - its words, the
side its mark stands on, the end a slider fills from - and a layout and a
drawing (a picture, a figure, a canvas, the activity ring) stand
left to right, written so, never inherited. An ItemsView's items are placed
by WinUI's own list, which takes the element's direction - a grid fills from
the right - while each cell's content stands by the same rule. A toolbar
standing in content hands its direction to the row of command bars it holds,
which stands its leading actions at the reading's start. A web view stands
left to right: its page says its own direction. A
control told right to left is
mirrored whole by WinUI, its background with it: a gradient there runs the
other way.

## Scrolling

A ScrollView is a StateUI layout holding WinUI's `ScrollViewer`, which holds
the document the host layer's scroll arithmetic lays out - never smaller than the
viewport, and several children stacked down. The scroller is measured with no
room in the directions it scrolls: it measures its document without bound
there itself, so the extent is the document's, and asking for no room it
stands exactly where the layout places it.

The scroller says where its view stands through `ViewChanged`, and that the
user holds it through `DirectManipulationStarted` and `Completed`. The user's
movement is joined up to the display's next frame, which reports it to its
state and its handlers, and rests once it has stood still, as on every host
([a scroller's movement](../../host/runtime.md#a-scrollers-movement)).

## The program's move

`ChangeView` moves the view in a later frame, and its `ViewChanged` comes long
after the program's write has ended, so `ProgramWrite` cannot know it. The
host moves to a target kept within the scroller's reach, as the scroller
keeps it, and the host layer takes the view arriving within half a point of
it as the program's
([where a scroller stands](../../host/layout.md#where-a-scroller-stands)); a
target the view already stands at is not moved to at all, as the scroller
would say nothing of it, and a user's hold forgets the target. Until the view
arrives the scroller stands where the program sent it: a room changing in
that time keeps a scroller sent to its end at its new end
([a scroller's end](../../host/layout.md#a-scrollers-end)) by where the host
layer says it stands, not by the `ScrollViewer`'s offset, which is still the
one it left.

What a scroller keeps clear is its document's padding, and WinUI arranges no
view whose own place stands: the document alone would grow under a scroller
that never hears of it. So the scroller asks to be arranged as what it keeps
clear turns, and moves to its new end there.

## The pull to refresh

A scroller pulls through WinUI's own `RefreshContainer` (`WinUIRefreshView`),
which holds its `ScrollViewer` while the pull is offered: the container stands
over the scroller's room and the scroller in it; with the pull withheld the
scroller stands in the view again, as a disabled container would disable the
scroller with it. The container's `RefreshRequested` is the user's pull: the
relay holds its deferral - the spinner - and the host layer answers whether it
stays; where it does not, the deferral completes at once. A value of
`isRefreshing` the application writes asks the container for a refresh, which
WinUI raises within `RequestRefresh`: the relay holds that one unheard, and
false completes the deferral held. A list is not pulled: the container reads a
`ScrollViewer`, and an ItemsView scrolls in a `ScrollView`.


## Measuring a split pane

A split attaches its document directly to its panel before it measures its
children. It inserts the scroll viewer when the measured content overflows.
Inline controls can then measure with the window’s XAML resources on their
first pass. A toolbar or row of buttons in the pane receives its full width,
including the padding and border from each button’s style.

## Moving a scoped child

Before the destination inserts a scoped view, its previous panel removes that
view from its XAML child collection. The transfer keeps the same Swift mount
and XAML control. Either panel may come first in the new layout. WinUI rejects
inserting a control that still belongs to another panel.

## Words on the way

A text and a button stand their words in the frame the host layer gives them
while their box travels ([words on the way](../../host/motion.md#words-on-the-way)):
the words' element - a text's block, a button's content - reaches past the
room it stands in by its `Margin`, so WinUI lays it out at the frame's size,
and a `Clip` on that element, never on the element the tree clips, cuts it
at the room's edge, as WinUI cuts no child a negative margin carries past
its border. WinUI cuts a control's content at its padding's edge, so a
button folds its padding into its content's margin while the frame stands,
writing the padding only as the frame comes and goes. WinUI rounds a margin
to its pixels as it lays out, so the relay writes the margin on them and
hands back the reach it stands at, which the view's measure takes back - a
reach taken back unrounded measures a fraction off, and a layout no patch
said lands its box. A margin changes WinUI's own measure, so each frame's
coming and going measures the layouts above the words once more.

A text bound while its room travels by itself ([a sidebar
sliding](../../host/motion.md#a-sidebar-sliding)) is sized by the host
layer, never by its words, and the layout's measure measures it in WinUI at
that size, its words' frame standing, as every shown child is. WinUI
measures a border again at the last constraint it was given; left at
another width, the words' room - the border less their margin - is the
frame's no longer, and a border its measure keeps wider than its place
stands wider and is cut, its words laid out at a width of their own, or not
drawn at all.
