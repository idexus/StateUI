// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// How every host walks a menu's headings: a heading starts a section of its own, parted from the entries before it
/// by a line, and a heading over nothing stands as nothing - the walk's last word, after the menus of a path compose.
@MainActor
final class MenuHeadingTests: XCTestCase {
    func testOnlyNonemptySectionsHaveASeparatorBetweenThem() throws {
        XCTAssertEqual(try Self.said([.line, .line, .item("A"), .line, .line, .item("B"), .line]), "A;-;B")
        XCTAssertEqual(try Self.said([.line, .picker([]), .line]), "")
    }

    /// A heading after entries starts a section: a line before it, one where a line is written there already, none
    /// at the menu's start; the entries after it are its own.
    func testAHeadingStartsASectionOfItsOwn() throws {
        XCTAssertEqual(try Self.said([.item("Copy"), .heading("Size"), .picker(["S", "M"])]), "Copy;-;#Size;{S;M}")
        XCTAssertEqual(try Self.said([.item("Copy"), .line, .heading("Size"), .item("Fit")]), "Copy;-;#Size;Fit")
        XCTAssertEqual(try Self.said([.heading("Size"), .item("Fit")]), "#Size;Fit")
    }

    /// A heading over nothing - at the menu's end, over a line or over another heading - stands as nothing.
    func testAHeadingOverNothingStandsAsNothing() throws {
        XCTAssertEqual(try Self.said([.item("Copy"), .heading("Size")]), "Copy")
        XCTAssertEqual(try Self.said([.item("Copy"), .heading("Size"), .line, .item("Fit")]), "Copy;-;Fit")
        XCTAssertEqual(try Self.said([.heading("One"), .heading("Two"), .item("Fit")]), "#Two;Fit")
        XCTAssertEqual(try Self.said([.item("Copy"), .heading("Size"), .picker([])]), "Copy", "a picker of no options")
    }

    /// A heading of a window's menu whose entries all stand in the place of those of their ids further out heads
    /// nothing there, and stands as nothing.
    func testAHeadingLeftOverNothingByTheMenusOfAPathStandsAsNothing() throws {
        let outer = Menu("File") { Button("Close") {}.id("close") }.joins(.file)
        let inner = Menu("File") {
            Text("Window")
            Button("Close") {}.id("close")
        }.joins(.file)
        func bar(_ menu: Menu) -> Node {
            Node(contract: MenuBarContract.self, children: [Menu.entry(of: menu.node).made])
        }
        let page = Node(contract: PageContract.self, id: "page", children: [Text("Page").node, bar(inner)])
        let stack = Node(contract: NavigationStackContract.self, id: "stack", children: [page, bar(outer)])
        let window = Node(contract: WindowContract.self, id: "window", children: [stack])
        let rendered = Differ().reconcile(nil, with: window)
        let runtime = HostRuntime.still()
        runtime.tree.apply(rendered.patch, complete: true)
        let file = try XCTUnwrap(runtime.tree.root?.first(id: .named("page"))?.chromeMenus.menus.first)

        XCTAssertEqual(Self.said(file.entries), "Close", "the heading's one entry stands further out")
        withExtendedLifetime(rendered.node) {}
    }

    /// A toolkit whose menus head no section says so, in the host layer's words, once a process.
    func testAToolkitHeadingNoSectionSaysSo() {
        MenuEntry.headingsLeftOut(on: "Android")
        MenuEntry.headingsLeftOut(on: "Android")
        XCTAssertTrue(hasComplained(
            "Android's menus head no section: a menu's heading stands as the line parting its section, its words left out"))
    }

    // MARK: - A menu

    /// An entry written into a context menu.
    private enum Written {
        case item(String), heading(String), line, picker([String])
    }

    /// The context menu of `written`, as the walk gives it.
    private static func said(_ written: [Written]) throws -> String {
        var children: [HostPatch] = []
        for (index, each) in written.enumerated() {
            var patch: HostPatch
            switch each {
            case .item(let words):
                patch = HostPatch(id: .named("e\(index)"), type: .menuItem)
                patch.properties = [.text: .string(words)]
            case .heading(let words):
                patch = HostPatch(id: .named("e\(index)"), type: .menuHeading)
                patch.properties = [.text: .string(words)]
            case .line:
                patch = HostPatch(id: .named("e\(index)"), type: .menuSeparator)
            case .picker(let options):
                patch = HostPatch(id: .named("e\(index)"), type: .menuPicker)
                patch.properties = [.options: .strings(options), .selectedIndex: (-1).memberValue]
            }
            children.append(patch)
        }
        var menu = HostPatch(id: .named("menu"), type: .contextMenu)
        menu.children = .arranged(children)
        var root = HostPatch(id: .named("root"), type: .text)
        root.children = .arranged([menu])
        let runtime = HostRuntime.still()
        runtime.tree.apply(root, complete: true)
        kept.append(runtime)
        return said(MenuEntry.entries(of: try XCTUnwrap(runtime.tree.root?.first(id: .named("menu")))))
    }

    /// Entries as the tests write them: "#" before a heading, a picker's rows in braces, "-" a line.
    private static func said(_ entries: [MenuEntry]) -> String {
        entries.map { entry in
            switch entry.kind {
            case .separator: "-"
            case .heading: "#" + entry.title
            case .choices: "{" + entry.entries.map(\.title).joined(separator: ";") + "}"
            case .item, .submenu, .option: entry.title
            }
        }.joined(separator: ";")
    }

    private static var kept: [HostRuntime] = []
}
