// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor final class VariantTests: XCTestCase {
    func testOnlyTheSelectedVariantAcceptsAnActionFromTheFirstPass() async throws {
        let config = TestConfiguration(layout: TestLayout(size: Size(width: 159, height: 70)))
        let window = try await TestWindow(configuration: config, motionLaw: .none) {
            Layout([0, 1]) { index in
                Button("Choice") {}.accessibilityIdentifier("choice.\(index)")
            } placements: { context in
                let selected = context.bounds.width >= 160 ? 1 : 0
                return [0, 1].map { index in
                    index == selected ? Placement(context.bounds) : .measureOnly
                }
            }
        }
        for (i, width) in [159, 160, 161, 159].enumerated() {
            if i > 0 { try await window.resize(to: Size(width: Double(width), height: 70)) }
            let selected = width >= 160 ? 1 : 0
            let active = "choice.\(selected)", inactive = "choice.\(1 - selected)"
            XCTAssertEqual(try window.count(active, activeOnly: true), 1)
            XCTAssertEqual(try window.count(inactive, activeOnly: true), 0)
            XCTAssertThrowsError(try window.element(inactive).send(.activate))
        }
        try await window.close()
    }
}
