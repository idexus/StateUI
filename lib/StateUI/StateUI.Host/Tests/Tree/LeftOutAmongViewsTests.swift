// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// What an element among views leaves out of what was written on it is said alike on every host: a toggle's pictures,
/// which only a menu's entry and a bar's item show.
@MainActor
final class LeftOutAmongViewsTests: XCTestCase {
    private func toggle(_ type: NodeType, _ properties: [PropertyKey: MemberValue]) -> HostPatch {
        var toggle = HostPatch(id: .named("ruler"), type: type)
        toggle.properties = [.text: .string("Ruler")].merging(properties) { _, said in said }
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged([toggle])
        return root
    }

    /// A toggle among views given a picture says it is left out, once; a menu's or a bar's setting given one shows it.
    func testAToggleAmongViewsSaysItsPictureIsLeftOut() {
        XCTAssertTrue(LeftOutAmongViews.givesAToggleAPicture(toggle(.toggle, [.icon: .string("ruler.png")])))
        XCTAssertTrue(LeftOutAmongViews.givesAToggleAPicture(toggle(.toggle, [.offIcon: .string("ruler.png")])))
        XCTAssertFalse(LeftOutAmongViews.givesAToggleAPicture(toggle(.toggle, [:])), "no picture, nothing said")
        XCTAssertFalse(LeftOutAmongViews.givesAToggleAPicture(toggle(.menuToggle, [.icon: .string("ruler.png")])))
        XCTAssertFalse(LeftOutAmongViews.givesAToggleAPicture(toggle(.toolbarToggle, [.icon: .string("ruler.png")])))

        let runtime = HostRuntime.still()
        runtime.tree.apply(toggle(.toggle, [.icon: .string("ruler.png")]), complete: true)
        XCTAssertTrue(hasComplained(LeftOutAmongViews.togglePicture), "said as the tree takes it")
    }
}
