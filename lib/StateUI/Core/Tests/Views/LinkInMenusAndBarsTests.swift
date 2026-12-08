// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A `Link` written in a menu, on a bar, in a bar's group and among a panel's tools: the context's command for it,
/// opening its address when chosen.
@MainActor
final class LinkInMenusAndBarsTests: XCTestCase {
    private let clicked = ClickElementContract.clicked.token

    /// The addresses the system was asked to open since the last asking.
    private func launched() -> [String] {
        drainedActs().filter { $0.act == ApplicationContract.launchAddress.token }.compactMap { $0.arguments.first?.string }
    }

    /// In a menu a link is the menu's command saying its words: choosing it asks the system to open its address once,
    /// and its own handler hears the click after.
    func testALinkInAMenuOpensItsAddressBeforeItsHandler() throws {
        var heard: [[String]] = []
        let renders = Renders()
        let patch = renders.render(Text("Row").contextMenu {
            Link("Swift", address: "https://www.swift.org").onClicked { heard.append(self.launched()) }.id("swift")
        }.node)
        let entry = try XCTUnwrap(patch.subtree.first { $0.id == .named("swift") })
        XCTAssertEqual(entry.type, MenuItemContract.nodeType)
        XCTAssertEqual(entry.properties[.text], .string("Swift"))
        XCTAssertNil(entry.properties[LinkContract.address.token], "the address is the command's, no member of the entry")

        _ = launched()
        XCTAssertTrue(renders.fire(entry.events?[clicked] ?? -1))
        XCTAssertEqual(heard, [["https://www.swift.org"]], "asked once, before the link's handler ran")
        XCTAssertEqual(launched(), [])
    }

    /// An address from a state is the one the state holds when the link is chosen, not when the menu was described.
    func testALinkOpensTheAddressItsStateHoldsWhenChosen() throws {
        let address = State(wrappedValue: "https://www.swift.org")
        let renders = Renders()
        let patch = renders.render(Text("Row").contextMenu {
            Link("Swift", address: address.projectedValue).id("swift")
        }.node)
        let entry = try XCTUnwrap(patch.subtree.first { $0.id == .named("swift") })
        XCTAssertNil(entry.driven?.attachments[LinkContract.address.token], "no state handed on")

        address.wrappedValue = "https://www.swift.org/blog"
        _ = launched()
        XCTAssertTrue(renders.fire(entry.events?[clicked] ?? -1))
        XCTAssertEqual(launched(), ["https://www.swift.org/blog"])
    }

    /// On a bar, standing alone or in a group, a link is the bar's action saying its words, and opens its address.
    func testALinkOnABarIsTheBarsActionOpeningItsAddress() throws {
        let renders = Renders()
        let patch = renders.render(VStack {
            Text("Page").toolbar(.top) {
                Link("Swift", address: "https://www.swift.org").id("alone")
                ToolbarGroup { Link("Blog", address: "https://www.swift.org/blog").id("grouped") }
            }
        }.node)
        _ = launched()
        for (id, address) in [("alone", "https://www.swift.org"), ("grouped", "https://www.swift.org/blog")] {
            let item = try XCTUnwrap(patch.subtree.first { $0.id == .named(id) }, id)
            XCTAssertEqual(item.type, ToolbarButtonContract.nodeType, id)
            XCTAssertTrue(renders.fire(item.events?[clicked] ?? -1), id)
            XCTAssertEqual(launched(), [address], id)
        }
    }

    /// A link disabled by a state is disabled there too, read as it is described; one not shown, or with no words,
    /// stands in no menu - as a button does.
    func testALinkFaresInAMenuAsAButtonDoes() throws {
        let enabled = State(wrappedValue: false)
        let words = State(wrappedValue: "")
        let renders = Renders()
        let patch = renders.render(Text("Row").contextMenu {
            Link("Swift", address: "https://www.swift.org").isEnabled(enabled.projectedValue).id("swift")
            Link("Hidden", address: "https://www.swift.org").isVisible(false).id("hidden")
            Link(words.projectedValue, address: "https://www.swift.org").id("wordless")
        }.node)
        let swift = try XCTUnwrap(patch.subtree.first { $0.id == .named("swift") })
        XCTAssertEqual(swift.properties[.isEnabled], .bool(false))
        XCTAssertNil(swift.driven?.attachments[.isEnabled], "no state handed on")
        XCTAssertNil(patch.subtree.first { $0.id == .named("hidden") }, "a link not shown stands in no menu")
        XCTAssertEqual(patch.subtree.first { $0.id == .named("wordless") }?.properties[.text], .string(""),
                       "words from a state are read as the entry is described")
    }

    /// Among a panel's tools a link stands in the header as written, and its group's `…` holds it as a command
    /// opening its address; what names the tool stays the tool's.
    func testAPanelsLinkStandsInItsMenu() throws {
        let layout = State(SplitLayoutFixture.documents(.group([.document(1)])))
        let renders = Renders()
        let patch = renders.render(ZStack {
            SplitWorkspace(layout.projectedValue) { tab in SplitTab("\(tab.item)") { Text("\(tab.item)") } }
                .panelToolbar { _ in Link("Help", address: "https://www.swift.org/documentation").id("help") }
        }.node)
        let holder = try XCTUnwrap(patch.children.first { $0.type == SplitWorkspaceContract.nodeType })
        let value = try XCTUnwrap(holder.properties[.arrangement])
        guard case .group(let group)? = SplitWorkspaceArrangement(memberValue: value)?.root else {
            return XCTFail("the workspace stands as one group")
        }
        let tools = try XCTUnwrap(holder.subtree.first { $0.id == group.tools })
        XCTAssertEqual(tools.children.map(\.type), [LinkContract.nodeType], "the header holds the link as written")
        let menu = try XCTUnwrap(holder.subtree.first { $0.id == group.menu })
        let entry = try XCTUnwrap(menu.subtree.first {
            $0.type == MenuItemContract.nodeType && $0.properties[.text] == .string("Help")
        })
        XCTAssertNotEqual(entry.id, .named("help"), "the tool's id stays the tool's")
        _ = launched()
        XCTAssertTrue(renders.fire(entry.events?[clicked] ?? -1))
        XCTAssertEqual(launched(), ["https://www.swift.org/documentation"])
    }

    /// A link whose address its command could not read stands in no menu, said by name: a command opening nothing
    /// is no link.
    func testAnAddressTheCommandCannotReadKeepsItOut() {
        let address = State(wrappedValue: "https://www.swift.org")
        var link = Link("Swift", address: address.projectedValue).node
        XCTAssertNotNil(MenuItem(mirroring: link), "an address from a state it reads stands")
        link.driven[LinkContract.address.token]?.current = nil
        XCTAssertNil(MenuItem(mirroring: link))
        XCTAssertEqual(Link.entry(of: link, on: Node(contract: MenuItemContract.self)).refusing, ["address"])
    }
}
