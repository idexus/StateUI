// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// What a list's rows captured lives as long as the list stands.
@MainActor
final class ListContentOwnershipTests: XCTestCase {
    private final class Lifetime {}

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// A list that left the tree lets go of its content: nothing of the tree keeps what its rows captured.
    func testAListThatLeftLetsItsContentGo() {
        let renders = Renders()
        weak var released: Lifetime?

        func list() -> Node {
            let lifetime = Lifetime()
            released = lifetime
            return ItemsView([1]) { _ in
                _ = lifetime
                return Text("One")
            }.node
        }

        _ = renders.render(stack([list()], id: "root"))
        XCTAssertNotNil(released, "the standing list holds what its rows captured")
        _ = renders.render(stack([], id: "root"))
        XCTAssertNil(released, "the content went with the list")
    }
}
