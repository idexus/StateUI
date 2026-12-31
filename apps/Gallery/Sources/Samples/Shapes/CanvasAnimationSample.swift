import StateUI

/// A drawing can animate its commands, sample channels or animate its input.
struct CanvasAnimationSample: SampleContent {
    static let id = "canvas-animation"
    static let title = "Canvas animation"
    static let summary = "Move a curve, reveal its length with a slider and animate a temperature chart."
    static let scrolls = false

    var examples: [Example] {
        [Example(CurvedChart()), Example(RevealCurve()), Example(TemperatureReading())]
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

private struct RevealCurve: ExampleContent {
    // listing: RevealCurve
    @State private var progress = 0.6
    @State private var color = Color.steelBlue

    var body: some View {
        VStack {
            ZStack {
                Canvas { size in
                    Draw.strokeColor(Palette.outline)
                    Draw.strokeLine(x1: 0, y1: size.height - 2, x2: size.width, y2: size.height - 2)
                }
                Canvas(sampling: $progress, $color) { size, position, tint in
                    let curve = PathGeometry(from: Point(x: 4, y: size.height - 12)) { path in
                        path.cubic(
                            to: Point(x: size.width - 4, y: 8),
                            control1: Point(x: size.width * 0.45, y: 0),
                            control2: Point(x: size.width * 0.6, y: size.height))
                    }
                    Draw.strokeColor(tint.value)
                    Draw.lineWidth(5)
                    Draw.strokePath(curve.trimmed(to: position.value))
                }
            }
            .height(112)
            Slider($progress).maximum(1)
            Button("Reverse") {
                progress = progress < 0.5 ? 1 : 0
                color = progress == 1 ? .steelBlue : .orange
            }
        }
        .spacing(12)
        .motionLaw(.eased(.milliseconds(900)), for: $progress)
        .motionLaw(.eased(.milliseconds(400)), for: $color)
    }
    // listing: end

    var notes: (any View)? {
        Text("Reverse the line, then catch it with the slider. Both follow the same progress.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

private struct TemperatureReading: ExampleContent {
    // listing: TemperatureReading
    @State private var warm = false

    var body: some View {
        let target = warm ? 24.0 : 6.0
        VStack {
            Canvas(value: target) { size, degrees in
                Draw.textColor(Palette.text)
                Draw.fontSize(42)
                Draw.text("\(Int(degrees.rounded()))°", x: 0, y: 0, width: size.width, height: size.height,
                          horizontalAlignment: .center, verticalAlignment: .center)
            }
            .height(72)
            .accessibilityLabel("Temperature")
            .accessibilityValue("\(Int(target)) degrees")
            .motionLaw(.eased(.milliseconds(650), curve: .sineInOut))

            if let series = MotionVector<3>(warm ? [14, 24, 18] : [2, 6, 4]) {
                Canvas(value: series) { size, shown in
                    let step = size.width / 3
                    Draw.fillColor(Palette.accent)
                    for (i, value) in shown.values.enumerated() {
                        let height = size.height * value / 24
                        Draw.fillRectangle(x: (Double(i) + 0.05) * step, y: size.height - height,
                                           width: 0.9 * step, height: height)
                    }
                }
                .height(80)
                .motionLaw(.eased(.milliseconds(650), curve: .sineInOut))
            }
            Button("Other day") { warm.toggle() }
        }
        .spacing(8)
    }
    // listing: end

    var notes: (any View)? {
        Text("Change the day. The number follows the middle bar while its accessibility value gives the new temperature.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
