// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor
final class BindingRefusalTests: XCTestCase {
    func testEachRejectedEditReportsOnceAndLeavesTheConvertedValueStanding() async throws {
        let source = State(wrappedValue: "a")
        let name = source.projectedValue.convert { $0.uppercased() }
        let window = try await TestWindow(motionLaw: .none) {
            VStack {
                Text(name)
                TextField(name).accessibilityIdentifier("edit")
                Button("Change") { name.wrappedValue = "B" }.accessibilityIdentifier("write")
            }
        }
        XCTAssertTrue(window.complaints.isEmpty)
        try await window.element("edit").perform(.type("B"))
        try window.expectComplaint(.stateWriteRefused)
        try window.element("edit").expect(TextElementContract.text, "A")
        try await window.element("write").perform(.activate)
        XCTAssertEqual(source.wrappedValue, "a")
        XCTAssertEqual(name.wrappedValue, "A")
        XCTAssertEqual(window.complaints.map(\.code), [.stateWriteRefused, .stateWriteRefused])
        do {
            try await window.close()
            XCTFail("An unacknowledged refusal must reach close.")
        } catch let failure as TestFailure {
            XCTAssertEqual(failure.code, .unexpectedComplaint)
        }
    }

    func testAnAcceptedEditNeedsNoAcknowledgment() async throws {
        let source = State(wrappedValue: "a")
        let name = source.projectedValue.convert({ $0.uppercased() }, back: { $0.lowercased() })
        let window = try await TestWindow(motionLaw: .none) {
            TextField(name).accessibilityIdentifier("edit")
        }
        try await window.element("edit").perform(.type("B"))
        XCTAssertEqual(source.wrappedValue, "b")
        XCTAssertEqual(name.wrappedValue, "B")
        try await window.close()
    }
}
