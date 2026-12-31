// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import GalleryUI
import StateUI
import StateUITesting
import XCTest

@MainActor
final class GeometryReaderSampleTests: XCTestCase {
    func testRepeatedPressesMoveThePanelAndTheThumbTogether() async throws {
        let clock = TestClock()
        let layout = TestLayout(size: Size(width: 720, height: 900))
        let window = try await TestWindow(configuration: .init(layout: layout), clock: clock) { GeometryReaderSample() }
        let panel = try window.element("frameReader.panel")
        let slider = try window.element("frameReader.width")
        let button = try window.element("frameReader.animate")
        for target in [340.0, 140.0, 340.0] {
            let start = try panel.frame().width
            try button.send(.activate)
            try await window.flush()
            try await clock.advance(by: .milliseconds(150))
            let middle = try panel.frame().width
            XCTAssertGreaterThan(middle, min(start, target))
            XCTAssertLessThan(middle, max(start, target))
            XCTAssertEqual(try XCTUnwrap(slider.value(RangeElementContract.value)), middle, accuracy: 1)
            try await clock.advance(by: .milliseconds(350))
            XCTAssertEqual(try panel.frame().width, target, accuracy: 1)
        }
        try await window.close()
    }
}
