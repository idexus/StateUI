# The look of the Web

The Web host looks like a current web page, not like another platform's
application: one stylesheet of the host's, `stateui-web.css`, gives the window
its bar, the sidebar, the pages and the controls their look, light or dark as
the user's system is - a control in the window's room, on a sheet, over
every page and in a popover alike, as the rules for controls name all four.
What an application says of an element's look - a
color, a font, a box, a shape - is that element's own style, which wins over
every rule of the stylesheet, so the application's look is always the one
shown.

## The parts

The page's colors, its radius and its bar's height are CSS variables on the
root, each color one `light-dark()` pair of the light appearance's and the
dark's. The font is the system's own. The window's bar stands over the room,
whose rows pass under it, translucent and blurred where the application paints
it nothing; its items are plain unless a look is said, and on glass - a veil of
the bar's own foreground color - the buttons of one group share one capsule.
The sidebar is a surface of
its own beside the page, a drawer over it where the page is narrow. Buttons
and fields take a border, rounded corners and a ring in the accent color
where the keyboard's focus is; a checkbox, a radio button, a slider and a
progress bar take the accent color. A ScrollView's scroll bars are thin. A
control the host makes no element for yet is named in red, in a dashed box,
where it belongs.

## A control's press

A button, a link standing as a button and a view hearing a tap show their
press themselves - a button a breath darker while held, a view as its style's
`.pressed` says - and the browser's tap highlight lies over none of them: the
gray box a phone's browser flashes as a finger lifts, darker than the press it
ends, would read as a second press. A link's words keep it, having no press
of their own.

## What stands over the shade

A question stands over the shade in the page's elevated color
(`--stateui-elevated`): white in the light, and in the dark lighter than the
page the shade darkens around it - a dialog as dark as the page would read as
a hole in the shade, its words lost.

## A finger's height

Where the page's pointer is a finger (`pointer: coarse`) a button, a segment, a
tab, a field, a slider, a toggle and a menu's entry are at least 44 points
tall, one rule after the looks that give each control its least for a mouse -
each of its selectors as strong as the one it stands over. In a row, and in a
cell it fills, a control's least gives way to the room it is given
([a child's place](layout.md#a-childs-place)), so what is inside it asks for
the height: a strut of no width beside a button's words, as tall as 44 less the
padding around them (`--stateui-padding-down`) and taking no gap; a field's
line; a slider's padding; a toggle's row. A row lower than that still gives its
own height. The looks are the
page's own, so their size is the page's to choose; a height the application
says is written on the element and stands over it. A toggle's box and knob
keep their size in the middle of a taller frame, which is theirs to press. A
link's words, which have no box, and a bar's round buttons, 42 points of their
own, grow none.

## A field's padding

A select and a search field take 12 points of padding on one side and 34 on
the other, where their arrow or glass stands, and a box of the browser's is
never narrower than its padding and border. The width the layout writes for a
view - no more than the most it writes, and that most where it writes no
width - is also written as `--stateui-width`, and those two fields' padding is
that width less the border, in the same shares, wherever it is less than 48:
a field stands as wide as the room it is given.

That width is most often a percentage, and a browser asking how wide the field
would be by itself has no room to take it of. Safari counts it as nothing there,
and the padding with it: a picker stood 46 points narrower than its words. So
where 100% is nothing the padding is whole (`max(..., 12px - 100% * 99)`), which
in any real room is far below none and leaves the shares as they are.

## A view's background

A view's plain background - one that paints no box of its own - is the CSS
background color of its element, under its whole box: a color, or a brush's
first color; a layout and a button paint theirs as a box
([drawing](drawing.md#a-brush-on-a-box)). A field, a picker's `<select>`, a
date or a time is filled where the user writes, as the browser draws a field
the page colors. The trap: written as the `background` shorthand, the color
would clear the picture the page's look draws in a field - a picker's chevron,
a search field's glass. An editor given a ground of its own stands in it
with no frame of the page's look, focused or not (`data-ground`), as the
platforms' editors draw none. A web view's background shows where the page it shows paints none, and stands white where
the application gives none. The browser draws its slider over the slider's
whole box and paints no background under it, so a slider has none.

## A field's outline

A field the tree outlines (`stroke`, `lineWidth`) stands in that border over
the page's own frame, and in the shape the tree gives it (`shape`), its
corners rounded as its ground's - focused or not, as the inline style wins
over the look's. Only the border and the corners are written: the background
shorthand would clear the picture the page's look draws in a field. A field
the tree outlines in nothing keeps the page's frame.

## Motion

The drawer slides, a pushed page rises into place, a sheet and a question
rise, a menu and the shade fade in - none of them where the user asks for less
motion. What shows a value - a progress bar's share, a slider's thumb, a size,
a place - has no way of the page's own: how a value travels is its motion law's
to say. A CSS transition begun again at each value a hand drags through falls
behind it and catches up in jumps.
