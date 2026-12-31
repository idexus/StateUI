// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import XCTest

final class AndroidShapeViewTests: XCTestCase {
    static var allTests: [(String, (AndroidShapeViewTests) -> () throws -> Void)] {
        [
            ("testARectangleAndAnEllipseFillTheirRoom", testARectangleAndAnEllipseFillTheirRoom),
            ("testDrawnGeometryFitsItsRoom", testDrawnGeometryFitsItsRoom),
            ("testAPathsArcBendsToItsTop", testAPathsArcBendsToItsTop),
            ("testAShapeAsksForNoRoom", testAShapeAsksForNoRoom),
            ("testARectangleDrawsWithinItsCornersOverItsBackground", testARectangleDrawsWithinItsCornersOverItsBackground),
            ("testACornerRoundsNoMoreThanHalfTheShorterSide", testACornerRoundsNoMoreThanHalfTheShorterSide),
        ]
    }

    static let red: UInt32 = 0xFFFF_0000

    /// A rectangle reaches its corners; an ellipse leaves them and fills its middle.
    func testARectangleAndAnEllipseFillTheirRoom() {
        onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Rectangle()
                        .fill(.red)
                        .width(20)
                        .height(20)
                        .alignment(horizontal: .start)
                    Ellipse()
                        .fill(.red)
                        .width(20)
                        .height(20)
                        .alignment(horizontal: .start)
                }
            }
            host.layOut()
            let shapes = host.views(AndroidShapeView.self)

            XCTAssertEqual(shapes[0].pixels(at: [(1, 1), (20, 20)]), [Self.red, Self.red])
            XCTAssertEqual(shapes[1].pixels(at: [(1, 1), (20, 20)]), [0, Self.red])
        }
    }

    /// A triangle authored 10 wide and 10 tall, fitted into 40 by 20 points: 20 by 20 in the middle, so the
    /// room's left edge is empty, the triangle's foot is filled, and beside its apex is empty.
    func testDrawnGeometryFitsItsRoom() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                Polygon([Point(x: 0, y: 10), Point(x: 5, y: 0), Point(x: 10, y: 10)]).fill(.red)
                    .width(40).height(20).alignment(horizontal: .start)
            }
            host.layOut()
            let triangle = try XCTUnwrap(host.views(AndroidShapeView.self).first)

            XCTAssertEqual(triangle.pixels(at: [(10, 38), (40, 36), (30, 2)]), [0, Self.red, 0])
        }
    }

    /// A half circle's arc, authored 20 wide, reaches its top in the middle - drawn as the shared curves.
    func testAPathsArcBendsToItsTop() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                Path(PathGeometry(from: Point(x: 0, y: 10)) { path in
                    path.arc(to: Point(x: 20, y: 10), radii: Size(width: 10, height: 10), rotation: 0, size: .small, sweep: .clockwise)
                    path.close()
                }).fill(.red).contentMode(.center)
                    .width(20).height(20).alignment(horizontal: .start)
            }
            host.layOut()
            let arc = try XCTUnwrap(host.views(AndroidShapeView.self).first)

            // Centered, the half circle stands from 10 to 30 pixels down: its top middle is filled, the
            // corner beside it is not.
            XCTAssertEqual(arc.pixels(at: [(20, 12), (2, 12)]), [Self.red, 0])
        }
    }

    func testAShapeAsksForNoRoom() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Rectangle()
                        .fill(.red)
                        .alignment(horizontal: .start)
                }
            }
            host.layOut()
            let rectangle = try XCTUnwrap(host.views(AndroidShapeView.self).first)

            XCTAssertEqual(rectangle.frame.height, 0)
        }
    }

    /// One rounded corner, the bottom left, shows the background there and nowhere else.
    func testARectangleDrawsWithinItsCornersOverItsBackground() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                Rectangle()
                    .fill(Color(hex: 0xFF0000))
                    .cornerRadius(topStart: 0, topEnd: 0, bottomStart: 20, bottomEnd: 0)
                    .background(Color(hex: 0x00FF00))
                    .width(100)
                    .height(100)
                    .alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()

            let shape = try XCTUnwrap(host.views(AndroidShapeView.self).first)
            let drawn = shape.pixels(at: [(1, 198), (198, 198), (1, 1), (100, 100)])
            XCTAssertEqual(
                drawn, [0xFF00_FF00, 0xFFFF_0000, 0xFFFF_0000, 0xFFFF_0000], drawn.map { String($0, radix: 16) }.description)
        }
    }

    /// A corner is round and no more than half the shorter side, by the host layer's rule: a radius wider than a
    /// short rectangle rounds its ends whole, a capsule.
    func testACornerRoundsNoMoreThanHalfTheShorterSide() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                Rectangle()
                    .fill(Color(hex: 0xFF0000))
                    .cornerRadius(100)
                    .background(Color(hex: 0x00FF00))
                    .width(200)
                    .height(40)
                    .alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()

            let shape = try XCTUnwrap(host.views(AndroidShapeView.self).first)
            let drawn = shape.pixels(at: [(8, 8), (60, 8), (200, 8)])
            XCTAssertEqual(
                drawn, [0xFF00_FF00, 0xFFFF_0000, 0xFFFF_0000],
                "beyond the round corner; within the end an oval would leave empty " + drawn.map { String($0, radix: 16) }.description)
        }
    }
}
