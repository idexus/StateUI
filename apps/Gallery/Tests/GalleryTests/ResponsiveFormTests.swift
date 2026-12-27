// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import GalleryUI
import StateUI
import StateUITesting
import XCTest

@MainActor
final class ResponsiveFormTests: XCTestCase {
    func testEachSliderHasRoomToDragAndMovesOnlyItsOwnFields() async throws {
        let form = try XCTUnwrap(GridSample().examples.last?.view)
        var room = TestLayout(size: Size(width: 300, height: 640))
        for title in ["Home", "Work"] {
            room.measure(title + ".width") { _ in TestMeasure(size: Size(width: 24, height: 28)) }
        }
        let window = try await TestWindow(configuration: .init(layout: room), motionLaw: .none) { AnyView(form) }
        let home = try window.element("Home.width"), work = try window.element("Work.width")
        let first = try window.element("Home.city"), second = try window.element("Work.city")
        let generation = try second.presentation().generation
        let homeWidth = try first.frame().width
        let workWidth = try second.frame().width
        XCTAssertGreaterThan(try home.frame().width, 150)
        XCTAssertGreaterThan(try work.frame().width, 150)

        try await second.perform(.type("Lisbon"))
        try await home.perform(.slide(to: 170))
        XCTAssertGreaterThan(try first.frame().width, homeWidth)
        XCTAssertEqual(try second.frame().width, workWidth)
        try await work.perform(.slide(to: 250))
        XCTAssertLessThan(try second.frame().width, workWidth)
        XCTAssertEqual(try second.presentation().generation, generation)
        try second.expect(TextElementContract.text, "Lisbon")
        try await window.close()
    }
}
