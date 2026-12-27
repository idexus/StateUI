// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import StateUITooling
import XCTest

final class PathImportTests: XCTestCase {
    func testRelativeAndRepeatedPointsUseTheLastMoveAfterClosing() throws {
        XCTAssertEqual(try PathImport.swift(from: "M10 20 30 40l5-10h10v5zl2 3"), """
        PathGeometry(from: Point(x: 10, y: 20)) { path in
            path.line(to: Point(x: 30, y: 40))
            path.line(to: Point(x: 35, y: 30))
            path.line(to: Point(x: 45, y: 30))
            path.line(to: Point(x: 45, y: 35))
            path.close()
            path.line(to: Point(x: 12, y: 23))
        }
        """)
    }

    func testSmoothControlsAndAdjacentFlags() throws {
        let curves = try PathImport.swift(from: "M0 0 C10 0 20 10 30 10 S50 20 60 10 Q70 0 80 10 T100 10")
        XCTAssertTrue(curves.contains("control1: Point(x: 40, y: 10)"))
        XCTAssertTrue(curves.contains("control: Point(x: 90, y: 20)"))
        let arc = try PathImport.swift(from: "M1e1 -.5 A5 5 0 1110 10,5 5 0 0,0 0 0")
        XCTAssertTrue(arc.contains("Point(x: 10, y: -0.5)"))
        XCTAssertTrue(arc.contains("size: .large, sweep: .clockwise"))
        XCTAssertTrue(arc.contains("size: .small, sweep: .counterclockwise"))
        XCTAssertTrue(try PathImport.swift(from: "M0 0a1 1 0 011 1").contains("Point(x: 1, y: 1)"))
    }

    func testMalformedInputFailsWithAPosition() {
        let bad = ["", "L1 2", "M0 0L1", "M0 0A1 1 0 211 1", "M0 0X1 2", "M1e999 0", "M1e308 0l1e308 0",
                   "M0 0z1 2", "M0 0S1 1 2", "M0 0Q1 2 3", "M0 0T1", "M0 0A1 1 0 0 1 2", "M0 0L1 1 2"]
        for source in bad + "MmLlHhVvCcSsQqTtAa".map({ "M0 0z \($0)" }) {
            XCTAssertThrowsError(try PathImport.swift(from: source), source) { error in
                XCTAssertTrue(String(describing: error).contains("character"), "\(error)")
            }
        }
    }
}
