// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import PackLightUI
import StateUI
import StateUITesting
import XCTest

@MainActor final class SearchLayoutTests: XCTestCase {
    func testLandscapeKeepsTheProgressBesideTheFirstRow() async throws {
        var room = TestLayout(size: Size(width: 825, height: 325))
        room.measure("trip.percentage") { _ in TestMeasure(size: Size(width: 51, height: 26)) }
        room.measure("trip.progress") { _ in TestMeasure(size: Size(width: 128, height: 17)) }
        for id in ["weight", "status"] {
            room.measure(id) { _ in TestMeasure(size: Size(width: 130, height: 19)) }
        }
        let window = try await TestWindow(configuration: .init(layout: room), motionLaw: .none) { MainPage() }
        let progress = try window.element("trip.cover").frame()
        let first = try window.element("row.1").frame()
        XCTAssertGreaterThan(first.x, progress.x + progress.width - 1)
        XCTAssertLessThan(first.y, 135)
        XCTAssertLessThan(progress.height, 130)
        try window.element("trip.percentage").expect(TextElementContract.text, "57%")
        for height in [390.0, 325, 285, 250, 220] {
            try await window.resize(to: Size(width: 825, height: height))
            let top = try window.element("trip.cover").frame()
            let weight = try window.element("weight.card").frame()
            XCTAssertEqual(top.y, 8, accuracy: 1)
            XCTAssertEqual(weight.y - top.y - top.height, 8, accuracy: 1)
            XCTAssertEqual(height - weight.y - weight.height, 8, accuracy: 1)
            for id in ["weight", "status", "limit"] {
                let frame = try window.element(id).frame()
                XCTAssertGreaterThan(frame.height, 0)
                XCTAssertLessThanOrEqual(frame.y + frame.height, height, id)
            }
        }
        try await window.close()
    }

    func testShortCardsKeepSpaceBetweenTheirContentsAndBothEdges() async throws {
        var room = TestLayout(size: Size(width: 812, height: 265))
        room.measure("trip.percentage") { _ in TestMeasure(size: Size(width: 55, height: 27)) }
        room.measure("trip.progress") { _ in TestMeasure(size: Size(width: 134, height: 19)) }
        for id in ["weight", "status"] {
            room.measure(id) { _ in TestMeasure(size: Size(width: 130, height: 19)) }
        }
        let window = try await TestWindow(configuration: .init(layout: room), motionLaw: .none) { MainPage() }
        for (box, first, last) in [("trip.cover", "trip.percentage", "trip.bar"), ("weight.card", "units", "limit")] {
            let frame = try window.element(box).frame()
            let top = try window.element(first).frame().y - frame.y
            let bottom = try window.element(last).frame()
            let gap = frame.y + frame.height - bottom.y - bottom.height
            XCTAssertGreaterThanOrEqual(min(top, gap), 10, box)
            XCTAssertEqual(top, gap, accuracy: 1, box)
            XCTAssertLessThanOrEqual(frame.y + frame.height, 265)
        }
        try await window.close()
    }

    func testSearchSpaceSurvivesKeyboardDismissalUntilTheScrollFinishes() async throws {
        let clock = TestClock()
        let full = Size(width: 390, height: 730)
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: full)), clock: clock) { MainPage() }
        let search = try window.element("search")
        let scroll = try window.element("packing.scroll")
        let list = try window.element("items.panel")
        try search.send(.focus)
        try await window.flush()
        try await window.resize(to: Size(width: 390, height: 330))
        try await clock.advance(by: .milliseconds(350), step: .milliseconds(50))
        try search.send(.type("Tent"))
        try await window.flush()
        XCTAssertGreaterThanOrEqual(try list.frame().height, full.height)
        try window.element("sort").send(.focus)
        try await window.flush()
        try await clock.advance(by: .milliseconds(40))
        try await window.resize(to: full)
        try await clock.advance(by: .milliseconds(350), step: .milliseconds(50))
        XCTAssertEqual(try scroll.value(ScrollViewContract.scrollOffset), .zero)
        XCTAssertLessThan(try list.frame().height, full.height)
        try await window.close()
    }

    func testFocusingBeforeTypingMovesToItemsAndLeavingReturnsToTheTop() async throws {
        let clock = TestClock()
        let room = TestLayout(size: Size(width: 390, height: 460))
        let window = try await TestWindow(configuration: .init(layout: room), clock: clock) { MainPage() }
        let scroll = try window.element("packing.scroll")
        let search = try window.element("search")
        func position() throws -> Double {
            try XCTUnwrap(scroll.value(ScrollViewContract.scrollOffset)).y
        }
        try search.send(.focus)
        try await window.flush()
        try await clock.advance(by: .milliseconds(150), step: .milliseconds(30))
        let midway = try position()
        XCTAssertGreaterThan(midway, 1)
        try await clock.advance(by: .milliseconds(250), step: .milliseconds(25))
        let reached = try position()
        XCTAssertGreaterThan(reached, midway)
        XCTAssertGreaterThan(reached, 160)
        try search.send(.type("Tent"))
        try await window.flush()
        try search.send(.type(""))
        try await window.flush()
        XCTAssertEqual(try position(), reached, accuracy: 1)
        try window.element("sort").send(.focus)
        try await window.flush()
        try await clock.advance(by: .milliseconds(150), step: .milliseconds(30))
        XCTAssertLessThan(try position(), reached)
        XCTAssertGreaterThan(try position(), 0)
        try await clock.advance(by: .milliseconds(250), step: .milliseconds(25))
        XCTAssertEqual(try position(), 0, accuracy: 0.1)
        try await window.close()
    }
}
