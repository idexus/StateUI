# Drawing on WinUI

How the WinUI host paints what StateUI draws of its own: a layout's box and
the brushes it is painted with, and a child a placing layout stands and draws
([layout](layout.md)).

## A box and its brush

A layout's box - its background, outline, shape and cut - is a WinUI shape
behind its children: a `Rectangle`, its corners rounded by one radius, or an
`Ellipse`, filled with the background and outlined by the stroke. The host
holds the shape as a view of its own, the first child of the layout's panel;
the panel measures it in every pass, so no pass is left unsettled, and places
it over the layout's whole size in each arrangement. A box that paints nothing
is let go of, and one whose outline turns from a rectangle into an ellipse is
made again, the two being different elements. Swift fits the radius to the
box's size ([a box](../../host/layout.md#a-box)), a capsule's at half its
shorter side, and paints it again at each new size, so the `Rectangle` is told
the radius it draws; a button's corners are fitted the same way.

A brush crosses as its parts ([brushes](../../types/brushes.md)) and becomes
WinUI's own: a `SolidColorBrush`, or a `LinearGradientBrush` or
`RadialGradientBrush` whose points are fractions of the painted box, as
StateUI's are. WinUI reads a radial gradient's radius per axis, each a
fraction of its own side, which would stretch StateUI's circle over anything
not square; so the host hands it each side's share of the one reach
(`HostBrush.reach`) for the box's size, and a view painted with such a brush
paints it again at each new size. A shape's brushes are mapped over its
figure's box - the room less its outline, or its own geometry as placed.

Layouts and filled shapes use a native `AcrylicBrush` for a blur.
The same figure that holds a gradient clips the acrylic to its outline.
`WinUIGround` supplies the tint, luminosity and fallback color. Glass uses
its fallback blur thickness. The conformance driver reads the brush on
the figure, including after a change of material.

The cut is a clip on the panel's composition visual, a rounded rectangle or an
ellipse of the layout's size, written in the arrangement that gives the size
and only where it differs from the last. `UIElement.Clip` takes only a plain
rectangle, and a panel's own corner radius cuts none of its children.

## A view's background

A view's background is the ground under its whole frame, painted the way
WinUI's own templates paint one (`stateui_winui_set_background`): a control's
`Background` and the theme resources its template draws that ground from -
a check box's, checked or not (`CheckBoxBackgroundUnchecked`, `CheckBoxBackgroundChecked`,
`CheckBoxBackgroundIndeterminate`), the container of a switch or a slider
(`ToggleSwitchContainerBackground`, `SliderContainerBackground`), the field
of a text box, a search box or a number box (`TextControlBackground`), of a
combo box (`ComboBoxBackground`), of a date picker
(`CalendarDatePickerBackground`) and of a time picker
(`TimePickerButtonBackground`), each in every state - and a panel's
`Background`. A canvas clears its surface to its ground as it replays its
drawing - a brush's first color alone. A layout paints its box, a label its
words' ground, a button its face. What paints no ground of its own takes
none: a figure - a shape - and a picture, and the progress bar
and ring, whose `Background` is their track; their pages in the dictionary
say so.

## A placed child

A ZStack whose places a state drives stands each child where the run says, and
draws it as the run says - moved, turned, scaled about its center, and as
opaque as the run makes it - over the child's own transform and opacity. The
run's order is the drawing order: `Canvas.ZIndex`, which every panel honors,
ranks the children without moving them in the panel, so nothing is laid out
again and a click reaches the one drawn in front. A placed grid's second child
is its shade, drawn as opaque as the run says.

A test reads what is drawn: the relay renders the element through
`RenderTargetBitmap` and samples it at the bitmap's own scale - its pixels
over the element's size - as a large element's bitmap is rendered smaller
than the screen shows it. The bitmap holds only what is drawn, from the first
thing drawn, so a panel with no background is painted clear while it is
rendered, and the bitmap then begins at its corner.

## A tipped view

A view is moved, turned and scaled flat by its render transform, about its
pivot. A tip - `rotationX`, `rotationY`, seen from the core's perspective
distance (`HostDrawingTransform.perspectiveDistance`) - is a
`Matrix3DProjection` laid over that: the core's `HostDrawingTransform.tip`,
about the pivot the translation moved, so the flat drawing, then the
projection, is the transform's whole matrix, as every host draws it. A view
that tips nothing has no projection.

## The shapes

Each of the seven shapes is one WinUI `Path` in a figure of the relay's (see
[what assistive technology meets](controls.md#what-assistive-technology-meets)),
whose geometry the host hands over for the room its layout gives it, again
whenever that room changes. A
rectangle and an ellipse fill the room, drawn half their outline in from its
edges so the outline stays inside, as WinUI's own `Rectangle` does - the
outline drawn, none without a color (`BoxArithmetic.outlineWidth`), while
the `Path` holds the width the tree gave - then
moved by their transform; a rectangle's corners are its own arcs, each
corner its radius. A line, a
path, a polygon and a polyline draw their own geometry, with arcs expanded
by `PathGeometry.arcsAsCubics` and placed in the room by their
aspect: fitted, covering, stretched or at their own size, centered, then
moved by their transform, as every host places them
([a shape's own geometry](../../host/layout.md#a-shapes-own-geometry)). A
curve after a close, with no move between, begins a figure of its own where
the closed one began. A closed `PathFigure`
takes no segment after it, which would run the two figures into one. WinUI
measures the geometry's bounds, once for each geometry, and the host hands
the relay the place the arithmetic gives for the room; a geometry left where
it stands takes no transform, since WinUI draws nothing of one given the
identity. A shape has
no size of its own and asks its layout for none: it is drawn in the place its
layout gives it. WinUI cuts an element to the place it is put in where it
measured larger, so a figure a lean or a cap takes past its room would be
cut there: the figure measures its `Path` with no bound, which tells how far
it reaches, and puts it in a place from the room's corner as far as that -
the frame StateUI reports stays the room. Dashes, gaps and their offset are outline widths in WinUI
as in StateUI. A mitered corner's limit WinUI measures from the corner's
point against half the outline's width - StateUI's own ratio - and past it
cuts the miter short where the other hosts bevel it; a square corner of a
rectangle adds no segment of its own, as one of no length would leave the
joins beside it no direction.


## A canvas

A Canvas replays its drawing with Direct2D, the drawing API WinUI itself
draws with. The canvas is a panel of the relay's with no size of its own,
painted with a `SurfaceImageSource` that Direct2D draws into: the drawing
crosses in one call as StateUI's three lists
([three lists for a relay](../../types/drawing.md#three-lists-for-a-relay)),
the relay keeps it, and on the next display frame replays it on a surface of
the canvas's size in pixels at the window's rasterization scale, cleared
first, so everything is cut at the canvas's edge. The canvas draws again when
it is given another drawing, another size or another scale, and when WinUI's
surfaces lose what they held; a device Windows takes away is made again, and
the drawing with it. One Direct2D device, and one DirectWrite factory, serve
every canvas.

The canvas hears its loading, which asks for a drawing, and never its
unloading. WinUI tells an element taken out and put back before it loaded -
a tabbed view holding its page again as the window takes its tabs - that it
unloaded after it has loaded again, and a canvas stopping there would lose
the drawing waiting for the next frame and stand empty until something else
asked for one. What the canvas listens to beyond
itself - its root's scale, the surfaces' loss - it hears for as long as it
lives, through references that do not hold it.

The replay keeps the colors, the widths, the text size, the opacity and the
transform as the instructions set them, a saved set on a stack. A wedge, an
arc of an oval and a path each arrive as curves - an arc as the host layer
works it out, a whole turn the whole oval ([three lists for a
relay](../../types/drawing.md#three-lists-for-a-relay)) - filled by the
nonzero rule. Text is DirectWrite's, in the
system's family - Segoe UI Variable where Windows has it - at 14 until the
drawing says otherwise, wrapped in its box, set in it by the two alignments,
and cut at its edges by a layer, which cuts a turned box exactly where a clip
takes its bounds.

A press on the canvas is a view's, heard as every view hears one, in DIPs of
the canvas. The canvas's background is never empty, so the whole canvas is
hit, drawn on or not.
