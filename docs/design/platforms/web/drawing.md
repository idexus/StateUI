# Drawing on the Web

A shape is SVG; a box a view paints of its own - a layout's, a button's - is
CSS. Both take StateUI's brushes as the host layer reads them (`HostBrush`),
so a color, a line's gradient and a point's gradient mean the same on every
host.

## A shape

A shape is a box with no size of its own, as on every host - it takes the
room its layout gives it, and none along a stack - and over that box an
`<svg>` holding one `<path>` and the `<defs>` of its brushes, drawn again
whenever its room changes size. The trap: an `<svg>` as the view itself,
sized `100%`, would take the stack's whole height, and what stands after it
in the stack would fall out of the window. A rectangle and an ellipse fill
the room, set in by half their outline so the outline stays inside it, a
rectangle's corners fitted as the host layer fits a box's
(`BoxArithmetic.fitted`). A geometry of the shape's own is written from the
host layer's flat commands and placed in the room by the host layer's
arithmetic (`ShapeArithmetic.placement`) from the bounds the browser measures
for its path, as its content mode says; a transform the shape carries is six
finite numbers or none (`ShapeArithmetic.transform`).

Where the dashes start is written whether or not the outline is dashed, as
the tree says it. An outline keeps its width however the path is placed or scaled
(`vector-effect: non-scaling-stroke`), its dashes measured in its width as the
host layer measures them (`ShapeArithmetic.dashLengths`). A gradient is an
SVG gradient of the shape's own, in the page's units over the room and one
line width around it, so a fraction of the shape means the same in its fill
and its outline; a color is the path's own `fill` or `stroke`. The page's
units are the path's own user space, which its transform places, so the
gradient carries that transform undone (`gradientTransform`,
`WebSVG.inverse`) and stays over the room however the path is placed.

The trap: a gradient in the units of the path's bounding box would follow a
placed or dashed path rather than the room, and stretch with its aspect; the
room is the one geometry every host draws a shape's brush over.

## A brush on a box

A box's fill is its CSS `background`, its outline its `border` inside its
edge, its shape its `border-radius` - a shape the tree states, square corners
too, over the look's own; one unsaid leaves the look's. A color is the color
itself; a gradient
is a CSS gradient written for the box's size in pixels, so the box follows its
own size with a size observer and writes it again as it changes.

A line's gradient stands on CSS's own gradient line as the host layer places
it ([drawn by CSS](../../types/brushes.md#drawn-by-css)). A point's gradient
is a circle around its center, as far as the host layer's reach
(`HostBrush.reach`).

An outline of a gradient is a transparent border with the box's background in
two layers: the fill cut to the inside (`padding-box`), the outline's gradient
to the whole box (`border-box`), which the border shows. A button with a look
of its own and no outline loses the stylesheet's border, so a button the
application draws carries no frame of the page's.


## A blur

A page has no blur and no glass of its own: a box's blur is a
`backdrop-filter` of what lies behind it - 12, 18, 24, 32 or 40 pixels from
ultra thin to ultra thick, saturated as the platforms' blurs are - under the
blur's own color, the theme's stand-in, with its tint laid over both as a
second background layer. Glass is drawn as the blur as clear as it is, which
the register records as missing (☑️). The driver reads the filter back to its
blur. Every look blurring nothing - a color, a gradient's outline, none - says
no filter, so a blur goes with the look that said it.

## A figure made of a material

A shape whose fill is a blur stands, under its `<svg>`, a box of the page's
blur - a `backdrop-filter` under the blur's color and its tint, as a layout's
box draws one (`WebBox`) - cut to the figure by a mask: an SVG image of the
figure's path, its transform and its fill rule, the box's own size. A clip
path does not do: the browser cuts the box's color to it and leaves the
filter's blur over the whole box. The path then fills nothing; its outline
stands over the blur. A page has no glass: glass is drawn as the blur as clear
as it is.

## A canvas

A Canvas is a `<div>` taking the room its layout gives it, with a `<canvas>`
laid over it whole: the surface's bitmap - the room at the screen's own
density - takes no room of its own, which a canvas standing in the layout
itself would, growing each time its bitmap followed its size. The drawing
is the host layer's instructions and pen (`CanvasInstruction`, `CanvasSettings`),
its arcs the host layer's curves (`CanvasArithmetic.arc`), its rounded
rectangles' corners fitted as a box's are; Swift turns them into one list of
numbers and words (`WebCanvasDrawing`) the relay replays on the 2D context in
one call, cut to the room, and again whenever the room changes size or the
screen's density turns - a window moved to another screen, the page zoomed:
the relay follows one media query of the density standing, asked again after
each turn. Words
wrap at their room's width in the system's font, placed across and down it
as their alignments say. A press on it is a view's, heard as every view hears
one, where it is on the canvas - and a finger is the page's to scroll with, as
over every view, until the canvas or what holds it hears the hand
([input](input.md#a-press-dragged-and-a-pinch)).

