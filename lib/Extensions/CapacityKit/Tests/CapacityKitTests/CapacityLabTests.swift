// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CapacityKit
import StateUI
import StateUITesting
import XCTest

@MainActor final class CapacityLabTests: XCTestCase {
    func testIndependentWindowsShowTheActualPercentageAndAnUnavailableLimit() async throws {
        let app = try await TestApplication { CapacityLab() }
        let first = try app.firstWindow()
        let other = try await app.openWindow()
        try first.element("gauge").expect(VisualElementContract.accessibilityValue, "99%")
        try await first.element("add").perform(.activate)
        try first.element("gauge").expect(VisualElementContract.accessibilityValue, "114%")
        try other.element("gauge").expect(VisualElementContract.accessibilityValue, "99%")
        try await first.element("double").perform(.activate)
        try first.element("gauge").expect(VisualElementContract.accessibilityValue, "57%")
        try await first.element("clear").perform(.activate)
        try first.element("gauge").expect(VisualElementContract.accessibilityValue, "—")
        try await app.close()
    }

    func testRedirectionSamplesBothLanesAndResizesWithoutMovingTime() async throws {
        let clock = TestClock()
        let room = TestLayout(size: Size(width: 300, height: 480))
        let window = try await TestWindow(configuration: .init(layout: room), clock: clock) { LabPage() }
        let level = try window.element("level")
        func check(_ fraction: Double) throws {
            let frame = try level.frame()
            XCTAssertGreaterThan(frame.width, 0)
            try level.expect(CanvasContract.drawing, [
                Draw.fillRectangle(x: 0, y: 0, width: fraction * frame.width, height: 8)
            ])
        }
        try check(0.99)
        try window.element("double").send(.activate)
        try await window.flush()
        try await clock.advance(by: .milliseconds(200), step: .milliseconds(20))
        try check(4950.0 / 7500)
        try await window.resize(to: Size(width: 180, height: 480))
        try check(4950.0 / 7500)
        try window.element("empty").send(.activate)
        try await window.flush()
        try await clock.advance(by: .milliseconds(400), step: .milliseconds(20))
        try check(0)
        try await window.close()
    }
}
