import StateUI

/// Seven shapes, filled and stroked - with dashes, joins and a fill rule.
struct ShapesSample: SampleContent, ExampleContent {
    // listing: ShapesSample
    @State private var rightToLeft = false
    @State private var evenOdd = true
    // listing: end

    static let id = "shapes"
    static let title = "Shapes"
    static let summary = "Seven shapes sharing one shape vocabulary, drawn with each platform's own paths."

    // listing: ShapesSample
    private static let triangle = PathGeometry(from: Point(x: 28, y: 0)) { path in
        path.line(to: Point(x: 56, y: 56))
        path.line(to: Point(x: 0, y: 56))
        path.close()
    }

    /// A pentagram: five points, each joined to the one two along, so the
    /// outline crosses itself - which is the whole point of a fill rule.
    private static let star = [
        Point(x: 28, y: 0), Point(x: 44.5, y: 50.6), Point(x: 1.4, y: 19.3),
        Point(x: 54.6, y: 19.3), Point(x: 11.5, y: 50.6),
    ]

    var body: some View {
        VStack {
            // The fill rule is read here, so switching it builds this closure.
            DebugInfoLabel()

            SectionTitle("Filled")

            HStack {
                Rectangle()
                    .fill(Palette.accent)
                    .width(56)
                    .height(56)

                Rectangle()
                    .fill(Palette.accent)
                    .cornerRadius(14)
                    .width(56)
                    .height(56)

                Rectangle()
                    .fill(Palette.accent)
                    .cornerRadius(topStart: 26, topEnd: 0, bottomStart: 6, bottomEnd: 14)
                    .stroke(.tomato)
                    .lineWidth(3)
                    .layoutDirection(rightToLeft ? .rightToLeft : .leftToRight)
                    .width(56)
                    .height(56)

                Ellipse()
                    .fill(Palette.accent)
                    .width(56)
                    .height(56)
            }
            .spacing(12)
            .alignment(horizontal: .center)

            SwitchRow("Right-to-left corners", $rightToLeft)
                .alignment(horizontal: .center)

            // A capsule's ends stay round at every size: wide, tall, or square.
            HStack {
                Capsule()
                    .fill(Palette.accent)
                    .width(120)
                    .height(40)

                Capsule()
                    .fill(Palette.accent)
                    .width(40)
                    .height(80)
            }
            .spacing(12)
            .alignment(horizontal: .center)

            SectionTitle("Stroked")

            // Two rows of three: six shapes side by side stand wider than a phone.
            VStack {
                HStack {
                    Line(from: Point(x: 0, y: 0), to: Point(x: 56, y: 56))
                        .stroke(Palette.accent)
                        .lineWidth(4)
                        .lineCap(.round)
                        .width(56)
                        .height(56)

                    Line(from: Point(x: 0, y: 28), to: Point(x: 56, y: 28))
                        .stroke(Palette.accent)
                        .lineWidth(4)
                        .dash([3, 2])
                        .width(56)
                        .height(56)

                    Polyline([Point(x: 0, y: 44), Point(x: 14, y: 12), Point(x: 30, y: 34), Point(x: 56, y: 4)])
                        .stroke(Palette.accent)
                        .lineWidth(4)
                        .lineJoin(.round)
                        .width(56)
                        .height(56)
                }
                .spacing(28)

                HStack {
                    // Both figures share one outline. Only the second leans.
                    Path(Self.triangle)
                        .fill(Palette.accent)
                        .width(56)
                        .height(56)

                    // A transform on the GEOMETRY - the same ViewTransform
                    // every view takes, drawn whole: a lean draws here, and the
                    // stroke follows the shape it makes. On any shape, not only
                    // a Path. Narrowed first, the lean stays inside its room.
                    Path(Self.triangle)
                        .fill(Palette.accent)
                        .geometryTransform(.scaleX(0.6).skew(20, 0))
                        .width(56)
                        .height(56)

                    Rectangle()
                        .fill(Palette.accent)
                        .cornerRadius(14)
                        .geometryTransform(.scaleX(0.6).skew(20, 0))
                        .width(56)
                        .height(56)
                }
                .spacing(28)
            }
            .spacing(16)
            .alignment(horizontal: .center)

            SectionTitle("Where the dashes start")

            // The same dashes twice, half a pattern apart: the offset, like
            // the pattern itself, is counted in stroke widths.
            VStack {
                Line(from: Point(x: 0, y: 4), to: Point(x: 200, y: 4))
                    .stroke(Palette.accent)
                    .lineWidth(4)
                    .dash([3, 2])
                    .dashPhase(0)
                    .width(200)
                    .height(8)

                Line(from: Point(x: 0, y: 4), to: Point(x: 200, y: 4))
                    .stroke(Palette.accent)
                    .lineWidth(4)
                    .dash([3, 2])
                    .dashPhase(2.5)
                    .width(200)
                    .height(8)
            }
            .spacing(10)
            .alignment(horizontal: .center)

            SectionTitle("How far a sharp corner reaches")

            // The same sharp corner twice. A miter join carries the two outer
            // edges on until they cross, and the limit is how long that join
            // may be, in stroke widths; past it the point is cut flat.
            HStack {
                Polyline([Point(x: 10, y: 4), Point(x: 28, y: 48), Point(x: 46, y: 4)])
                    .stroke(Palette.accent)
                    .lineWidth(8)
                    .lineJoin(.miter)
                    .miterLimit(10)
                    .width(56)
                    .height(72)

                Polyline([Point(x: 10, y: 4), Point(x: 28, y: 48), Point(x: 46, y: 4)])
                    .stroke(Palette.accent)
                    .lineWidth(8)
                    .lineJoin(.miter)
                    .miterLimit(1)
                    .width(56)
                    .height(72)
            }
            .spacing(12)
            .alignment(horizontal: .center)

            SectionTitle("An outline that crosses itself")

            Polygon(Self.star)
                .fill(Palette.accent)
                .fillRule(evenOdd ? .evenOdd : .nonzero)
                .width(56)
                .height(56)
                .alignment(horizontal: .center)

            SwitchRow("Even-odd fill", $evenOdd)
                .alignment(horizontal: .center)

            SectionTitle("Made of a material")

            // Over stripes, so what each figure lets through shows.
            ZStack {
                HStack {
                    Spacer()
                        .background(.tomato)
                    Spacer()
                        .background(.gold)
                    Spacer()
                        .background(.steelBlue)
                    Spacer()
                        .background(Palette.accent)
                }

                HStack {
                    Capsule()
                        .fill(.blur(.regular))
                        .width(120)
                        .height(48)

                    Ellipse()
                        .fill(.glass(.clear))
                        .stroke(.white)
                        .width(64)
                        .height(64)

                    Polygon(Self.star)
                        .fill(.blur(.thin))
                        .fillRule(evenOdd ? .evenOdd : .nonzero)
                        .stroke(.white)
                        .width(64)
                        .height(64)
                }
                .spacing(16)
                .alignment(horizontal: .center, vertical: .center)
            }
            .height(100)
            .shape(.roundedRectangle(14))
            .clipsContent(true)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("The stroke, its width and its dashes are the `Shape` protocol, shared by all "
                + "seven shapes and every native host - the joins and the miter limit "
                + "`CorneredShape`'s; the fill is `FilledShape`'s, which "
                + "every shape but a `Line` is. A shape with no "
                + "stroke draws no outline and one with no fill has no inside - a "
                + "`Line` has only an outline, as there is nothing to fill. A `Rectangle`, "
                + "an `Ellipse` and a `Capsule` take their fill first, "
                + "`Rectangle().fill(Palette.accent)`. A `Rectangle` rounds its corners with "
                + "`cornerRadius`: one number for all four or a value for each corner. Start follows the reading direction. A "
                + "`Capsule`'s ends are always half its shorter side.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("The triangles share one `PathGeometry`. Each `line(to:)` adds a side "
                + "and `close()` draws the last side back to the start. "
                + "A `Polygon` closes its figure for you and a `Polyline` leaves it open.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Dashes and their offset are counted in stroke widths: `[3, 2]` at "
                + "width 4 repeats every 20 points, so the lower line's offset of 2.5 "
                + "shifts it half a pattern and its dashes stand under the upper line's gaps. "
                + "A miter join carries the two outer edges on until they cross, and the "
                + "miter limit is how long that join may be, in the same units. The Vs' "
                + "corner asks for about 2.6: the left V is allowed 10 and keeps its point, "
                + "the right one is allowed 1 and is cut off flat - a bevel.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("The star is five points, each joined to the one two along, so its outline "
                + "crosses itself and the middle is enclosed twice. A `fillRule` only says "
                + "anything there: `.evenOdd` counts that middle as outside and empties it, "
                + "`.nonzero` counts it as inside and fills it. Everywhere else the two "
                + "rules agree.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}
