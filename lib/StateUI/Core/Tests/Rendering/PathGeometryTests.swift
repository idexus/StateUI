// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

@MainActor
final class PathGeometryTests: XCTestCase {
    func testOneOutlineServesTheShapeAndBothCanvasOperations() throws {
        let end = Point(x: 12, y: 30)
        let path = PathGeometry(from: .zero) { p in
            p.line(to: end)
            p.move(to: .zero)
            p.quadratic(to: end, control: Point(x: 9, y: 2))
            p.cubic(to: .zero, control1: end, control2: .zero)
            p.arc(to: end, radii: Size(width: 8, height: 6), rotation: 30, size: .large, sweep: .counterclockwise)
        }
        let value = path.memberValue
        XCTAssertEqual(PathGeometry(memberValue: value), path)
        XCTAssertEqual(Path(path).node.properties[PathContract.geometry.token], value)
        XCTAssertEqual(Draw.strokePath(path).arguments, [value])
        XCTAssertEqual(Draw.fillPath(path).arguments, [value])
        var closed = path
        closed.close()
        let once = closed
        closed.close()
        XCTAssertEqual(closed, once)
        XCTAssertNotEqual(closed, path)
        XCTAssertEqual(path.memberValue, value)
        XCTAssertEqual(closed.arcsAsCubics.last, .close)
    }

    func testCloseStartsTheNextArcAtTheContoursOwnBeginning() {
        let start = Point(x: 10, y: 0)
        let end = Point(x: 20, y: 0)
        let path = PathGeometry(from: .zero) { p in
            p.move(to: start)
            p.line(to: Point(x: 20, y: 80))
            p.close()
            p.arc(to: end, radii: Size(width: -5, height: 5), size: .small, sweep: .clockwise)
        }
        let half = PathGeometry(from: start) { p in
            p.arc(to: end, radii: Size(width: 5, height: 5), size: .small, sweep: .clockwise)
        }
        XCTAssertEqual(Array(path.arcsAsCubics.dropFirst(4)), Array(half.arcsAsCubics.dropFirst()))
    }

    func testNonFiniteInputInvalidatesTheEntireDrawingOfThatPath() {
        for bad in [Double.nan, .infinity, -.infinity] {
            var path = PathGeometry(from: .zero)
            path.line(to: Point(x: 5, y: 5))
            path.quadratic(to: .zero, control: Point(x: bad, y: 1))
            path.move(to: .zero)
            path.line(to: Point(x: 10, y: 0))
            XCTAssertEqual(path.arcsAsCubics, [])
            XCTAssertEqual(path, PathGeometry(from: Point(x: bad, y: 1)))
            XCTAssertNil(PathGeometry(memberValue: path.memberValue))
        }
    }

    func testMalformedRecordsAreRejectedAsAWhole() throws {
        let path = PathGeometry(from: .zero) { p in p.line(to: Point(x: 2, y: 3)) }
        let records = try XCTUnwrap(path.memberValue.values)
        for bad: MemberValue in [
            .values([]), .values([.enumeration(99)]), .values([.enumeration(1), .numbers([2])]),
            .values([.enumeration(1), .numbers([1, .infinity])]), .nothing
        ] {
            XCTAssertNil(PathGeometry(memberValue: .values(records + [bad])))
        }
        XCTAssertNil(PathGeometry(memberValue: .values(Array(records.dropFirst()))))
    }
}
