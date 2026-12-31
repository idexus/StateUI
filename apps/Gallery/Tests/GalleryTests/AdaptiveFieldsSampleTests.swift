// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import GalleryUI
import StateUI
import StateUITesting
import XCTest

@MainActor
final class AdaptiveFieldsSampleTests: XCTestCase {
    func testTheRoomSliderCanShowBothArrangementsOnANarrowPhone() async throws {
        var room = TestLayout(size: Size(width: 240, height: 600))
        for id in ["adaptive.name", "adaptive.city"] {
            room.measure(id) { _ in TestMeasure(size: Size(width: 110, height: 44)) }
        }
        let window = try await TestWindow(configuration: .init(layout: room), motionLaw: .none) { AdaptiveFieldsSample() }
        let name = try window.element("adaptive.name")
        let city = try window.element("adaptive.city")
        let slider = try window.element("adaptive.room")
        let generation = try city.presentation().generation
        let least = try XCTUnwrap(slider.value(RangeElementContract.minimum))
        let most = try XCTUnwrap(slider.value(RangeElementContract.maximum))
        XCTAssertGreaterThan(try city.frame().x, try name.frame().x)
        try await city.perform(.type("Gdańsk"))
        try await slider.perform(.slide(to: least))
        XCTAssertGreaterThan(try city.frame().y, try name.frame().y)
        try await slider.perform(.slide(to: most))
        XCTAssertEqual(try city.frame().y, try name.frame().y)
        XCTAssertGreaterThan(try city.frame().x, try name.frame().x)
        XCTAssertEqual(try city.presentation().generation, generation)
        try city.expect(TextElementContract.text, "Gdańsk")
        try await window.close()
    }
}
