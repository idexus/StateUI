// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A control standing content in place of its words and picture presents no picture of its own to its registration -
/// the same on every host; a menu's entry and a bar's item keep theirs.
/// Design: docs/design/host/tree.md#a-controls-content
@MainActor
final class ControlContentPictureTests: XCTestCase {
    private static let (icon, offIcon) = (IconElementContract.icon.token, ToggleElementContract.offIcon.token)

    /// The elements `patches` make, mounted under one stack, from their first patch.
    private func mounted(_ patches: [HostPatch]) -> [MountedElement] {
        let runtime = HostRuntime.still()
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged(patches)
        runtime.tree.apply(root, complete: true)
        return patches.map { runtime.tree.root!.first(id: $0.id)! }
    }

    private func control(_ name: String, _ type: NodeType, content: Bool) -> HostPatch {
        var patch = HostPatch(id: .named(name), type: type)
        patch.properties = [Self.icon: .string("test_dot.png"), Self.offIcon: .string("test_wide.png")]
        if content { patch.properties[.showsContent] = .bool(true) }
        return patch
    }

    /// A BUTTON OR A TOGGLE HOLDING CONTENT PRESENTS NO PICTURE, from its first patch; one holding none presents its
    /// own; an entry of a menu and an item of a bar keep theirs whatever they carry.
    func testAControlHoldingContentPresentsNoPicture() {
        let elements = mounted([
            control("button", .button, content: true), control("toggle", .toggle, content: true),
            control("plain", .button, content: false), control("plainToggle", .toggle, content: false),
            control("entry", .menuItem, content: true), control("item", .toolbarButton, content: true),
        ])
        XCTAssertNil(elements[0].presented(Self.icon), "a button holding content")
        XCTAssertNil(elements[1].presented(Self.icon), "a toggle holding content")
        XCTAssertNil(elements[1].presented(Self.offIcon), "nor its picture while off")
        XCTAssertEqual(elements[2].presented(Self.icon), .string("test_dot.png"), "a button holding none")
        XCTAssertEqual(elements[3].presented(Self.offIcon), .string("test_wide.png"), "a toggle holding none")
        XCTAssertEqual(elements[4].presented(Self.icon), .string("test_dot.png"), "a menu's entry")
        XCTAssertEqual(elements[5].presented(Self.icon), .string("test_dot.png"), "a bar's item")
    }
}
