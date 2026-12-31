# Drawing on Android

How the Android Views host paints what a view is drawn with rather than what
it holds: a shape and the brush that fills it, a layout's own box, a
child an engine places, and the application's pictures.

## A shape and its brush

A layout's own box and any background that is not one plain color are
drawn by one drawable of the host's, `StateUIShapeDrawable`: a rectangle, a
rectangle with rounded corners - a capsule's half its shorter side - or an
ellipse, filled with a brush and
outlined in one color. The Swift host tells it every part as the host layer
reads a box ([a box](../../host/layout.md#a-box)) - the shape's kind, each
corner's width and height in pixels, the brush's kind, its stops' colors and
offsets and its whole geometry, the outline's color and width - and it
builds the gradient for the bounds it is drawn at, so a gradient's points stay
in fractions of the thing painted, as
[brushes](../../types/brushes.md#geometry-in-fractions) says. A radial
gradient's reach is the host layer's circle, worked out in Swift for the size
the drawable is drawn at, and told again as that size changes: wherever Swift
places the view, and for a layout's own box where Android places it too. A
plain color stays the view's own color background; a background cleared
gives back the one the view was made with.

A corner is round and no more than half the shorter side within the
outline, so a radius wider than a short box rounds its ends whole. Swift fits the corners to the size its view is placed at, and again each
time that size changes; the drawable draws them as given. A view clipping
to the shape cuts with one radius, the top left corner's narrower way, as an
outline takes it.

## A layout's own box

A stack, a grid, a ZStack or a scroll view paints its own box. A plain
color with no outline, shape or cut is the view's plain background, as on
any view. An outline, a shape or a cut gives the layout a shape drawable
instead, made the first time one is said: the background fills the shape,
the outline is drawn inside the bounds, half its width either side of the
shape's edge being inside, and never pushes a child in - that is the
padding's work. With `clipsContent` - on a scroll view, with any shape - the
view clips to the drawable's outline, so a picture in a rounded card has
rounded corners; without it nothing is cut, the shape drawn all the same.

## A faded layout

A layout fades as a whole: what it holds is drawn at its opacity together,
as one picture, wherever it stands - a view a transition carries past the
layout's edge, or one a move stands outside it, fades with it. Android
draws a faded view through a layer as large as its bounds, which would cut
whatever a layout draws past them, as every layout may; so a layout draws
its own opacity (`StateUIViewGroup.onSetAlpha`), through a layer as large as
what it may draw. The trap: tiles switched from a grid back to a row
mid-way stood cut flat at the leaving layout's bottom for three frames.

## A placed child

A custom layout's placement run stands each child of a ZStack at a
rectangle of its own and draws it moved, turned, scaled and faded about its
center, over whatever the child's own properties say. Android keeps one
translation, rotation and scale per view, so the host layer composes the two
(`HostDrawingTransform.under`): rotations add, scales multiply, and the view's
own translation is turned and scaled by the placement's before the
placement's is added. That is exact while the scales are the same on both
axes, which is what a placement draws.
The opacities multiply, and the view's own opacity is still what its
animations start from.

A higher rank is drawn over a lower one because the layout draws its
children in that order, back to front, which is also the order a touch
reaches them in; nothing is moved in the group, so nothing is laid out again
for it. The order is set when a run or the children change, never while
Android lays the layout out. A run that follows another stands its children
at once, without laying out anything around the layout: its places need no
room. The shade a placed layout lays over a card is the holder's
second child, drawn at the run's shade.

## Drawn over a layout

The ground and the line an inset draws while content passes under it, and the
lines along a page's bars, stand over a layout and take no room in it. They
turn as the list under them scrolls, and as it is laid out - while the page's
own pass still goes on. Android loses a layout asked for there: a view whose
parent was laid out already marks it and every view up to the page as asking,
and the page, laying out, clears its own mark alone. The views between keep
theirs, so the next ask stops at them and no pass ever comes. So nothing drawn
over a layout asks for one: an inset's layer holds its ground and line from its
first place on (`AndroidZStackView`), and each is drawn or left undrawn where
it stands (`AndroidView.setDrawn`, `INVISIBLE` and never `GONE`). Taking a
first background asks for a layout too, so the ground takes its own as it is
made, before a layer holds it.

## Pictures

A picture crosses as a file name, and the files are the application's
`Resources/Images`. Android draws no SVG, so the build draws each SVG three
times over, in sRGB, as `<name>@3x.png`, and copies every other picture as it
is, into the APK's `images` assets; only what changed is drawn again. At run
time a name finds a file of its own name first, kept at one pixel a point,
then its drawing three times over (`PictureArithmetic.drawnFiles`).

An image is measured at its picture's own size in points, read from the
file's header alone: the size is at the display's density, and Android's own
measure would scale it a second time. The four aspects are Android's four
scale types, and an image cuts what it draws to its bounds, since a StateUI
layout does not. A picture is read, measured and drawn at the host's own
density: its drawable targets that density, where Android's would take the
system's.

A picture's pixels are read when its view is placed, at the fewest the view
needs: one pixel in two, four, up to sixteen across and down, while the
picture's own pixels read still cover the view, then scaled to the display's
density. Android thins a picture before it scales it, so a picture drawn at
fewer pixels a point than the display - bytes, at one - is thinned by its own
pixels, not by its size on the display: thinned by that, it would be read at
fewer pixels than the view shows and drawn coarse. A card
showing a picture three times smaller than it was drawn holds a quarter of
its pixels, in memory and on the GPU alike. A StateUI layout measures a
height it has not settled yet, so the size a view is placed at is the one
that decides; a size given whole by a parent of Android's decides as well.
The bitmap says the density a whole one would have, so Android draws it at
the picture's own size. It is read again only for more pixels, never for
fewer, so a size in motion does not read it every frame, and a picture
shown centered, at its own size, is read whole. Views showing the same
picture at the same thinning share one bitmap, and the last to leave lets it
go; only a bar's and a tab's icons are kept for as long as the host runs.

A view's first reading is made at once, so it shows its picture with its
first frame. Every later one, for more pixels, is made beside the UI thread
while the view shows what it holds, scaled up: one reading of a picture at
a thinning, however many views wait for it, told to each still waiting as
it lands. A view that leaves, or comes to show another picture, takes
nothing, and a reading no view takes is let go at once. The trap: a PNG is
inflated whole however thinly it is read - some fifty milliseconds for a
card 1200 pixels across on a phone - so a ring of eight cards growing past
a thinning under two fingers, read on the UI thread, stopped the pinch for
half a second.

A picture with frames - a GIF or a WebP of more than one - is decoded as
Android's animated drawing (`ImageDecoder`, `AnimatedImageDrawable`) and
shown in place of its bitmap, scaled by the view's scale type. It runs its
frames as the Image is told, or where it is told nothing, and stands on the
frame it reached while it is told it does not; a view that leaves stops it. The conformance case reads whether
the drawing runs (`isRunning`), on a GIF of the tests' own.

## Icons

The host packages each icon as a vector drawable. The set uses Material
Symbols and StateUI's [open lock](../../host/layout.md#an-icon).
The host puts the drawables among every application's resources
(`Resources/drawable/stateui_icon_*.xml`, copied into
the APK's as it is built; THIRD-PARTY-NOTICES) by the icon's name in Android's
form of a resource's, lowercase words joined by `_` (`stateui_icon_split_right`), drawn into a square of
Android's icon size, 24 points, and kept as a mask of how opaque each pixel is
(`ALPHA_8`) - drawn without the drawable's own tint, which a theme often
makes partly opaque, so the mask holds the shape whole. What shows it colors it: an image in the theme's primary words
color (`textColorPrimary`), as a label beside it; a bar, a tab and a menu
in the theme's color for controls' icons (`colorControlNormal`); a button in
its words' color, again whenever they change. The bitmap kept holds no color, so a
change of theme leaves none behind.

Material Symbols keep their drawing to the middle 20 of their 24 points, a
margin of 2 round it that a few reach into (a warning's triangle, a lock).
A square the tree writes for a button's icon (`iconSize`) holds that middle:
the glyph is drawn larger by 24/20 about the square's middle
(`PictureArithmetic.iconCanvas`, `AndroidPictures.iconLiveArea`), its margin past
the square on every side, by an inset drawable whose inset is negative - so
nothing is cut, and a glyph stands as large in its square as an SF Symbol in
the same square on Apple's platforms. The button measures by the square and
its padding, not by the icon's own 24 points.

A picture's bytes are read as a file is, at one pixel a point, their size
from their header; nothing keeps them once no view shows them.

## Shapes

A shape is one view of the host's, drawn on its own canvas: a rectangle or an
ellipse fills the view, inset by half its outline so the outline stays
inside, and is moved by its render transform; a line, a path, a polygon or a
polyline is its own geometry, placed in the view by the host layer's rule
([a shape's own geometry](../../host/layout.md#a-shapes-own-geometry)) from
the bounds Android measures it at, then moved by the transform. Swift works
the six numbers out each time the room changes, and the view draws by them.
A path's arcs come as cubic curves from `PathGeometry`. The geometry crosses
as one array of commands in pixels, and the brush, the outline, a
rectangle's corners - fitted as a box's are - and the six numbers one call
each. The fill is the brush
every shape of the host's paints with; the outline is a color - a gradient's
first - and its dashes count in the outline's width, as StateUI's do. A
shape asks for no room of its own.

## A canvas

A canvas is one view of the host's that replays the drawing's instructions on
its own canvas, in the order they were written, inside its bounds, in points:
the canvas is scaled once by the display's density. The whole drawing
crosses in one call - each instruction's kind, colors, a text's alignments
and index and a path's count of curves as ints, its numbers as floats, its
text as strings - so a drawing of a thousand instructions is one crossing,
not a thousand. The three lists are the host layer's
([three lists for a relay](../../types/drawing.md#three-lists-for-a-relay)):
a record that does not read whole is left out, as every host leaves it out,
and the relay stops at a record that runs past the lists' ends, drawing what
stands before it; a path's arcs and an arc of an ellipse come as the curves
they run along, so a whole turn fills the whole oval. Text wraps within its
rectangle, stands across and down it as the instruction says, and is cut at
its edges. A press on it is a view's, heard as every view hears one, in its
own points; the canvas asks for no room of its own.
