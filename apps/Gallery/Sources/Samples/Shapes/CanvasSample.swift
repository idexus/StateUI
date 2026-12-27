import StateUI

/// Draws a chart, traces a finger and reshapes a curve.
struct CanvasSample: SampleContent {
    static let id = "canvas"
    static let title = "Canvas"
    static let summary = "A canvas: the drawing instructions travel, and the host draws them."

    // A drag is a gesture, and a scroller would claim it before the canvas
    // heard about it - see SampleContent.scrolls.
    static let scrolls = false

    var examples: [Example] {
        [Example(FollowsState()), Example(FollowsAFinger()), Example(CurvedChart())]
    }
}

/// A drawing described from state, redrawn because the state changed and for
/// no other reason.
private struct FollowsState: ExampleContent {
    // listing: FollowsState
    @State private var bars = [0.4, 0.75, 0.3, 0.95, 0.6]

    var body: some View {
        VStack {
            // The bars are read by the drawing below, so changing
            // one builds this closure - which is what redraws it.
            DebugInfoLabel()

            Canvas {
                for (index, value) in bars.enumerated() {
                    let height = value * 90
                    let x = Double(index) * 44

                    Draw.fillColor(Palette.accent)
                    Draw.fillRoundedRectangle(
                        x: x, y: 100 - height, width: 32, height: height, cornerRadius: 4)

                    Draw.textColor(Palette.text)
                    Draw.fontSize(11)
                    Draw.text(
                        "\(Int(value * 100))", x: x, y: 104, width: 32, height: 14,
                        horizontalAlignment: .center)
                }
            }
            .height(120)

            Button("Different numbers") { bars = bars.map { _ in Double.random(in: 0.15...1) } }
                .alignment(horizontal: .center)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("The drawing is a list of instructions described in Swift. They travel to "
            + "the host, which draws them on the platform's canvas. The bars are read "
            + "inside the drawing, so new numbers draw it again.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

/// The same canvas, drawn from what a finger is doing to it.
private struct FollowsAFinger: ExampleContent {
    // listing: FollowsAFinger
    @State private var trail: [Point] = []

    // Where a finger went, drawn where it went: the canvas hears it as
    // every view does - pressed, then the pan's `at` - in its own
    // coordinates, which is what the instructions use.
    var body: some View {
        VStack {
            // The trail is read by the drawing, so every report the
            // finger makes builds this closure and draws again.
            DebugInfoLabel()

            // The outline is the canvas's own edge, and nothing is
            // drawn past it.
            Canvas {
                Draw.strokeColor(Palette.outline)
                Draw.lineWidth(1)
                Draw.strokeRoundedRectangle(x: 1, y: 1, width: 268, height: 118, cornerRadius: 8)

                Draw.fillColor(Palette.accent)
                for point in trail {
                    Draw.fillEllipse(x: point.x - 4, y: point.y - 4, width: 8, height: 8)
                }
            }
            .width(270)
            .height(120)
            .alignment(horizontal: .center)
            .onPointerPressed { trail = [$0] }
            .onPanUpdated { pan in trail = Array((trail + [pan.at]).suffix(120)) }

            Button("Clear") { trail = [] }
                .alignment(horizontal: .center)
                .isEnabled(!trail.isEmpty)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("Every point the finger reports is a write: the trail changes, the "
            + "drawing is described again, and the new instructions travel.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

private struct CurvedChart: ExampleContent {
    // listing: CurvedChart
    @State private var rising = true

    var body: some View {
        VStack {
            DebugInfoLabel()

            Canvas {
                let left = Point(x: 6, y: rising ? 88 : 18)
                let right = Point(x: 238, y: rising ? 18 : 88)
                let curve = PathGeometry(from: left) { path in
                    path.cubic(to: right, control1: Point(x: 122, y: left.y), control2: Point(x: 122, y: right.y))
                }

                // Fill a closed copy so the stroke follows only the top edge.
                Draw.fillColor(Palette.accent.opacity(0.18))
                Draw.fillPath(filledArea(under: curve))
                Draw.strokeColor(Palette.accent)
                Draw.lineWidth(4)
                Draw.strokePath(curve)
                Draw.fillColor(Palette.accent)
                for point in [left, right] {
                    Draw.fillEllipse(x: point.x - 5, y: point.y - 5, width: 10, height: 10)
                }
            }
            .width(244)
            .height(112)
            .alignment(horizontal: .center)
            .motionLaw(.eased(.milliseconds(560), curve: .sineInOut))

            Button("Reverse slope") { rising.toggle() }
                .alignment(horizontal: .center)
        }
        .spacing(12)
    }

    private func filledArea(under curve: PathGeometry) -> PathGeometry {
        var area = curve
        area.line(to: Point(x: 238, y: 108))
        area.line(to: Point(x: 6, y: 108))
        area.close()
        return area
    }
    // listing: end

    var notes: (any View)? {
        Text("Reverse the slope while the curve moves. The dots and the fill follow the same points.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
