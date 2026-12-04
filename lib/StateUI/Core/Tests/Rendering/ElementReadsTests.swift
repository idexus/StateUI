// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Handing a state over never makes a body its reader: a member whose value the library translates to the host's
// shape reads it as the differ describes its element.

import XCTest

@_spi(Host) @testable import StateUI

private final class Builds {
    var count = 0
}

/// A view handing a state to one member, counting its builds and reading nothing itself.
private struct Handing: View {
    let builds: Builds
    let member: () -> AnyView

    var body: some View {
        builds.count += 1
        return member()
    }
}

/// A stack standing as the page, counting the builds of the view whose body it is.
private struct Stack: View {
    let builds: Builds
    let path: Binding<[Int]>

    var body: some View {
        builds.count += 1
        return NavigationStack(path) { Text("root") } destination: { Text("page \($0)") }
    }
}

/// A tab view standing as the page, counting the builds of the view whose body it is.
private struct Tabs: View {
    let builds: Builds
    let tab: Binding<Int>

    var body: some View {
        builds.count += 1
        return TabView([1, 2, 3]) { Text("\($0)") }.selection(tab)
    }
}

/// A sidebar view standing as the page, the same way.
private struct Split: View {
    let builds: Builds
    let shows: Binding<Bool>

    var body: some View {
        builds.count += 1
        return SidebarView { Text("s") } detail: { Text("d") }.showsSidebar(shows)
    }
}

@MainActor
final class ElementReadsTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// The body that hands `$x` to the member is built once; a write describes the element alone again, which
    /// `check` reads in the patch it sends.
    private func assertTheParentStands(
        _ name: String, root: (Builds) -> some View, write: () -> Void, check: (HostPatch) -> Void
    ) {
        let builds = Builds()
        let renders = Renders()
        // At a page's root, as a window shows a view.
        renders.render(Node.page(root(builds)))
        XCTAssertEqual(builds.count, 1, name)

        write()
        let patch = renders.revisit(changed: Renderer.shared.pendingChanges)

        XCTAssertEqual(builds.count, 1, "\(name): handing a state over makes no reader")
        check(patch)
    }

    /// The same, the element carrying its new value.
    private func assertTheElementReads(
        _ name: String, type: NodeType, prop: PropertyKey, becomes value: MemberValue,
        root: (Builds) -> some View, write: () -> Void
    ) {
        assertTheParentStands(name, root: root, write: write) { patch in
            XCTAssertEqual(patch.subtree.first { $0.type == type }?.properties[prop], value,
                           "\(name): the element read the new value")
        }
    }

    func testAPickerReadsItsSelection() {
        let size = State(wrappedValue: "M")
        assertTheElementReads("Picker", type: "Picker", prop: "selectedIndex", becomes: .number(2),
                              root: { Handing(builds: $0) {
                                  AnyView(Picker(["S", "M", "L"], selection: size.projectedValue))
                              } },
                              write: { size.wrappedValue = "L" })
    }

    func testATabViewReadsItsTab() {
        let tab = State(wrappedValue: 1)
        assertTheElementReads("TabView", type: "TabView", prop: "selectedTab", becomes: .number(2),
                              root: { Tabs(builds: $0, tab: tab.projectedValue) },
                              write: { tab.wrappedValue = 3 })
    }

    func testASidebarViewReadsItsSidebar() {
        let shows = State(wrappedValue: true)
        assertTheElementReads("SidebarView", type: "SidebarView", prop: "showsSidebar", becomes: .bool(false),
                              root: { Split(builds: $0, shows: shows.projectedValue) },
                              write: { shows.wrappedValue = false })
    }

    func testAListReadsItsSelection() throws {
        let selected = State<Int?>(wrappedValue: 1)
        let builds = Builds()
        let renders = Renders()
        let first = renders.render(Node.page(Handing(builds: builds) {
            AnyView(ItemsView(0..<3) { Text("\($0)") }.selection(selected.projectedValue))
        }))
        let list = try XCTUnwrap(first.subtree.first { $0.type == .itemsView })
        let entries = try XCTUnwrap(list.properties[.items].flatMap(ItemsEntries.init(memberValue:)))
        let target = try XCTUnwrap(entries.sections.first?.items.dropFirst(2).first)
        XCTAssertEqual(builds.count, 1)

        selected.wrappedValue = 2
        let patch = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(builds.count, 1, "handing the selection over makes no parent reader")
        XCTAssertEqual(patch.subtree.first { $0.type == .itemsView }?.properties[.selectedItems], .strings([target]))
    }

    func testAMenuToggleReadsItsState() {
        let on = State(wrappedValue: false)
        assertTheElementReads("MenuToggle", type: "MenuToggle", prop: "isOn", becomes: .bool(true),
                              root: { Handing(builds: $0) {
                                  AnyView(Text("page").contextMenu { MenuToggle("Ruler", isOn: on.projectedValue) })
                              } },
                              write: { on.wrappedValue = true })
    }

    func testAToolbarToggleReadsItsState() {
        let on = State(wrappedValue: false)
        assertTheElementReads("ToolbarToggle", type: "ToolbarToggle", prop: "isOn", becomes: .bool(true),
                              root: { Handing(builds: $0) {
                                  AnyView(Text("page").toolbar { ToolbarToggle("Inspector", isOn: on.projectedValue) })
                              } },
                              write: { on.wrappedValue = true })
    }

    func testATextOnABarReadsItsWords() {
        let caption = State(wrappedValue: "Draft")
        assertTheElementReads("Text on a bar", type: "ToolbarLabel", prop: TextElementContract.text.token, becomes: .string("Saved"),
                              root: { Handing(builds: $0) {
                                  AnyView(Text("page").toolbar(.bottom) { Text(caption.projectedValue).id("caption") })
                              } },
                              write: { caption.wrappedValue = "Saved" })
    }

    func testARunReadsItsWords() {
        let second = State(wrappedValue: "x")
        assertTheParentStands("TextSpan", root: { Handing(builds: $0) {
                                  AnyView(Text().spans { TextSpan("let "); TextSpan(second.projectedValue) })
                              } },
                              write: { second.wrappedValue = "y" }) { patch in
            XCTAssertEqual(patch.subtree.filter { $0.type == TextSpanContract.nodeType }
                .map { $0.properties[TextElementContract.text.token] }, [.string("y")], "TextSpan: the run read the new words")
        }
    }

    func testAStackReadsItsPath() {
        let path = State(wrappedValue: [Int]())
        assertTheParentStands("NavigationStack", root: { Stack(builds: $0, path: path.projectedValue) },
                              write: { path.wrappedValue = [1] }) { patch in
            XCTAssertEqual(patch.subtree.first { $0.type == "NavigationStack" }?.children.count, 2,
                           "NavigationStack: the stack made the page the path names")
        }
    }

    func testASheetReadsWhetherItShows() {
        let shown = State(wrappedValue: false)
        assertTheElementReads("sheet", type: "Sheet", prop: "isPresented", becomes: .bool(true),
                              root: { Handing(builds: $0) {
                                  AnyView(Text("page").sheet(isPresented: shown.projectedValue) { Text("Sheet") })
                              } },
                              write: { shown.wrappedValue = true })
    }

    func testASheetForAValueReadsIt() {
        let note = State<String?>(wrappedValue: nil)
        assertTheElementReads("sheet(item:)", type: "Sheet", prop: "isPresented", becomes: .bool(true),
                              root: { Handing(builds: $0) {
                                  AnyView(Text("page").sheet(item: note.projectedValue) { Text($0) })
                              } },
                              write: { note.wrappedValue = "Inbox" })
    }

    func testAPopoverForAValueReadsIt() {
        let topic = State<String?>(wrappedValue: nil)
        assertTheElementReads("popover(item:)", type: "Popover", prop: "isPresented", becomes: .bool(true),
                              root: { Handing(builds: $0) {
                                  AnyView(Button("Why?").popover(item: topic.projectedValue) { Text($0) })
                              } },
                              write: { topic.wrappedValue = "Sync" })
    }

    /// An element of the application's own reads a state through its member, `setValue(_:whenDescribed:)`.
    func testAnElementReadsAStateThroughItsMember() {
        let place = State(wrappedValue: 0)
        assertTheElementReads("setValue(_:whenDescribed:)", type: "Picker", prop: "selectedIndex", becomes: .number(1),
                              root: { Handing(builds: $0) {
                                  AnyView(node: Node(contract: PickerContract.self)).setValue(
                                      PickerContract.selectedIndex, whenDescribed: { place.wrappedValue })
                              } },
                              write: { place.wrappedValue = 1 })
    }
}
