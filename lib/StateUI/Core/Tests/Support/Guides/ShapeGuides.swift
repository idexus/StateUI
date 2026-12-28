// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of what is drawn, and the room between views.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let shapeGuides: [Guide] = [
        (RectangleContract.self, #"""
            ## A figure

            A shape fills the room it is given and draws a figure there: a fill, an outline, or both.

            ```swift
            Rectangle()
                .fill(.linearGradient(
                    [GradientStop(.cornflowerBlue, 0), GradientStop(.indigo, 1)],
                    from: Point(x: 0, y: 0),
                    to: Point(x: 1, y: 0)))
                .cornerRadius(14)
                .stroke(.white)
                .lineWidth(2)
                .width(200)
                .height(80)
            ```

            Corners round alike, or each by its own edge, mirrored right to left:

            ```swift
            Rectangle()
                .fill(.teal)
                .cornerRadius(topStart: 24, topEnd: 0, bottomStart: 0, bottomEnd: 24)
                .height(60)
            ```

            ## Moving with a state

            A fill, a size and an outline take a state, and travel to each new value without the view being built again:

            ```swift
            @State var level = 0.4
            @State var tint = Color.teal

            VStack {
                Rectangle()
                    .fill($tint)
                    .height(12)
                    .scaleX($level)
                    .pivotX(0)
                Button("Fill up") {
                    level = 1
                    tint = .orange
                }
            }
            .spacing(12)
            ```

            A dashed frame is an outline with a pattern, lengths drawn and left out in turn:

            ```swift
            Rectangle()
                .fill(.transparent)
                .stroke(.gray)
                .lineWidth(1)
                .dash([6, 4])
                .cornerRadius(8)
                .height(60)
            ```

            ## Choose something else for

            A card around content is the layout's own box - `.background`, `.shape`, `.stroke` on a [Stack](Stack.md) - and a room
            made of a color or a blur a [Surface](Surface.md). A pill is a [Capsule](Capsule.md), and any other outline a
            [Path](Path.md).
            """#),

        (CapsuleContract.self, #"""
            ## A pill

            A capsule's ends are half its shorter side, whatever its size, so it stays a pill as it grows; in a square room it is a
            circle:

            ```swift
            @State var wide = false

            VStack {
                Capsule()
                    .fill(.teal)
                    .width(wide ? 220 : 80)
                    .height(32)
                Button("Grow") { wide.toggle() }
            }
            .spacing(12)
            ```

            Behind words, give the shape to the layout holding them instead: it is as large as the words.

            ```swift
            HStack {
                Text("New")
            }
            .padding(horizontal: 12, vertical: 4)
            .background(.gold)
            .shape(.capsule)
            ```

            It takes a fill, an outline and a dash as a [Rectangle](Rectangle.md) does.
            """#),

        (EllipseContract.self, #"""
            ## An oval, a circle

            An ellipse fills its room, so equal sides make a circle. A dot on a picture, a badge, an avatar's ground:

            ```swift
            ZStack {
                Image(.mail).width(28).height(28)
                Ellipse()
                    .fill(.firebrick)
                    .width(10)
                    .height(10)
                    .alignment(horizontal: .end, vertical: .top)
            }
            .width(32)
            .height(32)
            ```

            An outline alone is a ring:

            ```swift
            Ellipse()
                .fill(.transparent)
                .stroke(.steelBlue)
                .lineWidth(4)
                .width(48)
                .height(48)
            ```

            Part of a ring - a gauge - is an arc drawn on a [Canvas](Canvas.md). The rest is as on a [Rectangle](Rectangle.md).
            """#),

        (LineContract.self, #"""
            ## From one point to another

            The points are in units from the top left of the line's own room:

            ```swift
            VStack {
                Line(from: Point(x: 0, y: 0), to: Point(x: 240, y: 0))
                    .stroke(.gray)
                    .lineWidth(1)
                Line(from: Point(x: 0, y: 0), to: Point(x: 240, y: 40))
                    .stroke(.steelBlue)
                    .lineWidth(3)
                    .lineCap(.round)
                    .dash([8, 6])
            }
            .spacing(16)
            ```

            A line has no area, so it takes no fill. A line parting two groups of views is a [Separator](Separator.md), which is as
            long as its stack and looks as the platform's own; several joined points are a [Polyline](Polyline.md).
            """#),

        (PolylineContract.self, #"""
            ## A line through points

            An open outline: a chart, a trail, a signature. It takes a list of points in units of its own room, worked out from data:

            ```swift
            struct Chart: View {
                @State private var readings = [12.0, 30, 22, 48, 41, 60]

                private var points: [Point] {
                    readings.indices.map { index in
                        Point(x: Double(index) * 40, y: 70 - readings[index])
                    }
                }

                var body: some View {
                    VStack {
                        Polyline(points)
                            .stroke(.cornflowerBlue)
                            .lineWidth(3)
                            .lineJoin(.round)
                            .lineCap(.round)
                            .height(80)
                        Button("Next reading") { readings = Array(readings.dropFirst()) + [Double(readings.count * 9)] }
                    }
                    .spacing(12)
                }
            }
            ```

            `.lineJoin` says how two parts meet - `.miter`, `.round`, `.bevel` - and `.lineCap` how the ends stop. Closed, the same
            points are a [Polygon](Polygon.md).
            """#),

        (PolygonContract.self, #"""
            ## A closed figure

            The last point joins the first. It takes a fill and an outline:

            ```swift
            Polygon([Point(x: 30, y: 0), Point(x: 60, y: 52), Point(x: 0, y: 52)])
                .fill(.gold)
                .stroke(.black)
                .lineWidth(2)
                .lineJoin(.round)
                .width(60)
                .height(52)
            ```

            Where the outline crosses itself, `.fillRule` says what is inside: `.nonzero` fills a star whole, `.evenOdd` leaves its
            middle open.

            ```swift
            let star = [
                Point(x: 30, y: 0), Point(x: 48, y: 56), Point(x: 0, y: 21), Point(x: 60, y: 21), Point(x: 12, y: 56),
            ]

            HStack {
                Polygon(star).fill(.steelBlue).fillRule(.nonzero)
                Polygon(star).fill(.steelBlue).fillRule(.evenOdd)
            }
            .spacing(24)
            .height(60)
            ```

            An outline with curves is a [Path](Path.md).
            """#),

        (PathContract.self, #"""
            ## Any outline

            Start a `PathGeometry` at a point. Every endpoint and control is an absolute point. A line or curve continues
            from the previous endpoint. A move starts a separate contour. Closing returns to that contour's start.

            ```swift
            let wave = PathGeometry(from: Point(x: 0, y: 30)) { path in
                path.quadratic(to: Point(x: 60, y: 30), control: Point(x: 30, y: 0))
                path.cubic(to: Point(x: 120, y: 30), control1: Point(x: 75, y: 60), control2: Point(x: 105, y: 60))
            }
            Path(wave)
                .stroke(.steelBlue)
                .lineWidth(3)
                .lineCap(.round)
                .width(120)
                .height(60)
            ```

            To reveal an outline, stroke `wave.trimmed(from: 0, to: progress)` as progress goes from 0 to 1.
            The fractions refer to length along the entire outline. The jump between contours takes no distance.
            A closing edge counts. Empty or reversed ranges draw nothing.

            An arc takes the two radii and an optional rotation in degrees. Its size selects the shorter or longer arc.
            With y increasing down the page, the clockwise arc from left to right bends up.

            ```swift
            let arch = PathGeometry(from: Point(x: 0, y: 40)) { path in
                path.arc(to: Point(x: 80, y: 40), radii: Size(width: 40, height: 40), size: .small, sweep: .clockwise)
                path.close()
            }
            Path(arch).fill(.firebrick).contentMode(.fit).width(80).height(40)
            ```

            A change to the points of the same segments moves under the view's motion law for `.shape`.
            Changing a segment's kind or the choice of arc replaces the outline at once. A nonfinite number
            leaves the whole outline blank. A move alone draws nothing.

            `.geometryTransform` turns, sizes or slants the figure in its own room, where `.transform` moves the view that shows it.

            For one of the platform's own signs use `Image(.star)`; for a drawing of many parts, or one following data point by
            point, a [Canvas](Canvas.md).
            """#),

        (CanvasContract.self, #"""
            ## Drawing a frame

            Use `Canvas { size in … }` for a drawing that fits its room. Give the canvas a height in a column.
            The size is in local points before drawing transforms. A canvas with no room draws nothing.

            ```swift
            struct Gauge: View {
                @State private var share = 0.25
                @State private var tint = Color.steelBlue

                var body: some View {
                    VStack {
                        Canvas(sampling: $share, $tint) { size, amount, color in
                            Draw.fillColor(color.value)
                            Draw.fillRectangle(x: 0, y: 0,
                                               width: size.width * amount.value, height: size.height)
                        }
                        .height(16)
                        Slider($share).maximum(1)
                        Button("Fill") {
                            share = 1
                            tint = .orange
                        }
                    }
                    .motionLaw(.eased(.milliseconds(500)), for: $share)
                }
            }
            ```

            Each argument is a `MotionSample` of the same instant, in binding order. A changed position,
            destination or speed redraws the canvas. Time alone does not. A late subscriber sees the current
            presentation. The drawing receives its size again when the layout changes.

            Capture any other values in `body` before the drawing closure. Reading state inside an
            after-layout drawing cannot subscribe the view to it and may leave the picture stale.
            A drawing cannot write state, post a value or a transform with `Binding.post`, or command
            a movement. Move the change to an event handler. For an independent input use
            `Canvas(value:)` and put the motion law on the canvas. See [a series of temperatures](../interface/styles-and-drawing.md#figures-and-drawings).

            ## Filling and stroking one curve

            Canvas coordinates are local points. Give the canvas room for the endpoints and the stroke. Fill a copy
            closed against the baseline, then stroke the open curve. Stroking the copy would also outline the baseline.

            ```swift
            let curve = PathGeometry(from: Point(x: 4, y: 44)) { path in
                path.cubic(to: Point(x: 116, y: 12), control1: Point(x: 60, y: 44), control2: Point(x: 60, y: 12))
            }
            let area: PathGeometry = {
                var area = curve
                area.line(to: Point(x: 116, y: 56))
                area.line(to: Point(x: 4, y: 56))
                area.close()
                return area
            }()
            Canvas {
                Draw.fillColor(.gold)
                Draw.fillPath(area)
                Draw.strokeColor(.steelBlue)
                Draw.lineWidth(3)
                Draw.strokePath(curve)
            }
            .width(120)
            .height(60)
            ```

            ## A drawing

            A canvas runs a list of commands in order. Its closure is ordinary code: a loop, an `if`, a function of yours returning
            commands. A state read there draws it again:

            ```swift
            struct Bars: View {
                @State private var values = [3.0, 7, 5, 9, 4]

                var body: some View {
                    VStack {
                        Canvas {
                            for (index, value) in values.enumerated() {
                                Draw.fillColor(value > 6 ? .orange : .cornflowerBlue)
                                Draw.fillRoundedRectangle(
                                    x: Double(index) * 44, y: 100 - value * 10, width: 36, height: value * 10, cornerRadius: 4)
                            }
                        }
                        .width(220)
                        .height(100)
                        Button("Shuffle") { values.shuffle() }
                    }
                    .spacing(12)
                }
            }
            ```

            ## What can be drawn

            | Commands | Draw |
            | --- | --- |
            | `fillRectangle`, `fillRoundedRectangle`, `fillEllipse`, `fillArc`, `fillPath` | a figure in the fill's color |
            | `strokeLine`, `strokeRectangle`, `strokeRoundedRectangle`, `strokeEllipse`, `strokeArc`, `strokePath` | an outline |
            | `text(_:x:y:width:height:…)` | words in a box |
            | `fillColor`, `strokeColor`, `textColor`, `lineWidth`, `fontSize`, `opacity` | how what comes after is drawn |
            | `translate`, `rotate`, `scale`, `scaleX`, `scaleY` | where what comes after is, and how large |
            | `saveGraphics`, `restoreGraphics` | the bounds of such a change |

            ```swift
            @State var share = 0.7

            Canvas {
                Draw.lineWidth(10)
                Draw.strokeColor(.lightGray)
                Draw.strokeEllipse(x: 10, y: 10, width: 80, height: 80)
                Draw.strokeColor(.teal)
                Draw.strokeArc(x: 10, y: 10, width: 80, height: 80, startAngle: -90, endAngle: share * 360 - 90, clockwise: true, closed: false)
                Draw.fontSize(18)
                Draw.text(
                    "\(Int(share * 100)) %", x: 0, y: 0, width: 100, height: 100,
                    horizontalAlignment: .center, verticalAlignment: .center)
            }
            .width(100)
            .height(100)
            .accessibilityLabel("\(Int(share * 100)) % done")
            ```

            Angles are in degrees from the right, growing clockwise: -90 is the top, 90 the bottom.

            ## The hand on it

            The points a canvas hears are the ones its drawing uses:

            ```swift
            @State var trail: [Point] = []

            Canvas {
                Draw.fillColor(.steelBlue)
                for point in trail {
                    Draw.fillEllipse(x: point.x - 3, y: point.y - 3, width: 6, height: 6)
                }
            }
            .height(160)
            .onPointerPressed { point in trail.append(point) }
            ```

            A drawing is one picture: nothing in it is focused, read by a screen reader or animated by itself. Give it an
            `.accessibilityLabel` that says its value now, use controls for what the user operates, and
            [shapes](Rectangle.md) for what should travel.

            **A canvas has no keyboard.** It takes neither the focus nor `.onKeyPressed`. For a chart worked by keys keep the
            selected bar in a state, draw by it, and put a control beside it that moves it, a `Stepper` or two buttons with a
            `.keyboardShortcut`. A drawing that must have the arrows while it is focused is [a native control of your
            own](../interface/extending.md).
            """#),

        (SurfaceContract.self, #"""
            ## A room made of something

            A surface takes the room it is offered and shows what it is made of: a color, a gradient, a blur of what is behind it,
            glass.

            ```swift
            ZStack {
                Image("landscape.jpg").contentMode(.fill)
                Surface(.blur(.regular))
                    .shape(.roundedRectangle(16))
                    .margin(24)
                Text("Over the blur")
                    .alignment(horizontal: .center, vertical: .center)
            }
            .height(180)
            ```

            Along a stack it has only the length you state, so a thin one is a rule:

            ```swift
            @State var tint = Color.gray

            VStack {
                Text("Inbox")
                Surface($tint).height(1)
                Text("Archive")
            }
            .spacing(8)
            ```

            `Surface()` is clear and still takes the user's hand: a place for a gesture over other views.

            ```swift
            @State var taps = 0

            ZStack {
                Text("Tapped \(taps) times")
                Surface().onTapped { taps += 1 }
            }
            .height(80)
            ```

            A layout with content paints its own ground, `.background(.blur(.thin))` on a stack, with no surface behind it. A room
            that pushes others apart is a [Spacer](Spacer.md).

            ## Where platforms differ

            - Android and GTK blur nothing inside a window: a blur or glass shows its color. Glass is Apple's; elsewhere it is a blur.
            """#),

        (SeparatorContract.self, #"""
            ## A line between groups

            A separator is the platform's own line, drawn across its stack: level in a `VStack`, upright in an `HStack`.

            ```swift
            VStack {
                Text("Inbox")
                Separator()
                HStack {
                    Text("Today")
                    Separator()
                    Text("3 unread")
                }
                .spacing(8)
                .height(24)
            }
            .spacing(8)
            ```

            `.margin(horizontal: 16, vertical: 0)` holds it in from the sides. For a line of another color or thickness write
            `Surface(.gray).height(1)`. Among a menu's entries the same `Separator` is the menu's line
            ([MenuSeparator](MenuSeparator.md)).
            """#),

        (SpacerContract.self, #"""
            ## Room that pushes

            A spacer takes what its stack's other children leave. One between two views sends them to the ends; two share the room:

            ```swift
            @State var sent = false

            VStack {
                HStack {
                    Text("Draft")
                    Spacer()
                    Button("Send") { sent = true }
                }
                HStack {
                    Spacer()
                    Text("In the middle")
                    Spacer()
                }
            }
            ```

            A stack only as long as its children leaves nothing to push with: give it a width, or let it fill.

            ## A gap of a length

            `.width(24)` in a row is exactly that much. `.preferredWidth(24)` asks for it and grows or shrinks with the room;
            `.minimumWidth` bounds it. In a column the same is said of the height:

            ```swift
            HStack {
                Text("Name")
                Spacer().width(24)
                Text("Size")
                Spacer().preferredWidth(40).minimumWidth(8)
                Text("Changed")
            }
            ```

            The same gap between all children is the stack's `.spacing(8)`. On a bar a `Spacer()` is the bar's own room
            ([ToolbarSpacer](ToolbarSpacer.md)).
            """#),
    ]
}
