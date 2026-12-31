// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor final class ActiveTargetTests: XCTestCase {
    func testOnlyTheTopSheetCanAct() async throws {
        let open = State(wrappedValue: true)
        var saves = 0
        let window = try await TestWindow(motionLaw: .none) {
            Button("Save") { saves += 1 }.accessibilityIdentifier("save")
                .sheet(isPresented: open.projectedValue) {
                    Button("Back") { open.wrappedValue = false }.accessibilityIdentifier("back")
                }
        }
        let save = try window.element("save")
        XCTAssertFalse(try save.presentation().takesInput)
        XCTAssertThrowsError(try save.send(.activate)) {
            XCTAssertEqual(($0 as? TestFailure)?.code, .inactive)
        }
        try await window.flush()
        XCTAssertEqual(saves, 0)
        try await window.element("back").perform(.activate)
        try await save.perform(.activate)
        XCTAssertEqual(saves, 1)
        try await window.close()
    }

    func testHidingOrIgnoringABranchCancelsContact() async throws {
        let visible = State(wrappedValue: true)
        let ignores = State(wrappedValue: false)
        var clicks = 0
        let window = try await TestWindow(motionLaw: .none) {
            VStack {
                Button("Save") { clicks += 1 }.accessibilityIdentifier("save")
            }.isVisible(visible.projectedValue).ignoresInput(ignores.projectedValue)
        }
        let button = try window.element("save")
        for hide in [true, false] {
            try await button.perform(.pressDown(at: .zero))
            visible.wrappedValue = !hide
            ignores.wrappedValue = !hide
            try await window.flush()
            XCTAssertFalse(try button.presentation().takesInput)
            XCTAssertThrowsError(try button.send(.activate))
            visible.wrappedValue = true
            ignores.wrappedValue = false
            try await window.flush()
            try? await button.perform(.lift)
            XCTAssertEqual(clicks, 0)
        }
        try await button.perform(.activate)
        XCTAssertEqual(clicks, 1)
        try await window.close()
    }
}
