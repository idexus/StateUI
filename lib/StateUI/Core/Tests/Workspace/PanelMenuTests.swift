// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A panel's `…` reads in sections - its tabs where its twin lists them, its tools, the split, opening apart and
/// moving, closing - a line between two of them and nowhere else; every entry the library writes shows its picture.
@MainActor
final class PanelMenuTests: XCTestCase {
    private typealias F = SplitLayoutFixture

    /// Each group's menu and its twin as the tree describes them, `layout` standing with a tool `Save` in each tool
    /// panel and an address for every selection.
    private func menus(_ layout: F.Layout) throws -> [(group: SplitWorkspaceGroup, plain: HostPatch?, twin: HostPatch?)] {
        let state = State(layout)
        let patch = Renders().render(ZStack {
            SplitWorkspace(state.projectedValue) { tab in SplitTab("\(tab.item)") { Text("\(tab.item)") } }
                .panelToolbar { group in
                    if group.domain == .tool { Button("Save") {}.icon(.platform(.save)).shows(.iconOnly) }
                }
                .externalAddress { _ in "studio://note" }
        }.node)
        let holder = try XCTUnwrap(patch.children.first { $0.type == SplitWorkspaceContract.nodeType })
        let arrangement = try XCTUnwrap(holder.properties[.arrangement].flatMap(SplitWorkspaceArrangement.init(memberValue:)))
        var groups: [SplitWorkspaceGroup] = []
        func walk(_ node: SplitWorkspaceNode) {
            switch node {
            case .group(let group): groups.append(group)
            case .branch(let branch): branch.children.forEach { walk($0.content) }
            }
        }
        walk(arrangement.root)
        return groups.map { group in
            (group, holder.subtree.first { $0.id == group.menu }, group.menuWithTabs.flatMap { id in holder.subtree.first { $0.id == id } })
        }
    }

    /// The entries of `menu`, a button holding them.
    private func entries(_ menu: HostPatch?) -> [HostPatch] {
        Array(menu.flatMap { Array($0.children).first { $0.type == ButtonMenuContract.nodeType } }?.children ?? .unchanged)
    }

    /// A menu's entries as they read: a line `—`, a submenu its words and `▸`, any other entry its words.
    private func read(_ menu: HostPatch?) -> [String] {
        entries(menu).compactMap { entry in
            switch entry.type {
            case MenuSeparatorContract.nodeType: return "—"
            case MenuContract.nodeType: return (entry.properties[.text]?.string ?? "") + " ▸"
            case MenuItemContract.nodeType, MenuToggleContract.nodeType: return entry.properties[.text]?.string
            default: return nil
            }
        }
    }

    /// A line stands only between two sections: never first, never last, never beside another.
    private func assertLinesStandBetweenSections(_ entries: [String], _ named: String, line: UInt = #line) {
        XCTAssertNotEqual(entries.first, "—", "\(named): a line first", line: line)
        XCTAssertNotEqual(entries.last, "—", "\(named): a line last", line: line)
        XCTAssertFalse(zip(entries, entries.dropFirst()).contains { $0 == "—" && $1 == "—" }, "\(named): two lines", line: line)
    }

    /// Each group's menu reads in its sections - a panel with tools and other panels to move to, one with no tools
    /// and none to move to, one of one tab - and its twin lists its tabs first, a line after them.
    func testAPanelsMenuReadsInSections() throws {
        let words = LibraryWords.inSystemLanguage.workspace
        let read = try menus(F.studio()).map { ($0.group.tabIDs.count, self.read($0.plain), self.read($0.twin)) }
        let closing = ["—", words.closeTab, words.closePanel]
        let split = [words.splitRight, words.splitDown, "—"]
        let documents = split + [words.openSeparately, words.openPanelSeparately] + closing
        let bottom = ["Save", "—"] + split + [words.openSeparately, words.openPanelSeparately, words.moveTabTo + " ▸",
                                             words.movePanelTo + " ▸"] + closing
        let side = ["Save", "—"] + split + [words.openSeparately, words.moveTabTo + " ▸", words.movePanelTo + " ▸"] + closing
        XCTAssertEqual(read.map(\.1), [documents, bottom, side], "the plain menus")
        for (count, plain, twin) in read {
            XCTAssertEqual(twin.count, plain.count + count + 1, "the twin: the tabs, a line, the plain menu")
            XCTAssertEqual(Array(twin.dropFirst(count)), ["—"] + plain)
        }
    }

    /// A line stands between sections and nowhere else in every menu: a panel with no tab, a workspace of one panel.
    func testALineStandsOnlyBetweenSections() throws {
        var layout = F.studio()
        let side = layout.groups(in: layout.regions[2])[0]
        try layout.close(.tab(try XCTUnwrap(layout.selected(in: side))))
        let words = LibraryWords.inSystemLanguage.workspace
        for (group, plain, twin) in try menus(layout) + menus(F.documents(.group([.document(1)]))) {
            assertLinesStandBetweenSections(read(plain), "the menu of \(group.node.rawValue)")
            assertLinesStandBetweenSections(read(twin), "the twin of \(group.node.rawValue)")
            if group.node == side { XCTAssertEqual(read(plain), ["Save", "—", words.splitRight, words.splitDown], "an empty panel") }
        }
    }

    /// Every entry the library writes shows the picture of what it does.
    func testEveryStandardEntryShowsItsPicture() throws {
        let words = LibraryWords.inSystemLanguage.workspace
        let pictures: [String: PlatformIcon] = [
            words.splitRight: .splitRight, words.splitDown: .splitDown, words.openSeparately: .newWindow,
            words.openPanelSeparately: .newWindow, words.moveTabTo: .move, words.movePanelTo: .move,
            words.closeTab: .close, words.closePanel: .close,
        ]
        var seen: Set<String> = []
        for (_, plain, _) in try menus(F.studio()) {
            for entry in entries(plain) {
                guard let said = entry.properties[.text]?.string, let picture = pictures[said] else { continue }
                seen.insert(said)
                XCTAssertEqual(entry.properties[.icon], ImageSource.platform(picture).memberValue, said)
            }
        }
        XCTAssertEqual(seen, Set(pictures.keys), "every standard entry met")
    }
}
