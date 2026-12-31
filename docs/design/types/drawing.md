# Drawing on a canvas

A `Canvas` draws what its closure writes with `Draw`. Drawing code is a
closure, and the drawing is replayed by a host on its own toolkit's canvas,
long after and apart from the render that wrote it, so it crosses as what
that code calls: one record per canvas
operation, in order, which the host replays against its toolkit's own canvas.

## A drawing is a list of records

A record is a list of typed values: the operation first, as the number both
sides spell, then its arguments as the things they are. A number crosses as
a number, a flag as a bool, a color as its four bytes, an alignment as its
member's number, and text only where an author wrote some. The drawing is
the list of those records, so it crosses as one `.values` holding one
`.values` per instruction.

```text
  Draw.fillColor(.cornflowerBlue)
  Draw.fillRoundedRectangle(x: 0, y: 0, width: 120, height: 40, cornerRadius: 8)

  [[0, #FF6495ED], [13, 0, 0, 120, 40, 8]]
```

A path argument is the same `PathGeometry` record that `PathContract.geometry`
holds. Each segment starts with its kind, then its numeric arguments in
order. A close has no arguments. An arc also records the size and sweep as
enumerations. The numeric arguments can travel while all the tags agree.
An operation, contour or arc choice that changes replaces the drawing at
once. Expand arcs only after interpolation, since the number of cubic
segments can change within one arc's motion.

An invalid geometry crosses as `.nothing`. A shape clears its outline and
`CanvasInstruction` skips that instruction, leaving the others intact.

## The kinds are the contract

`DrawCommand.Kind` numbers every operation, and the host switches on the
same numbers, case for case. A case is added at the end only: one inserted
in the middle renumbers every case after it, and a drawing then replays the
wrong instructions without a word from either side. The kinds are grouped
in their declaration: what the canvas draws with, outlines, solid shapes,
text, and where the canvas draws.

## Three lists for a relay

A host whose canvas stands beneath a relay - Java through JNI, C++ behind a
C ABI - takes the whole drawing in one crossing, however many instructions it
holds, as `HostDrawing` lays it out in three flat lists:

- `ints`: each instruction's kind, then its whole numbers - a color as ARGB,
  an alignment as its member's number, a text's index in `strings`, a path's
  count of curves;
- `numbers`: each instruction's numbers in order, a path's curves among them,
  each curve its kind (0 move, 1 line, 2 cubic, 3 quadratic, 4 close) and
  then its points;
- `strings`: the text the instructions write.

```text
  Draw.fillColor(.red)
  Draw.fillRoundedRectangle(x: 0, y: 0, width: 90, height: 30, cornerRadius: 8)
  Draw.text("Go", x: 0, y: 0, width: 90, height: 30, horizontalAlignment: .center)

  ints     [0, #FFFF0000, 13, 17, 1, 0, 0]
  numbers  [0, 0, 90, 30, 8, 0, 0, 90, 30]
  strings  ["Go"]
```

A path's arcs arrive as cubic curves. An arc or a wedge of an oval
arrives as a path, its curves the host
layer's (`CanvasArithmetic.arc` - a turn or more the whole oval), so no relay
works out an arc. The records are read once, as every host drawing in Swift
reads them (`CanvasInstruction`), and the lists are the host layer's. An instruction whose values do not read whole is left out on this side,
and the relay reads each kind's values in the fixed order above: it trusts
the lists' shape and still stops at the first record that runs past their
ends.

## Settings hold until changed

A host drawing in Swift reads the records into instructions the same way on
every such host (`CanvasInstruction`), keeps what they set in one set of settings
(`CanvasSettings`), and draws an arc as the curves the host layer makes of it
(`CanvasArithmetic`) - an arc of a whole turn the ellipse whole. An arc's
turn is the difference of its angles reduced to one turn, in degrees, the way
asked - a difference of a whole turn or more the whole ellipse, either way
round - so an angle of any size costs the same; an angle that is no number
draws nothing.

The instructions run in the order they are written, and a setting holds
until the next of its kind: a `fillColor` paints every fill after it until
another `fillColor`. `saveGraphics` remembers the colors, sizes and transforms
in force and `restoreGraphics` puts them back, which is what keeps one rotated
shape from turning the rest of the drawing. A state still saved as the
drawing ends is put back then (`CanvasSettings.replay`), so the platform's own
state stands as it stood before the drawing on every host. A rounded
rectangle's corners are rounded no less than nothing and no more than half
its shorter side - a capsule past that - as the host layer reads the
instruction, so every toolkit draws the same corners.

`DrawingBuilder` collects the statements of a closure in order and, unlike
`ViewBuilder`, has `buildArray`, so a plain `for` loop inside a drawing
compiles: a chart draws a bar per value that way.

## Drawing a frame

The input is either the complete drawing or a `CanvasProgram`. Its build
revision and theme decide when to replace the host closure. Only the
numeric input of a value drawing travels under a described motion.
A sampled drawing and an engine read the same channel samples. A custom
animator gives the platform its current position as a stationary target.
Only the original sample also carries the intended destination and speed.
A drawing keeps a presenter for each state. Ordered arguments preserve
duplicates and select a single axis where appropriate. The drawing reads
the settled samples at one display instant after placement and before readings.
The native element replays its last complete drawing. The program and its
channel attachments leave when the view is deactivated.

## Trimming by length

Expand arcs as for drawing, then measure each contour independently.
Subdivide curves until their controls are within 0.001 points of evenly
spaced points on the chord or the depth reaches 12. Testing the positions
along the chord matters for a straight curve whose parameter runs unevenly.
The table maps distance to parameter. De Casteljau subdivision cuts out
the requested part without changing its degree. A move consumes no length.
A partial closing edge becomes a line, so it cannot close against the start
of a cut contour. One cached table serves successive samples of a reveal.

## Text in a box

`Draw.text` places text in a box rather than at a point. The box is what the
two alignments place the text in and what clips it, and its top is the top
of the box, not a baseline. `.start` and `.end` mean the box's left and
right, or top and bottom: a canvas draws in its own coordinates, not in a
reading direction, so words written beside a shape stay beside it whichever
way the page reads. Text written before the drawing sets a size stands at the
size a Text has with nothing said - the platform's own body text - and its
lines stand as that host's Text's do.

The host layer decides it once (`CanvasArithmetic.wordsSide`, `wordsTop`,
`wordsAnchor`): the edge a box's alignment stands at, the top of words
measured so tall, and the point a toolkit writing from a point anchors them
at. A host measuring its words in Swift places them by it; a relay that
measures them itself takes the edge and the size from its first record
(`HostDrawing`), and the Web's takes its size, the height of its lines, its
edge and the point across from Swift - it wraps the words and stands them
down the box as the rule says.

## Themes in a drawing

A color written `Color(light:dark:)` goes into its record as both halves.
The differ picks the half in force as it builds the canvas, which builds
again when the theme in force changes; see
[a pair for each theme](color-and-theme.md#a-pair-for-each-theme).
