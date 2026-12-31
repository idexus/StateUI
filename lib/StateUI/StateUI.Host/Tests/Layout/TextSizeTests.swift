// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// The user's text size changed while the page stands: every view's words stand at another size, so each view
/// forgets what it and the layouts around it measured - every one told once.
/// Design: docs/design/host/layout.md#the-users-text-size
@MainActor
final class TextSizeTests: XCTestCase {
    func testATextSizeChangedHasEveryViewMeasuredAgain() throws {
        let shown = State(wrappedValue: true)
        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                Text("A").id("a")
                HStack {
                    Text("B").id("b")
                    if shown.wrappedValue { Button("C") {}.id("c") }
                }.id("row")
            }
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let views = try ["a", "b", "row", "c"].map {
            try XCTUnwrap(runtime.tree.root?.first(id: .named($0))?.native as? NoView)
        }
        let left = try XCTUnwrap(views.last)
        shown.wrappedValue = false
        runtime.pump.turn()
        let before = views.map(\.measuredAgain)

        runtime.tree.textSizeChanged()

        XCTAssertEqual(Array(views.map(\.measuredAgain).dropLast()), before.dropLast().map { $0 + 1 })
        XCTAssertEqual(left.measuredAgain, before.last, "a view that left is measured no more")
    }
}
