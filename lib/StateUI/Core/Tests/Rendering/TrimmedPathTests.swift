// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
import XCTest

final class TrimmedPathTests: XCTestCase {
    func testTrimsByLengthAndNeverJoinsSeparateContours() {
        let path = PathGeometry(from: .zero) { p in
            p.line(to: Point(x: 10, y: 0))
            p.move(to: Point(x: 20, y: 0))
            p.line(to: Point(x: 110, y: 0))
        }
        XCTAssertEqual(path.trimmed(from: -1, to: 0.5).arcsAsCubics, [
            .move(.zero), .line(Point(x: 10, y: 0)), .move(Point(x: 20, y: 0)), .line(Point(x: 60, y: 0))
        ])
        XCTAssertTrue(path.trimmed(from: 0.8, to: 0.3).arcsAsCubics.isEmpty)
        XCTAssertTrue(path.trimmed(from: .nan, to: 1).arcsAsCubics.isEmpty)
        XCTAssertEqual(path.trimmed(from: 0, to: 2), path)
    }

    func testAFullyIncludedContourKeepsItsJoinEvenIfItAlreadyReturnedToItsStart() {
        let corner = Point(x: 10, y: 0)
        let path = PathGeometry(from: .zero) { p in
            p.line(to: corner)
            p.line(to: .zero)
            p.close()
            p.move(to: corner)
            p.line(to: Point(x: 30, y: 0))
        }
        XCTAssertEqual(path.trimmed(to: 0.5).arcsAsCubics, [.move(.zero), .line(corner), .line(.zero), .close])
        XCTAssertEqual(path.trimmed(from: 0.25, to: 0.5).arcsAsCubics, [.move(corner), .line(.zero)])
    }

    func testHalfAnArcEndsAtTheTopOfItsSemicircle() {
        let path = PathGeometry(from: .zero) { p in
            p.arc(to: Point(x: 20, y: 0), radii: Size(width: 10, height: 10), size: .small, sweep: .clockwise)
        }
        guard case .cubic(_, _, let point) = path.trimmed(to: 0.5).arcsAsCubics.last else {
            return XCTFail("An arc is cut on the same cubics the host draws")
        }
        XCTAssertEqual(point.x, 10, accuracy: 0.01)
        XCTAssertEqual(point.y, -10, accuracy: 0.01)
    }

    func testACloseHasLengthAndACutCurveKeepsItsDegree() {
        let end = Point(x: 20, y: 0)
        let path = PathGeometry(from: .zero) { p in p.line(to: end); p.close() }
        XCTAssertEqual(path.trimmed(from: 0.5, to: 0.75).arcsAsCubics, [.move(end), .line(Point(x: 10, y: 0))])
        let quad = PathGeometry(from: .zero) { $0.quadratic(to: end, control: .zero) }
        let cubic = PathGeometry(from: .zero) { $0.cubic(to: end, control1: .zero, control2: .zero) }
        guard case .quadratic(_, let a) = quad.trimmed(from: 0, to: 0.5).arcsAsCubics.last,
              case .cubic(_, _, let b) = cubic.trimmed(from: 0, to: 0.5).arcsAsCubics.last else {
            return XCTFail("The cut must preserve the curve")
        }
        XCTAssertEqual(a.x, 10, accuracy: 0.01)
        XCTAssertEqual(b.x, 10, accuracy: 0.01)
    }
}
