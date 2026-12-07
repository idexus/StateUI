// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A link the user chose opens its address on every host alike, through the toolkit's acts; a click of anything
/// else opens nothing.
@MainActor
final class LinkOpeningTests: XCTestCase {
    /// A toolkit recording the addresses it opened.
    private final class Opening: RuntimeToolkit {
        var opened: [String] = []
        func presentRendered(touchedChrome: Bool) {}
        func presentFrame(movedChrome: Bool) {}
        func perform(_ call: HostActCall) {}
        func open(link address: String) { opened.append(address) }
        func turn(_ toggle: MountedElement) {}
        func focus(_ element: MountedElement) {}
    }

    func testAChosenLinkOpensItsAddress() throws {
        let (runtime, toolkit) = (HostRuntime.still(), Opening())
        runtime.toolkit = toolkit
        var root = HostPatch(id: .named("root"), type: .stack)
        var link = HostPatch(id: .named("link"), type: .link)
        link.properties = [.address: .string("https://www.swift.org"), .text: .string("Swift")]
        var button = HostPatch(id: .named("button"), type: .button)
        button.properties = [.text: .string("Swift")]
        root.children = .arranged([link, button])
        runtime.tree.apply(root, complete: true)

        try XCTUnwrap(runtime.tree.root?.first(id: .named("link"))).send(.clicked, [], in: runtime)
        try XCTUnwrap(runtime.tree.root?.first(id: .named("button"))).send(.clicked, [], in: runtime)

        XCTAssertEqual(toolkit.opened, ["https://www.swift.org"], "the link's address, and nothing for the button")
    }
}
