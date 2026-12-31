// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import PackLightUI
import StateUI
import StateUITesting
import XCTest

@MainActor final class MainPageTests: XCTestCase {
    private func open(width: Double = 1060) async throws -> TestWindow {
        let room = TestLayout(size: Size(width: width, height: 1100))
        return try await TestWindow(configuration: .init(layout: room), motionLaw: .none, clock: TestClock()) { MainPage() }
    }

    func testOneMoreBottleCrossesTheLimitAndUndoRestoresTheTrip() async throws {
        let window = try await open()
        try window.element("weight").expect(TextElementContract.text, "4.95 kg / 5 kg")
        try window.element("status").expect(TextElementContract.text, "50 g remaining")
        try window.element("capacity").expect(VisualElementContract.accessibilityValue, "99%")
        try window.element("plus.4").send(.activate)
        try await window.flush()
        try window.element("weight").expect(TextElementContract.text, "5.7 kg / 5 kg")
        try window.element("status").expect(TextElementContract.text, "700 g over limit")
        try window.element("capacity").expect(VisualElementContract.accessibilityValue, "114%")
        try window.element("undo").send(.activate)
        try await window.flush()
        try window.element("quantity.4").expect(TextElementContract.text, "1")
        try window.element("weight").expect(TextElementContract.text, "4.95 kg / 5 kg")
        try await window.close()
    }

    func testDuplicateNamesSortAndResizeKeepTheSameDraft() async throws {
        let window = try await open()
        try window.element("edit.1").send(.activate)
        try await window.flush()
        try window.element("draft.name").send(.type("Tent"))
        try await window.flush()
        try window.element("save").send(.activate)
        try await window.flush()
        try window.element("edit.2").send(.activate)
        try await window.flush()
        let row = try window.element("row.2")
        XCTAssertEqual(try row.count("draft.name"), 1)
        let field = try row.element("draft.name")
        XCTAssertTrue(try field.hasFocus())
        try field.send(.type("Expedition tent"))
        try await window.flush()
        try window.element("sort").send(.choose("Heaviest"))
        try await window.flush()
        let generation = try field.presentation().generation
        for width in [840.0, 839, 540, 539, 375, 1024] {
            try await window.resize(to: Size(width: width, height: 1100))
            let current = try window.element("draft.name")
            XCTAssertEqual(try current.presentation().generation, generation)
            try current.expect(TextElementContract.text, "Expedition tent")
            XCTAssertTrue(try current.hasFocus())
        }
        try window.element("save").send(.activate)
        try await window.flush()
        try window.element("search").send(.type("expedition"))
        try await window.flush()
        XCTAssertEqual(try window.count("edit.1"), 0)
        XCTAssertEqual(try window.count("edit.2"), 1)
        try await window.close()
    }

    func testMovingAnItemPreservesItsIdentityAndQuantity() async throws {
        let window = try await open()
        try window.element("plus.4").send(.activate)
        try await window.flush()
        let first = try window.element("row.1")
        let bottle = try window.element("row.4")
        let generation = try bottle.presentation().generation
        XCTAssertGreaterThan(try bottle.frame().y, try first.frame().y)
        XCTAssertGreaterThan(try bottle.frame().width, 300)
        XCTAssertEqual(try bottle.count("edit.4"), 1)
        XCTAssertEqual(try bottle.count("check.4"), 1)
        XCTAssertEqual(try bottle.count("quantity.4"), 1)
        let drop = try await bottle.drag(to: first)
        XCTAssertEqual(drop, .delivered)
        XCTAssertLessThan(try bottle.frame().y, try first.frame().y)
        XCTAssertEqual(try window.element("row.4").presentation().generation, generation)
        try window.element("quantity.4").expect(TextElementContract.text, "2")
        try await window.close()
    }

    func testOnAPhoneTheRowDragsAndItsButtonsStillWork() async throws {
        let window = try await open(width: 390)
        let bottle = try window.element("row.4")
        let first = try window.element("row.1")
        XCTAssertGreaterThan(try bottle.frame().width, 300)
        let drop = try await bottle.drag(to: first)
        XCTAssertEqual(drop, .delivered)
        XCTAssertLessThan(try bottle.frame().y, try first.frame().y)
        try bottle.element("check.4").send(.activate)
        try await window.flush()
        try bottle.element("check.4").expect(VisualElementContract.accessibilityValue, "Not packed")
        try bottle.element("plus.4").send(.activate)
        try await window.flush()
        try bottle.element("quantity.4").expect(TextElementContract.text, "2")
        try bottle.element("edit.4").send(.activate)
        try await window.flush()
        XCTAssertTrue(try bottle.element("draft.name").hasFocus())
        let duringEdit = try await bottle.drag(to: first)
        XCTAssertEqual(duringEdit, .refused)
        try window.element("cancel").send(.activate)
        try await window.flush()
        try window.element("sort").send(.choose("Heaviest"))
        try await window.flush()
        let whileSorted = try await bottle.drag(to: first)
        XCTAssertEqual(whileSorted, .refused)
        try await window.close()
    }

    func testAnEmptyTripAcceptsAnItemOnlyWithValidGrams() async throws {
        let window = try await open(width: 390)
        try window.element("trip.new").send(.activate)
        try await window.flush()
        try window.element("draft.name").send(.type("High pass"))
        try await window.flush()
        try window.element("save").send(.activate)
        try await window.flush()
        try window.element("trip.cover").expect(VisualElementContract.accessibilityLabel, "High pass")
        try window.element("item.new").send(.activate)
        try await window.flush()
        try window.element("draft.name").send(.type("Socks"))
        try await window.flush()
        let weight = try window.element("draft.grams")
        for bad in ["0", "-1", "3.5", "100000"] {
            try weight.send(.type(bad))
            try await window.flush()
            XCTAssertEqual(try window.count("draft.error"), 1)
        }
        try weight.send(.type("70"))
        try await window.flush()
        try window.element("draft.category").send(.choose("Clothing"))
        try await window.flush()
        try window.element("save").send(.activate)
        try await window.flush()
        try window.element("trip.progress").expect(TextElementContract.text, "0 of 1 items packed")
        try window.element("search").send(.type("clothing"))
        try await window.flush()
        XCTAssertEqual(try window.count("draft.error"), 0)
        try await window.close()
    }
}
