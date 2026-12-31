// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

/// The scale is shared by all days. In particular we don't renormalize every
/// intermediate frame, which would pin its highest and lowest dots in place.
extension Forecast {
    var temperatureRange: ClosedRange<Double> {
        let series = hourly.temperature_2m.prefix(168)
        let now = current.temperature_2m
        return min(now, series.min() ?? now)...max(now, series.max() ?? now)
    }
}

struct TemperaturePlot: View {
    let values: [Double]
    let domain: ClosedRange<Double>

    var body: some View {
        ZStack {
            if let series = MotionVector<8>(values) {
                CurveLayer(input: series, domain: domain)
            } else if let series = MotionVector<6>(values) {
                CurveLayer(input: series, domain: domain)
            } else {
                Text("Hourly data unavailable").textColor(Ink.subtle)
            }
        }.clipsContent(true)
    }
}

private struct CurveLayer<let Count: Int>: View {
    let input: MotionVector<Count>
    let domain: ClosedRange<Double>

    var body: some View {
        Canvas(value: input) { size, series in
            plotCommands(series.values, size: size, domain: domain)
        }
        .accessibilityIdentifier("hours.curve")
        .motionLaw(.eased(.milliseconds(560), curve: .sineInOut))
    }
}

func plotCommands(_ values: [Double], size: Size, domain: ClosedRange<Double>) -> [DrawCommand] {
    guard values.count > 1, size.width > 0, size.height > 16 else { return [] }
    let step = size.width / Double(values.count)
    let span = domain.upperBound - domain.lowerBound
    let inset = 8.0
    let bottom = size.height - 1
    let dots = values.enumerated().map { index, c -> Point in
        let ratio = span == 0 ? 0.5 : min(1, max(0, (c - domain.lowerBound) / span))
        return Point(
            x: (Double(index) + 0.5) * step,
            y: inset + (1 - ratio) * (size.height - 2 * inset))
    }
    guard let first = dots.first, let last = dots.last else { return [] }

    // Both control points share a midpoint x. Between adjacent samples the
    // cubic stays inside their temperature interval, even at local peaks.
    var curve = PathGeometry(from: first)
    for (a, b) in zip(dots, dots.dropFirst()) {
        let mid = (a.x + b.x) * 0.5
        curve.cubic(to: b, control1: Point(x: mid, y: a.y), control2: Point(x: mid, y: b.y))
    }
    var area = curve
    area.line(to: Point(x: last.x, y: bottom))
    area.line(to: Point(x: first.x, y: bottom))
    area.close()
    var drawing: [DrawCommand] = [
        Draw.fillColor(Color(hex: 0xb194ff, opacity: 0.14)), Draw.fillPath(area),
        Draw.strokeColor(Ink.lilac), Draw.lineWidth(2.6), Draw.strokePath(curve),
    ]
    for p in dots {
        drawing += [
            Draw.fillColor(Ink.lilac), Draw.fillEllipse(x: p.x - 4.6, y: p.y - 4.6, width: 9.2, height: 9.2),
            Draw.fillColor(Ink.card), Draw.fillEllipse(x: p.x - 2.4, y: p.y - 2.4, width: 4.8, height: 4.8),
        ]
    }
    return drawing
}
