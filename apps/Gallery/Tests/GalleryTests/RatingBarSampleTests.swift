// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import GalleryUI
import StateUI
import StateUITesting
import XCTest

@MainActor
final class RatingBarSampleTests: XCTestCase {
    func testTheLabelShowsTheTargetWhileBothControlsMoveTogether() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { RatingBarSample() }
        let bar = try window.element("rating.stars")
        let slider = try window.element("rating.slider")
        let label = try window.element("rating.label")
        try bar.expect(RatingBarContract.rating, 1)
        try slider.expect(RangeElementContract.value, 1)
        try label.expect(TextElementContract.text, "1 out of 5")

        try window.element("rating.five").send(.activate)
        try await window.flush()
        try label.expect(TextElementContract.text, "5 out of 5")
        try bar.expect(RatingBarContract.rating, 1)

        try await clock.advance(by: .milliseconds(400))
        let halfway = try XCTUnwrap(slider.value(RangeElementContract.value))
        XCTAssertGreaterThan(halfway, 1)
        XCTAssertLessThan(halfway, 5)
        XCTAssertEqual(try XCTUnwrap(bar.value(RatingBarContract.rating)), halfway, accuracy: 0.001)
        try label.expect(TextElementContract.text, "5 out of 5")

        try await clock.advance(by: .milliseconds(400))
        try bar.expect(RatingBarContract.rating, 5)
        try slider.expect(RangeElementContract.value, 5)
        try await window.close()
    }

    func testOneStarRedirectsBothControlsFromTheirCurrentPosition() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { RatingBarSample() }
        let bar = try window.element("rating.stars")
        let slider = try window.element("rating.slider")
        let label = try window.element("rating.label")
        try window.element("rating.five").send(.activate)
        try await window.flush()
        try await clock.advance(by: .milliseconds(300))
        let before = try XCTUnwrap(slider.value(RangeElementContract.value))
        XCTAssertGreaterThan(before, 1)
        XCTAssertLessThan(before, 5)

        try window.element("rating.one").send(.activate)
        try await window.flush()
        try label.expect(TextElementContract.text, "1 out of 5")
        XCTAssertEqual(try XCTUnwrap(slider.value(RangeElementContract.value)), before, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(bar.value(RatingBarContract.rating)), before, accuracy: 0.001)

        try await clock.advance(by: .milliseconds(400))
        let returning = try XCTUnwrap(slider.value(RangeElementContract.value))
        XCTAssertGreaterThan(returning, 1)
        XCTAssertLessThan(returning, before)
        XCTAssertEqual(try XCTUnwrap(bar.value(RatingBarContract.rating)), returning, accuracy: 0.001)
        try await clock.advance(by: .milliseconds(400))
        try slider.expect(RangeElementContract.value, 1)
        try bar.expect(RatingBarContract.rating, 1)
        try await window.close()
    }

    func testDraggingTheSliderInterruptsTheSharedMotion() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { RatingBarSample() }
        let slider = try window.element("rating.slider")
        try window.element("rating.five").send(.activate)
        try await window.flush()
        try await clock.advance(by: .milliseconds(200))
        try slider.send(.slide(to: 2.75))
        try await window.flush()
        try window.element("rating.label").expect(TextElementContract.text, "2 out of 5")
        try await clock.advance(by: .seconds(1))
        try slider.expect(RangeElementContract.value, 2.75)
        try window.element("rating.stars").expect(RatingBarContract.rating, 2.75)
        try await window.close()
    }
}
