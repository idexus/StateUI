// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor
final class AlignmentBindingTests: XCTestCase {
    func testOverloadedSourcesFollowLaterWritesOnBothAxes() async throws {
        let side = State(wrappedValue: HorizontalAlignment.center)
        let height = State(wrappedValue: VerticalAlignment.center)
        func horizontal(_ fallback: Int = 0) -> HorizontalAlignment { .end }
        func horizontal() -> Binding<HorizontalAlignment> { side.projectedValue }
        func vertical(_ fallback: Int = 0) -> VerticalAlignment { .bottom }
        func vertical() -> Binding<VerticalAlignment> { height.projectedValue }

        let window = try await TestWindow(motionLaw: .none) {
            VStack {
                Text("One").alignment(horizontal: horizontal()).accessibilityIdentifier("single")
                Text("Both").alignment(horizontal: horizontal(), vertical: vertical()).accessibilityIdentifier("pair")
                Text("Mixed").alignment(horizontal: horizontal(), vertical: .top).accessibilityIdentifier("mixed")
            }
        }
        let pair = try window.element("pair")
        for (x, y) in [(HorizontalAlignment.start, VerticalAlignment.top), (.end, .center)] {
            side.wrappedValue = x
            height.wrappedValue = y
            try await window.flush()
            for id in ["single", "pair", "mixed"] {
                XCTAssertEqual(try window.element(id).value(ViewContract.horizontalAlignment), x, id)
            }
            XCTAssertEqual(try pair.value(ViewContract.verticalAlignment), y)
            XCTAssertEqual(try window.element("mixed").value(ViewContract.verticalAlignment), .top)
        }
        try await window.close()
    }
}
