import StateUI

/// Draws a chart, traces a finger and shares an outline with a figure.
struct CanvasSample: SampleContent {
    static let id = "canvas"
    static let title = "Canvas"
    static let summary = "Draw bars, trace a line and share an outline with a Path."

    // A drag is a gesture, and a scroller would claim it before the canvas
    // heard about it - see SampleContent.scrolls.
    static let scrolls = false

    var examples: [Example] {
        [Example(FollowsState()), Example(FollowsAFinger()), Example(SharedOutline())]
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

private struct SharedOutline: ExampleContent {
    // listing: SharedOutline
    @State private var filled = true

    var body: some View {
        let heart = PathGeometry(from: Point(x: 40, y: 74)) { path in
            path.cubic(to: Point(x: 4, y: 28), control1: Point(x: 28, y: 62), control2: Point(x: 4, y: 46))
            path.cubic(to: Point(x: 40, y: 18), control1: Point(x: 4, y: 6), control2: Point(x: 28, y: 6))
            path.cubic(to: Point(x: 76, y: 28), control1: Point(x: 52, y: 6), control2: Point(x: 76, y: 6))
            path.cubic(to: Point(x: 40, y: 74), control1: Point(x: 76, y: 46), control2: Point(x: 52, y: 62))
            path.close()
        }
        let ink = Palette.accent
        let inside = filled ? ink : Color.transparent
        VStack {
            HStack {
                VStack {
                    // Center the path at its own size to match the canvas coordinates.
                    Path(heart).fill(inside).stroke(ink).lineWidth(3)
                        .contentMode(.center)
                        .width(80).height(80)
                    Text("Path")
                }
                VStack {
                    Canvas {
                        Draw.fillColor(inside)
                        Draw.fillPath(heart)
                        Draw.strokeColor(ink)
                        Draw.lineWidth(3)
                        Draw.strokePath(heart)
                    }
                    .width(80).height(80)
                    Text("Canvas")
                }
            }
            .spacing(28)
            .alignment(horizontal: .center)
            SwitchRow("Fill both", $filled)
                .alignment(horizontal: .center)
        }
        .spacing(16)
    }
    // listing: end

    var notes: (any View)? {
        Text("Turn off the fill to see the same outline on both sides.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
