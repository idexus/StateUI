// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A `Text` written in a menu heads the section it starts: its words on a heading of its own, its look left out by
/// name, and who it is kept.
@MainActor
final class HeadingInAMenuTests: XCTestCase {
    func testATextInAMenuIsAHeadingOfItsWords() throws {
        let menu = Text("Row").contextMenu {
            Button("Copy") {}
            Text("Size").id("size")
        }.node
        let patch = Renders().render(menu)
        let heading = try XCTUnwrap(patch.subtree.first { $0.type == MenuHeadingContract.nodeType })

        XCTAssertEqual(heading.properties[TextElementContract.text.token], .string("Size"))
        XCTAssertEqual(heading.menuKey, .name("size"), "who it is, as any entry")
    }

    func testAHeadingsLookIsLeftOutByName() throws {
        let patch = Renders().render(Text("Row").contextMenu {
            Text("Size").font(.weight(.bold))
        }.node)
        let heading = try XCTUnwrap(patch.subtree.first { $0.type == MenuHeadingContract.nodeType })

        XCTAssertNil(heading.properties[FontElementContract.fontWeight.token], "its look is the page's")
        XCTAssertTrue(hasComplained(Text.leftOutOfAMenu(["fontWeight"])))
    }
}
