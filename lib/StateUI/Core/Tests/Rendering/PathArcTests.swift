// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

@MainActor
final class PathArcTests: XCTestCase {
    /// Radii of any size draw an arc of numbers ending where the arc does: radii too small to reach are scaled up
    /// as any are - a millionth or a 1e-300 draws the same half circle - and radii vastly past the chord draw it.
    func testArcsOfAnyRadiiDrawNumbers() throws {
        func numbers(_ commands: [HostArclessCommand]) -> [Double] {
            commands.flatMap { command -> [Double] in
                switch command {
                case .cubic(let a, let b, let c): [a.x, a.y, b.x, b.y, c.x, c.y]
                case .line(let p), .move(let p): [p.x, p.y]
                default: []
                }
            }
        }
        func drawn(_ radius: Double, to end: Point, rotation: Double = 0, large: Bool = false, sweep: Bool = true)
            -> [HostArclessCommand] {
            PathGeometry.arc(from: .zero, to: end, radiusX: radius, radiusY: radius / 2, rotation: rotation,
                         largeArc: large, sweep: sweep)
        }
        var wrong: [String] = []
        for radius in [1e-300, 1e-200, 1e-6, 1, 1e6, 1e200, 1e300, Double.greatestFiniteMagnitude, 5e-324] {
            for end in [Point(x: 2, y: 0), Point(x: 2, y: 2), Point(x: 0, y: 2), Point(x: -1e-3, y: 5)] {
                for (rotation, large, sweep) in [(0.0, false, true), (45, true, false), (1e300, true, true)] {
                    let curves = drawn(radius, to: end, rotation: rotation, large: large, sweep: sweep)
                    let ending: Point? = switch curves.last {
                    case .cubic(_, _, let at), .line(let at): at
                    default: nil
                    }
                    if !numbers(curves).allSatisfy(\.isFinite) || ending != end {
                        wrong.append("\(radius) to \(end), \(rotation) \(large) \(sweep): \(curves)")
                    }
                }
            }
        }
        XCTAssertEqual(wrong, [])
        let (tiny, small) = (numbers(drawn(1e-300, to: Point(x: 2, y: 0))), numbers(drawn(1e-6, to: Point(x: 2, y: 0))))
        XCTAssertEqual(tiny.count, small.count)
        for (one, other) in zip(tiny, small) { XCTAssertEqual(one, other, accuracy: 1e-9, "scaled up to just reach") }
        XCTAssertEqual(drawn(1e300, to: Point(x: 2, y: 0)), [.line(Point(x: 2, y: 0))], "flatter than any display shows")
        XCTAssertFalse(drawn(1e-200, to: Point(x: 2, y: 2)).isEmpty)
    }

    /// An arc whose radii stand far past its chord is the chord the short way round and the whole ellipse less the
    /// chord the long way: fitted to a room by its frame, as a host fits a shape, the long one is the ellipse.
    func testALargeArcOfRadiiFarPastItsChordIsTheWholeEllipse() throws {
        func sampled(_ commands: [HostArclessCommand]) -> [Point] {
            var (at, points) = (Point.zero, [Point.zero])
            for curve in commands {
                switch curve {
                case .cubic(let a, let b, let end):
                    for step in 1...16 {
                        let t = Double(step) / 16, s = 1 - t
                        points.append(Point(
                            x: s * s * s * at.x + 3 * s * s * t * a.x + 3 * s * t * t * b.x + t * t * t * end.x,
                            y: s * s * s * at.y + 3 * s * s * t * a.y + 3 * s * t * t * b.y + t * t * t * end.y))
                    }
                    at = end
                case .line(let end):
                    (at, points) = (end, points + [end])
                default: XCTFail("\(curve)")
                }
            }
            return points
        }
        for (radius, chord) in [(1_000.0, 1e-6), (1e10, 2), (1e100, 2), (1e300, 1)] {
            for (squash, rotation) in [(1.0, 0.0), (0.5, 0), (0.5, 90)] {
                for sweep in [false, true] {
                    let named = "r \(radius) chord \(chord) squash \(squash) rotation \(rotation) sweep \(sweep)"
                    func drawn(large: Bool) -> [Point] {
                        sampled(PathGeometry.arc(from: .zero, to: Point(x: chord, y: 0), radiusX: radius, radiusY: radius * squash,
                                             rotation: rotation, largeArc: large, sweep: sweep))
                    }
                    let short = drawn(large: false)
                    XCTAssertLessThanOrEqual(short.map { abs($0.y) }.max() ?? .infinity, chord * 1e-6, "short: \(named)")

                    let long = drawn(large: true)
                    let (xs, ys) = (long.map(\.x), long.map(\.y))
                    let (width, height) = (xs.max()! - xs.min()!, ys.max()! - ys.min()!)
                    let across = rotation == 0 ? squash : 1 / squash
                    XCTAssertEqual(height / width, across, accuracy: 1e-3, "the long way's frame: \(named)")
                    let center = Point(x: (xs.max()! + xs.min()!) / 2, y: (ys.max()! + ys.min()!) / 2)
                    let off = long.map { point in
                        abs(hypot((point.x - center.x) / (width / 2), (point.y - center.y) / (height / 2)) - 1)
                    }
                    XCTAssertLessThan(off.max()!, 1e-3, "every point on the ellipse fitted to the room: \(named)")
                }
            }
        }
    }

    /// A half turn of a circle is two quarter-turn curves that end exactly where the arc does, the first at
    /// the circle's side; every other command passes as it is.
    func testAnArcIsDrawnAsQuarterTurnCurves() throws {
        let path = PathGeometry(from: .zero) { p in
            p.arc(to: Point(x: 2, y: 0), radii: Size(width: 1, height: 1), size: .small, sweep: .clockwise)
            p.line(to: Point(x: 3, y: 0))
        }
        let drawn = path.arcsAsCubics

        XCTAssertEqual(drawn.count, 4)
        XCTAssertEqual(drawn.first, HostArclessCommand.move(Point(x: 0, y: 0)))
        guard case .cubic(_, _, let middle) = drawn[1], case .cubic(_, _, let end) = drawn[2] else {
            return XCTFail("\(drawn)")
        }
        XCTAssertEqual(middle.x, 1, accuracy: 1e-9)
        XCTAssertEqual(abs(middle.y), 1, accuracy: 1e-9)
        XCTAssertEqual(end, Point(x: 2, y: 0))
        XCTAssertEqual(drawn.last, .line(Point(x: 3, y: 0)))
    }
}
