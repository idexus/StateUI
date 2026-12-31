# Drawing on GTK

What the GTK host draws itself: a layout's box, a shape, and a child
placed by an engine's run. Each is a `StateUIPanel` whose snapshot the host
answers ([the C API](c-api.md#a-subclass-from-swift)).

## A layout's box

A layout draws its own box in its snapshot, before its children: the fill -
a color, or a linear or radial gradient over the box in fractions of its
size, a radial one a circle reaching as far across as down
([brushes](../../types/brushes.md#geometry-in-fractions)) - inside the
outline, then the outline's stroke inside its edge, so the
stroke never spills over the place the layout was given. The outline is a
rectangle, a rectangle with rounded corners, a capsule or an ellipse, each
GSK's rounded rectangle. A stroke is drawn in one color: a gradient's first stop.

A layout that clips cuts what it holds to its outline as it draws it, and
its widget's overflow is hidden (`gtk_widget_set_overflow`), so a child cut
away also takes no click. A layout
that does not clip cuts nothing.

## A view's background

A view's background is the ground under its whole frame: the host's style
sheet fills the widget's own CSS box with a class (`GTKStyleSheet.fill`),
which GTK paints under whatever the widget draws - a field's box is its
field, as GNOME's applications show one. A brush gives its first color; a
layout paints its box with the whole brush. A switch takes none: GTK paints
its box as the track, so a color there would recolor the track.

## A widget's own box

GTK sizes and draws a widget's own box - the room between its edge and its
content - from CSS alone. The host keeps one style sheet for the whole
display, and a rule in it for each value asked for, a class named for what
it says - `stateui-padding-24-8-12-4`, a header bar's colors
`stateui-bar-b512BD4FF-fFFFFFFFF` - which a widget wears to take it and takes
off to give it up. The sheet stands above the theme, so its rule wins over
the theme's own for the same widget. A rule is written the first time its value is
asked for and stays, the sheet written again sorted by class name; a value
that moves every frame has its own road, never a rule a frame.

## The application's pictures

The application's pictures stand in an `Images` folder beside its
executable, which the run script fills from the application's
`Resources/Images`, and the tree names each by its file. Where the tree asks
for a PNG the folder holds as an SVG, the SVG is shown: the application's
pictures are written once, as SVGs, for every host.

A picture shown as an icon is a `GtkImage` of the file's icon, a given number
of logical pixels across: GTK reads the file - an SVG through gdk-pixbuf's
loader - at that size times the display's scale, and again when the scale
changes.

## Icons

An icon is the theme's symbolic icon, by its freedesktop or Adwaita name
(`PlatformIcon.themeName`). Where the theme holds none - Adwaita draws no heart, no
`emblem-favorite`, and no split's panes, no `panel-right` or `panel-bottom`, which Ubuntu's Yaru draws - the host
brings
its own, as GNOME's applications bring theirs: a symbolic SVG of StateUI's
own drawing, written once to a folder of the user's runtime directory that
the theme then searches (`GTKIcons`), so an image and a bar find it by
name alike (`PlatformIcon.name(in:)`). The [open lock](../../host/layout.md#an-icon)
uses its own symbolic name on every theme.
An image stands it at the theme's normal icon size, 16
logical pixels, where nothing gives it room, and fills the room it is placed
in by its aspect: the theme gives the icon at that size times the display's
scale, and the image draws it in the color of the words around it, so a
button's, a heading's and the dark theme's colors reach it. On a bar it is
a `GtkImage` of the icon's name, which GTK colors itself.

A picture's bytes are read into a texture as they are given, at one pixel a
logical pixel.

## The shapes

Each of the seven shapes is a panel drawing its geometry with GSK's own paths
in its snapshot, for the room its layout gives it, again whenever that room
changes. A rectangle and an ellipse fill the room, drawn half their outline in
from its edges so the outline stays inside; a rectangle's corners are each
its own radius, an ellipse a rounded rectangle whose corners meet. A line, a
path, a polygon and a polyline draw their own geometry, with arcs expanded
by `PathGeometry.arcsAsCubics` and placed in the room by the host
layer's rule ([a shape's own geometry](../../host/layout.md#a-shapes-own-geometry))
from the bounds GSK measures. The fill and the outline are the shape's
brushes painted through the path - a gradient runs across the shape's room,
widened by the outline's width on every side; dashes, gaps and their offset
are outline widths in StateUI and lengths in GSK, so they are multiplied by
the width. A shape has no size of its own: it takes the room its layout gives
it.

## A canvas

A canvas is a panel that replays its drawing on GTK's snapshot, in order,
within its own room - an instruction reaching past it paints nothing: the
host layer reads the instructions and keeps the pen
([drawing](../../types/drawing.md)), a state saved and put back is the
snapshot's own, and an arc is the host layer's curves. Outlines and fills are
GSK's paths - a rectangle, a rounded one and an ellipse as GSK's rounded
rectangles - and words are a Pango layout of the pen's size, placed across and
down their room and cut to it. A press on it is a view's, heard as every view
hears one, where it is in the canvas.

A rectangle and an ellipse take their transform the same way, drawn under it
on the snapshot; a line, a path, a polygon and a polyline are placed with it
by the host layer's rule (`ShapeArithmetic.placement`).

## A placed child

A ZStack whose places a state drives stands each child where the run says, and
draws it as the run says - moved, turned in its plane and scaled, and as
opaque as the run makes it - over the child's own transform and opacity, a
tilt in depth among them. The
run's order is the drawing order: the panel holds its children back to front
in that order, which is the order GTK draws them in and the reverse of the
order a click tries them in, so the one drawn in front takes the click. A
placed grid's second child is its shade, drawn as opaque as the run says.

A test reads what is drawn: the widget drawn afresh from its parent, as a
frame's paint draws it, rendered to a texture by its window's renderer and
read back as premultiplied color, sampled at the points the test names. A
widget's own paintable shows only the drawing GTK last kept, which a layout
since has thrown away.
