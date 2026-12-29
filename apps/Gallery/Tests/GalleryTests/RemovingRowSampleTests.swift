// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import GalleryUI
import StateUI
import StateUITesting
import XCTest

@MainActor
final class RemovingRowSampleTests: XCTestCase {
    func testRowsLeaveRoomForTheMeasuredDeleteButton() async throws {
        var room = TestLayout(size: Size(width: 320, height: 900))
        room.measure("delete.Milk") { _ in TestMeasure(size: Size(width: 88, height: 48)) }
        room.measure("delete.Bread") { _ in TestMeasure(size: Size(width: 102, height: 58)) }
        let window = try await TestWindow(configuration: .init(layout: room), motionLaw: .none) { RemovingRowSample() }
        let first = try window.element("delete.Milk")
        let second = try window.element("delete.Bread")
        XCTAssertGreaterThanOrEqual(try first.frame().height, 48)
        XCTAssertGreaterThanOrEqual(try second.frame().height, 58)
        let before = try second.frame().y
        try await first.perform(.activate)
        XCTAssertLessThan(try second.frame().y, before)
        XCTAssertGreaterThanOrEqual(try second.frame().height, 58)
        try await window.close()
    }
}
