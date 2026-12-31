# Layout on UIKit

How the UIKit host stands the tree's views where the host layer's arithmetic
puts them.

## A layout and its children

A layout is a view of the host's own: it measures its children by the host
layer's arithmetic - a layout child by its own measurement, a control as
UIKit fits it - keeps what it measured until something in it changes, and
stands each child by its bounds and center, on its way there where the
layout moves. A change that alters a size is measured again up to the
window; one that does not - a color, a value - measures nothing.

## One view, one layout

A view stands in one layout at a time. Every way a layout stands a child - in
itself, in its box's glass, in a split's pane - takes it (`UIKitLayoutView.take`),
which has the layout the child stood in let it go first: no item of that
layout names the child any more, and a split lets the pane that held it go
with it. Two layouts both naming one view would take it back from each
other in turn as each lays itself out - each `addSubview` asks the other's
layout again - and one layout pass would never end.

## A view kept as it leaves

A stack, a grid and a ZStack keep a child that left
(`UIKitElement.keepsExits`). The tree hands a layout its active children as
items and, apart from them, the views of those kept as they leave
([a view kept as it leaves](../../host/tree.md#a-view-kept-as-it-leaves));
the layout is told the kept first (`keep(_:)`), then its items. A leaving view is
no item's: it stays a subview at its last bounds and center, drawn after the
view it stood after ([drawing order](../../host/layout.md#drawing-order)) -
`keep(_:presented:)` says each by its mount - while its opacity, its move and its scale travel to its exit's
effect and the rows around it close over its place under the layout's own
motion. Found leaving, it takes no touch - a touch reaches what stands
behind it - and assistive technology meets nothing of it. A view kept no
more is taken out as its holder is arranged again, which the tree asks as
the exit ends.

The trap is the early return of an arrangement of the same items: an exit
ending changes no item, so the views kept are said apart from the items and
before them. A second way to set a layout's items is another: a scroller
sets its own, and a call past it would stand its children in the wrong
view - there is one `setItems`.

## A control born with a size

UIKit makes some controls at a size of their own - a stepper, a spinner, a
date picker - before any layout touches them. A view says where it stands
once a layout placed it, StateUI's or its toolkit's giving it a size
([where a view stands](../../host/runtime.md#where-a-view-stands)); read as
it is, a size the control was born with would pass for a layout's, and a
handler of its frame would hear the control at its parent's corner before
the layout placed it.

So the host reads UIKit's size only for a view no layout of StateUI's holds
(`UIKitElement.sizeUIKitGave`) - a page's root, which UIKit's own layout
sizes. A view a layout of StateUI's holds says where it stands once that
layout placed it, and never by its size.

## A compact picker sized by its value

UIKit's compact date picker is as wide as the day or the time it shows, and
tells it late: a value written changes its words only as the picker is next laid
out, and until then `sizeThatFits` answers for the words before. A row measures
first and lays out after, so each value would stand in the width of the one
before it: too narrow, the picker writes its day short - `10/11/2027` for
`10 Nov 2027` - and too wide for the row measured, the time beside it wraps
under the day, over what follows.

So the picker writes at once (`UIKitCompactPickerView.writeValue`): what it holds
is laid out as its value is set, by the program or by the user, and the size it
then answers is the value's own. Its insides alone are laid out - the picker's own
`layoutIfNeeded` would lay out every view waiting around it, in the middle of a
patch. A picker just come into a window, or whose text size changed, writes only
once that layout is over, and asked inside it answers as before, so it waits a
turn. Whenever the size is another, the picker says so and the layouts around it
measure it again (`UIKitSizedByItself`, the road a picture come takes too).

## Scrolling

A ScrollView is a layout holding UIKit's own scroll view over the whole of
its room, and in it a document the host layer's scroll arithmetic sizes -
never smaller than the viewport, as wide as it where the scroller moves only
down - with the content standing in it; several children are stacked down in
one. A page's scroller let under the bars at any of its edges keeps them clear
(`UIKitScrollClearance.keep`): its content inset and its indicators' on every
edge, its offsets counted from its first content kept clear, and its end kept
where the clearance changes; its document is laid out in the room between
the edges it keeps clear across the way it does not move
([the safe area](../../host/layout.md#the-safe-area)).

What the user does to it is said on the display's frames by the host layer's
reading of it: a finger taking the scroller holds the movement, its moves are
joined until the next frame, and the movement rests where the finger lets go
without a throw, where a throw runs out, or once the scroller has stood still.
An offset the tree writes moves the scroller within its reach as the program's
move, heard by nobody; one written before the first layout waits for it.
A drag of a scroller, or of a list, takes the keyboard down with the finger
([the keyboard down](../../types/keyboard.md#the-keyboard-down)).

UIKit pulls a scroller's offset back within its reach whenever its frame is
set - set again to the same frame too - so the host sets the frame only where
it changed. What the user does to the scroller lays the page out again on the
next frame wherever a view reads the offset - a label saying how far down -
and a frame set every time would fold the rubber band at the edge back each
frame, under the finger still pulling it: the stretch would shake rather than
stretch.

## An inset arriving

An inset whose view comes to show something - a foot empty until its page has
something to say there - goes from no height to a height in one layout pass.
UIKit runs that pass inside its own animations: its slide of a sidebar shown
for the first time, a page pushed. Placed there, the inset's layer, the view in
it and the scroller it makes room on each travel from where they stood, down
from the page's top. So a chain in which a view arrives stands its views, and
lays out everything in them, outside any animation
(`UIKitZStackView.arrange(in:)`); one moving with its page moves as the page
does.

A sidebar hidden since the launch was laid out too, though in no window: with no
bar over it and no home indicator under it. The window's safe area comes to it
inside UIKit's first slide, and the foot, standing already, would travel to its
place - from the page's top where its arrangement holds it. So a page and an
arrangement stand laid out as they appear, outside any animation
(`viewIsAppearing`): UIKit has put them in the window by then and told the safe
area, but marked nothing for layout, so they mark themselves. What slides after
that is the column, whole.

The blur UIKit draws at a scroller's edge, under the foot and under the bar, is
UIKit's own view, and it makes it later still: in the scroller's layout inside the
slide, where it grew from nothing to its place, its layers after it. A scroller
new in its window therefore stands its blur as each of its layouts ends, until the
turn does (`UIKitWindowEntry`): the blur's own layers are laid out at once and the
travel UIKit gave them is taken away. From the next turn on they move as UIKit
moves them - with the keyboard, with a room that turns.

The layout itself stays UIKit's. A collection whose first layout in its window
runs outside the animation loses its place as its cells are measured and comes to
stand at its last items, and a view laid out from inside a collection's own layout
takes away the cells it is bringing.
