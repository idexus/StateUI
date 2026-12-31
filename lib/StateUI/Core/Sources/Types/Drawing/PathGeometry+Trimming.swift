// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUIFoundation
import Synchronization

extension PathGeometry {
    /// Returns the part between two fractions of the outline's total length, including closing edges.
    /// Moves have no length. Fractions are clamped to 0...1. An empty, reversed or nonfinite interval
    /// draws nothing. An elliptical arc is cut on the same cubic curves the host draws.
    public func trimmed(from start: Double = 0, to end: Double) -> PathGeometry {
        let lower = max(0, start), upper = min(1, end)
        guard start.isFinite, end.isFinite, lower < upper else { return PathGeometry(segments: []) }
        if lower == 0, upper == 1 { return self }
        return PathMeasure.of(self).portion(lower, upper)
    }
}

// One bounded cache for a fixed path revealed on successive frames.
// Design: docs/design/types/drawing.md#trimming-by-length
private struct PathMeasure: Sendable {
    private static let recent = Mutex<PathMeasure?>(nil)
    let path: PathGeometry
    private var curves: [Curve] = []
    var length = 0.0

    static func of(_ path: PathGeometry) -> Self {
        if let match = recent.withLock({ $0?.path == path ? $0 : nil }) { return match }
        let result = Self(path)
        recent.withLock { $0 = result }
        return result
    }

    private init(_ path: PathGeometry) {
        self.path = path
        var here = Point.zero, origin = Point.zero
        var contour = 0
        for command in path.arcsAsCubics {
            var points = [here]
            var closes = false
            switch command {
            case .move(let p):
                contour += 1
                here = p
                origin = p
                continue
            case .line(let p): points.append(p)
            case .quadratic(let c, let p): points += [c, p]
            case .cubic(let a, let b, let p): points += [a, b, p]
            case .close:
                points.append(origin)
                closes = true
            }
            let curve = Curve(points, offset: length, contour: contour, closes: closes)
            here = points[points.count - 1]
            if curve.end > length || closes { curves.append(curve) }
            length = curve.end
        }
    }

    func portion(_ lower: Double, _ upper: Double) -> PathGeometry {
        guard length.isFinite, length > 0 else { return PathGeometry(segments: []) }
        let from = lower * length, to = upper * length
        var result: [PathGeometry.Segment] = []
        var contour: Int?
        var whole = true
        for curve in curves {
            if curve.offset > to { break }
            let first = contour != curve.contour
            if first {
                whole = from <= curve.offset
                contour = curve.contour
            }
            if curve.end <= from { continue }
            // Returning to the start can leave a zero-length close that still joins the two tangents.
            if curve.closes, curve.end == curve.offset {
                if whole, !first { result.append(.close) }
                continue
            }
            let a = curve.parameter(at: from), b = curve.parameter(at: to)
            guard b > a else { continue }
            let prefix = b == 1 ? curve.points : Curve.split(curve.points, at: b).left
            let part = a == 0 ? prefix : Curve.split(prefix, at: a / b).right
            if result.isEmpty || first { result.append(.move(part[0])) }
            switch part.count {
            case 4: result.append(.cubic(part[1], part[2], part[3]))
            case 3: result.append(.quadratic(part[1], part[2]))
            default: result.append(curve.closes && whole && b == 1 ? .close : .line(part[1]))
            }
        }
        return PathGeometry(segments: result)
    }

    private struct Curve: Sendable {
        let points: [Point]
        let offset: Double
        let contour: Int
        let closes: Bool
        var end: Double
        var stops: [(distance: Double, t: Double)] = []

        init(_ points: [Point], offset: Double, contour: Int, closes: Bool) {
            self.points = points
            self.offset = offset
            self.contour = contour
            self.closes = closes
            end = offset
            measure(points, from: 0, to: 1, depth: 0)
        }

        mutating func measure(_ p: [Point], from: Double, to: Double, depth: Int) {
            let last = p.count - 1
            let dx = p[last].x - p[0].x, dy = p[last].y - p[0].y
            let chord = hypot(dx, dy)
            guard chord.isFinite else { end = .infinity; return }
            if depth < 12, (1..<last).contains(where: { i in
                let t = Double(i) / Double(last)
                return hypot(p[i].x - p[0].x - t * dx, p[i].y - p[0].y - t * dy) > 0.001
            }) {
                let halves = Self.split(p, at: 0.5)
                let mid = (from + to) / 2
                measure(halves.left, from: from, to: mid, depth: depth + 1)
                measure(halves.right, from: mid, to: to, depth: depth + 1)
            } else {
                end += chord
                stops.append((end, to))
            }
        }

        func parameter(at distance: Double) -> Double {
            if distance <= offset { return 0 }
            if distance >= end { return 1 }
            var previous = (distance: offset, t: 0.0)
            for stop in stops {
                if distance <= stop.distance {
                    let share = (distance - previous.distance) / (stop.distance - previous.distance)
                    return previous.t + (stop.t - previous.t) * share
                }
                previous = stop
            }
            return 1
        }

        static func split(_ points: [Point], at t: Double) -> (left: [Point], right: [Point]) {
            var work = points
            var left = [points[0]], right = [points[points.count - 1]]
            for count in (1..<points.count).reversed() {
                for i in 0..<count {
                    let a = work[i], b = work[i + 1]
                    work[i] = Point(x: a.x * (1 - t) + b.x * t, y: a.y * (1 - t) + b.y * t)
                }
                left.append(work[0])
                right.append(work[count - 1])
            }
            return (left, right.reversed())
        }
    }
}
