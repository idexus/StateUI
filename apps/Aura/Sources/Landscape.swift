// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

/// A drawing described in Swift. No image, HTML, web-specific view or canvas bridge is needed.
struct Landscape: View {
    let light: Bool
    let sky: SkyKind
    private var stops: [GradientStop] {
        let colors: [UInt32] =
            light
            ? [0x345892, 0x71a1dc, 0xc0d9fc, 0xffddb4, 0x9ab4e9]
            : [0x262658, 0x49459e, 0x876bbe, 0xf39cae, 0x716ab2]
        return colors.enumerated().map { GradientStop(Color(hex: $0.element), Double($0.offset) / 4) }
    }
    var body: some View {
        ZStack {
            Rectangle().fill(.linearGradient(stops, from: Point(x: 0, y: 0), to: Point(x: 0, y: 1))).contentMode(
                .stretch)
            Canvas { size in panorama(size.width, size.height) }
            Rectangle()
                .fill(
                    .linearGradient(
                        [
                            GradientStop(Color(hex: 0x111638, opacity: 0.91), 0),
                            GradientStop(Color(hex: 0x171b47, opacity: 0.62), 0.32),
                            GradientStop(Color(hex: 0x15193e, opacity: 0.02), 0.73),
                        ], from: Point(x: 0, y: 0), to: Point(x: 1, y: 0))
                ).contentMode(.stretch)
        }
    }

    private func panorama(_ w: Double, _ h: Double) -> [DrawCommand] {
        guard w > 5, h > 5 else { return [] }
        var seed: UInt64 = 5127
        func next() -> Double {
            seed = (seed &* 1_664_525 &+ 1_013_904_223) & 4_294_967_295
            return Double(seed) / 4_294_967_296
        }
        let narrow = w < 620
        let cx = (narrow ? 0.8 : 0.738) * w
        let cy = h * 0.275
        let r = min((narrow ? 0.082 : 0.038) * w, h * 0.14)
        var commands: [DrawCommand] = []
        func ink(_ rgb: UInt32, _ a: Double = 1) {
            commands.append(Draw.fillColor(Color(hex: rgb, opacity: a)))
        }
        func dot(_ x: Double, _ y: Double, _ radius: Double) {
            commands.append(Draw.fillEllipse(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius))
        }
        func fill(_ path: PathGeometry) { commands.append(Draw.fillPath(path)) }
        func place(_ x: Double, _ y: Double) -> Point { Point(x: x.rounded(), y: y.rounded()) }
        if !light {
            for j in 0..<3 {
                ink(0xfffbec, 0.28 + Double(j) * 0.22)
                for _ in 0..<Int(w / 16) {
                    let x = w * next()
                    let y = h * 0.53 * next()
                    if (x - cx) * (x - cx) + (y - cy) * (y - cy) > 1.65 * r * r { dot(x, y, 0.38 + next() * 0.72) }
                }
            }
        }
        for i in 1...23 {
            ink(light ? 0xffedb5 : 0xebd2ff, 0.021)
            dot(cx, cy, r * (1.0 + Double(i * i) / 236))
        }
        if light {
            ink(0xffefb7)
            dot(cx, cy, r)
        } else {
            ink(0xfffbea)
            let tip = place(cx - 0.42 * r, cy - r * 0.91)
            fill(
                PathGeometry(from: tip) { p in
                    p.arc(
                        to: place(cx - 0.9 * r, cy + 0.44 * r), radii: Size(width: r, height: r), size: .large,
                        sweep: .clockwise)
                    p.cubic(
                        to: tip, control1: place(cx + 0.06 * r, cy + 0.51 * r),
                        control2: place(cx + 0.28 * r, cy - r * 0.45))
                    p.close()
                })
        }
        let hazy = sky != .sun && sky != .moon
        for i in 0..<(hazy ? 20 : 6) {
            let x = w * (0.1 + 0.95 * next())
            let y = h * ((hazy ? 0.13 : 0.38) + next() * (hazy ? 0.43 : 0.16))
            let a = (0.025 + 0.104 * next()) * w
            let b = (i % 2 == 0 ? 0.05 : 0.09) * a
            ink(light ? 0xffffff : 0xe7d0fa, hazy ? 0.18 : 0.12)
            fill(
                PathGeometry(from: place(x - a, y)) { p in
                    p.quadratic(to: place(x - 0.35 * a, y - b), control: place(x - 0.7 * a, y - b))
                    p.quadratic(to: place(x + 0.4 * a, y - b), control: place(x, y - 2.7 * b))
                    p.line(to: place(x + a, y))
                    p.close()
                })
        }
        func ridge(_ points: [(Double, Double)], _ color: UInt32, _ base: Double, rough: Double, trees: Double) {
            ink(color)
            var path = PathGeometry(from: Point(x: 0, y: (base * h).rounded(.towardZero)))
            var segment = 1
            var noise = 0.0
            let count = max(80, Int(w / 2))
            for k in 0...count {
                let t = Double(k) / Double(count)
                while segment < points.count - 1 && t > points[segment].0 { segment += 1 }
                let a = points[segment - 1]
                let b = points[segment]
                let ratio = (t - a.0) / (b.0 - a.0)
                noise = noise * 0.83 + (next() - 0.5) * rough
                let y = (a.1 + (b.1 - a.1) * ratio) * h + noise
                let tree = trees > 0 && k % 2 == 1 ? trees * next() : 0
                path.line(to: place(t * w, y - tree))
            }
            path.line(to: place(w, base * h))
            path.close()
            fill(path)
        }
        ridge(
            [
                (0, 0.45), (0.37, 0.34), (0.46, 0.48), (0.52, 0.41), (0.62, 0.60), (0.69, 0.53), (0.75, 0.65),
                (0.84, 0.49), (0.86, 0.52), (0.93, 0.32), (1, 0.50),
            ], light ? 0x869ec6 : 0x9c7ab3, 0.8, rough: 2.4, trees: 0)
        ridge(
            [
                (0, 0.58), (0.31, 0.5), (0.40, 0.39), (0.47, 0.57), (0.52, 0.52), (0.62, 0.65), (0.69, 0.62),
                (0.73, 0.7), (0.81, 0.58), (0.855, 0.6), (0.92, 0.45), (1, 0.38),
            ], light ? 0x6583b0 : 0x6a5599, 0.8, rough: 2, trees: 0)
        ridge(
            [
                (0, 0.4), (0.22, 0.5), (0.31, 0.45), (0.47, 0.64), (0.53, 0.6), (0.63, 0.72), (0.715, 0.75),
                (0.88, 0.58), (0.92, 0.53), (1, 0.46),
            ], light ? 0x455f84 : 0x43427c, 0.8, rough: 1.4, trees: 5)
        ridge(
            [(0, 0.56), (0.3, 0.43), (0.47, 0.64), (0.61, 0.74), (0.708, 0.79), (0.84, 0.71), (0.93, 0.63), (1, 0.58)],
            light ? 0x344c73 : 0x292c58, 0.81, rough: 0.7, trees: 8)
        let shore = h * 0.801
        for i in 0..<30 {
            ink(light ? 0xaccbed : 0xc28bbb)
            let y = shore + Double(i) * h * 0.2 / 30
            commands.append(Draw.fillRectangle(x: 0, y: y, width: w, height: h / 30))
            ink(light ? 0x4871ac : 0x313978, Double(i) * 0.028)
            commands.append(Draw.fillRectangle(x: 0, y: y, width: w, height: h / 30))
        }
        ink(light ? 0xfff7dc : 0xffc7ce, 0.45)
        for _ in 0..<95 {
            let t = next()
            commands.append(
                Draw.fillRectangle(
                    x: cx + (next() - 0.55) * (26 + 92 * t), y: shore + h * 0.19 * t, width: 2 + 22 * next(),
                    height: 0.9))
        }
        if !light {
            for _ in 0..<32 {
                let x = (0.51 + 0.38 * next()) * w
                if x < w * 0.66 || x > w * 0.76 {
                    let y = shore - 2 - next() * 6
                    ink(0xffbb75, 0.18)
                    dot(x, y, 3)
                    ink(0xffdb94)
                    dot(x, y, 0.8 + next() * 0.62)
                }
            }
        }
        ridge(
            [(0, 0.52), (0.35, 0.65), (0.51, 0.81), (0.67, 0.87), (0.81, 0.87), (0.88, 0.82), (1, 0.67)],
            light ? 0x243e61 : 0x191e45, 0.87, rough: 0.6, trees: 0)
        ridge(
            [(0, 0.69), (0.28, 0.65), (0.54, 0.90), (0.66, 1.04), (0.76, 1.05), (0.87, 0.95), (1, 0.77)],
            light ? 0x132d4b : 0x101634, 1.1, rough: 0.9, trees: 14)
        for _ in 0..<Int(w / 5) {
            let t = next()
            if t > 0.535 && t < 0.875 { continue }
            let x = t * w
            let base = h * (t < 0.6 ? 0.73 + max(0, t - 0.29) : 1.02 - (t - 0.88) * 1.44)
            let a = t < 0.6 ? max(0, 0.56 - t) * 0.9 : max(0, t - 0.87) * 3.65
            let height = (0.056 + a * (0.28 + 0.72 * next())) * h
            var tree = PathGeometry(from: place(x, base - height))
            for j in 1...5 {
                let t = Double(j) * 0.18
                let wing = height * (0.03 + t * 0.142)
                tree.line(to: place(x - wing, base - height * (1 - t)))
                tree.line(to: place(x - wing * 0.45, base - height * (1 - t + 0.05)))
            }
            tree.line(to: place(x, base))
            for j in (1...5).reversed() {
                let t = Double(j) * 0.18
                let wing = height * (0.03 + t * 0.142)
                tree.line(to: place(x + wing * 0.45, base - height * (1 - t + 0.05)))
                tree.line(to: place(x + wing, base - height * (1 - t)))
            }
            tree.close()
            fill(tree)
        }
        if sky == .snow || sky == .rain || sky == .thunder {
            ink(0xf1f6ff, 0.55)
            for _ in 0..<90 {
                let x = next() * w
                let y = next() * h
                if sky == .snow {
                    dot(x, y, next() * 1.7 + 0.5)
                } else {
                    let top = place(x, y)
                    fill(
                        PathGeometry(from: top) { p in
                            p.line(to: Point(x: top.x - 3, y: top.y + 9))
                            p.line(to: Point(x: top.x - 2, y: top.y + 9))
                            p.line(to: Point(x: top.x + 1, y: top.y))
                            p.close()
                        })
                }
            }
        }
        return commands
    }
}
