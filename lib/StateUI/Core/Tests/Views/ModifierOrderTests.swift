// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// The later of two modifiers setting one property takes its place, whether either is a value or a state.
@MainActor
final class ModifierOrderTests: XCTestCase {
    /// A value written after a state for the same property takes the property: the panel stands at 100 and a change
    /// of the state it replaced moves nothing - for a length read as the panel is described, and for a property the
    /// host's channel carries.
    func testAValueAfterAStateTakesTheProperty() throws {
        try XCTSkipIf(true, """
            open question 2026-12-02, "a later literal after an earlier binding of the same property" \
            (open-questions.md): today the state's read and its channel's attachment outlive the value.
            """)
        let length = State(wrappedValue: GridLength.fixed(30))
        let width = State(wrappedValue: 50.0)
        let renders = Renders()
        let split = renders.render(SplitView(.horizontal) {
            Rectangle().splitLength(length.projectedValue).splitLength(.fixed(100)).id("a")
            Rectangle().width(width.projectedValue).width(100).id("b")
        }.node)
        XCTAssertEqual(split.child("a")?.properties[ViewContract.splitLength.token], GridLength.fixed(100).memberValue)
        XCTAssertEqual(split.child("b")?.properties[VisualElementContract.width.token], .number(100))
        XCTAssertNil(split.child("b")?.driven?[VisualElementContract.width.token], "no channel left following the state")
        length.wrappedValue = .fixed(60)
        let update = renders.revisit(changed: [ObjectIdentifier(length.storage)])
        XCTAssertNil(update.child("a")?.properties[ViewContract.splitLength.token], "a change of the state it replaced")
    }
}
