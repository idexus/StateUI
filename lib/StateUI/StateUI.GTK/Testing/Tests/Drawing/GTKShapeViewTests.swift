// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

@MainActor
final class GTKShapeViewTests: XCTestCase {
    private static let red: UInt32 = 0xFFFF_0000
    private static let blue: UInt32 = 0xFF00_00FF

    /// A rectangle fills its room, its corners rounded away.
    func testARectangleFillsItsRoomItsCornersRounded() throws {
        let colors = try drawn(width: 100, height: 60, at: [(50, 30), (50, 1), (1, 1)]) {
            Rectangle()
                .fill(Color(hex: 0xFF0000))
                .cornerRadius(20)
                .width(100)
                .height(60)
        }
        XCTAssertEqual(colors, [Self.red, Self.red, 0])
    }

    /// A corner wider than half the shorter side is held to it (`BoxArithmetic.fitted`): a long room's ends are
    /// rounded whole, a capsule, never an oval.
    func testACornerIsHeldToHalfTheShorterSide() throws {
        let colors = try drawn(width: 100, height: 20, at: [(1, 1), (12, 2), (50, 10)]) {
            Rectangle()
                .fill(Color(hex: 0xFF0000))
                .cornerRadius(50)
                .width(100)
                .height(20)
        }
        XCTAssertEqual(colors, [0, Self.red, Self.red], "beyond the round corner; within the end an oval would leave empty")
    }

    /// An ellipse fills its room, and nothing beyond its curve.
    func testAnEllipseFillsItsRoom() throws {
        let colors = try drawn(width: 100, height: 60, at: [(50, 30), (5, 30), (3, 3)]) {
            Ellipse()
                .fill(Color(hex: 0xFF0000))
                .width(100)
                .height(60)
        }
        XCTAssertEqual(colors, [Self.red, Self.red, 0])
    }

    /// A path of its own is placed by its aspect: fitted, a triangle keeps its shape; stretched, it covers a wide
    /// room.
    func testAPathIsPlacedByItsAspect() throws {
        let fitted = try drawn(width: 40, height: 40, at: [(35, 5), (5, 35)]) {
            Path(PathGeometry(from: Point(x: 0, y: 0)) { path in
                path.line(to: Point(x: 10, y: 0))
                path.line(to: Point(x: 10, y: 10))
                path.close()
            }).fill(Color(hex: 0xFF0000)).width(40).height(40)
        }
        XCTAssertEqual(fitted, [Self.red, 0])

        let stretched = try drawn(width: 80, height: 40, at: [(75, 5), (70, 20), (5, 35)]) {
            Path(PathGeometry(from: Point(x: 0, y: 0)) { path in
                path.line(to: Point(x: 10, y: 0))
                path.line(to: Point(x: 10, y: 10))
                path.close()
            }).fill(Color(hex: 0xFF0000)).contentMode(.stretch).width(80).height(40)
        }
        XCTAssertEqual(stretched, [Self.red, Self.red, 0])
    }

    /// A polygon is filled inside its points, and a line outlined from end to end, in the middle of its room.
    func testAPolygonAndALineAreDrawnFromTheirPoints() throws {
        let polygon = try drawn(width: 20, height: 20, at: [(10, 10)]) {
            Polygon([Point(x: 0, y: 0), Point(x: 10, y: 0), Point(x: 10, y: 10), Point(x: 0, y: 10)])
                .fill(Color(hex: 0x0000FF)).width(20).height(20)
        }
        XCTAssertEqual(polygon, [Self.blue])

        let line = try drawn(width: 40, height: 10, at: [(20, 5), (20, 0.5)]) {
            Line(from: Point(x: 0, y: 0), to: Point(x: 40, y: 0)).stroke(Color(hex: 0xFF0000)).lineWidth(4).width(40).height(10)
        }
        XCTAssertEqual(line, [Self.red, 0])
    }

    /// A gradient runs across the shape it fills.
    func testAGradientRunsAcrossTheShape() throws {
        let colors = try drawn(width: 100, height: 20, at: [(1, 10), (99, 10)]) {
            Rectangle()
                .fill(.linearGradient(
                    [GradientStop(Color(hex: 0xFF0000), 0), GradientStop(Color(hex: 0x0000FF), 1)],
                    from: Point(x: 0, y: 0), to: Point(x: 1, y: 0)))
                .width(100)
                .height(20)
        }
        XCTAssertGreaterThan(colors[0] >> 16 & 0xFF, 0xE0, "red at the start")
        XCTAssertGreaterThan(colors[1] & 0xFF, 0xE0, "blue at the end")
    }

    /// A gradient's stops stand in the order of their offsets, whatever order they are written in: written from the
    /// last, it is red at its start and blue at its end.
    func testAGradientsStopsStandInTheOrderOfTheirOffsets() throws {
        let colors = try drawn(width: 100, height: 20, at: [(1, 10), (99, 10)]) {
            Rectangle()
                .fill(.linearGradient(
                    [GradientStop(Color(hex: 0x0000FF), 1), GradientStop(Color(hex: 0xFF0000), 0)],
                    from: Point(x: 0, y: 0), to: Point(x: 1, y: 0)))
                .width(100)
                .height(20)
        }
        XCTAssertGreaterThan(colors[0] >> 16 & 0xFF, 0xE0, "red at the start")
        XCTAssertGreaterThan(colors[1] & 0xFF, 0xE0, "blue at the end")
    }

    /// A geometry that fills its room at its own size - placed where it stands, its placement the identity - is
    /// drawn.
    func testAGeometryAtItsOwnSizeIsDrawn() throws {
        let colors = try drawn(width: 56, height: 56, at: [(28, 40), (5, 5)]) {
            Path(PathGeometry(from: Point(x: 28, y: 0)) { path in
                path.line(to: Point(x: 56, y: 56))
                path.line(to: Point(x: 0, y: 56))
                path.close()
            }).fill(Color(hex: 0xFF0000)).width(56).height(56)
        }
        XCTAssertEqual(colors, [Self.red, 0])
    }

    /// Dashes and gaps are outline widths, and an offset of half the pattern puts dashes where the gaps were.
    func testDashesAreOutlineWidths() throws {
        let plain = try drawn(width: 200, height: 8, at: [(6, 4), (16, 4), (26, 4)]) {
            Line(from: Point(x: 0, y: 4), to: Point(x: 200, y: 4)).stroke(Color(hex: 0xFF0000)).lineWidth(4)
                .dash([3, 2]).width(200).height(8)
        }
        XCTAssertEqual(plain, [Self.red, 0, Self.red], "a dash of 12, a gap of 8")

        let shifted = try drawn(width: 200, height: 8, at: [(6, 4), (16, 4)]) {
            Line(from: Point(x: 0, y: 4), to: Point(x: 200, y: 4)).stroke(Color(hex: 0xFF0000)).lineWidth(4)
                .dash([3, 2]).dashPhase(2.5).width(200).height(8)
        }
        XCTAssertEqual(shifted, [0, Self.red], "half a pattern on")
    }

    /// The colors at `points` of `shape`, sized `width` by `height`, read from the layout holding it.
    private func drawn(
        width: Double, height: Double, at points: [(Double, Double)], _ shape: @escaping @MainActor () -> any View
    ) throws -> [UInt32] {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack { AnyView(shape()) }
                    .alignment(horizontal: .start, vertical: .top)
            }
            let stack = try XCTUnwrap(host.views(GTKStackView.self).first)
            XCTAssertEqual(host.views(GTKShapeView.self).count, 1, "one shape, a panel of its own")
            host.settle { stack.pixels(at: [(width / 2, height / 2)]) != [0] }
            return stack.pixels(at: points)
        }
    }
}
