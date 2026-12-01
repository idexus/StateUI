// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@_spi(Host) @testable import StateUI
import XCTest

/// A bookmark carries what a tab or panels hold to another window by the application's keys; the window opening it
/// gives fresh openings, and one that does not resolve opens nothing.
@MainActor
final class SplitBookmarkTests: XCTestCase {
    private typealias F = SplitLayoutFixture

    /// A document's resource is its number; a tool has none.
    private func resource(_ item: F.Item) -> Int? {
        if case .document(let number) = item { number } else { nil }
    }

    /// The item a resource names: a document of a positive number, a tool of a negative one, nothing of zero.
    private func item(_ number: Int) -> F.Item? {
        number > 0 ? .document(number) : number < 0 ? .tool(-number) : nil
    }

    private func decoded(_ json: String) throws -> SplitBookmark<Int> {
        try JSONDecoder().decode(SplitBookmark<Int>.self, from: Data(json.utf8))
    }

    func testABookmarkCarriesAPanelsOrderAndSelectionAndATabAlone() throws {
        var layout = F.studio()
        let docs = layout.groups(in: layout.regions[0])[0]
        let second = layout.tabIDs(in: docs)[1]
        try layout.select(second)

        let panel = try XCTUnwrap(layout.selection(of: .node(docs))?.bookmark(mapping: resource))
        XCTAssertEqual(panel.resources, [1, 2])
        XCTAssertEqual(panel.selectedResources, [2])
        XCTAssertNil(panel.singleResource, "a panel of two is no single resource")
        let tab = try XCTUnwrap(layout.selection(of: .tab(second))?.bookmark(mapping: resource))
        XCTAssertEqual(tab, SplitBookmark(single: 2))
        XCTAssertEqual(tab.singleResource, 2)

        let bottom = layout.groups(in: layout.regions[1])[0]
        XCTAssertNil(layout.selection(of: .node(bottom))?.bookmark(mapping: resource),
                     "a panel holding a tab given no resource has no bookmark")
        let empty = try layout.split(docs, toward: .end)
        XCTAssertNil(layout.selection(of: .node(empty))?.bookmark(mapping: resource), "an empty panel has none")
    }

    func testADocumentBesideAnEmptyPanelKeepsTheEmptyPanelAndItsSlots() throws {
        var source = F.documents(.group([.document(17)]))
        let docs = source.groups(in: source.regions[0])[0]
        let empty = try source.split(docs, toward: .end)
        let branch = try XCTUnwrap(source.parent(of: docs))
        source.sizes[empty]?.adjusted = .proportional(3)

        let mark = try XCTUnwrap(source.selection(of: .node(branch))?.bookmark(mapping: resource))
        XCTAssertNil(mark.singleResource, "the empty panel is part of what it names")
        XCTAssertEqual(mark.resources, [17])

        var window = F.documents(.group([]))
        let region = window.regions[0]
        let revision = window.revision
        let opened = try window.open(mark, in: region, resolving: item)
        XCTAssertEqual(window.revision, revision + 1, "one write")
        let top = try F.branch(window.tree(in: region))
        XCTAssertEqual(top.children.count, 2)
        let groups = window.groups(in: region)
        XCTAssertEqual(groups.map { window.tabIDs(in: $0) }, [opened, []])
        XCTAssertEqual(window.sizes[groups[1]]?.adjusted, .proportional(3), "the slots as the hand left them")
        XCTAssertEqual(window.openTabs.map(\.item), [.document(17)])
    }

    func testOpeningGivesFreshTabsInPlaceOfTheEmptyPanelOrBesideThePanels() throws {
        var source = F.studio()
        let docs = source.groups(in: source.regions[0])[0]
        try source.select(source.tabIDs(in: docs)[1])
        let mark = try XCTUnwrap(source.selection(of: .node(docs))?.bookmark(mapping: resource))

        var window = F.documents(.group([]))
        let region = window.regions[0]
        let opened = try window.open(mark, in: region, resolving: item)
        let only = try XCTUnwrap(window.groups(in: region).first)
        XCTAssertEqual(window.groups(in: region).count, 1, "the empty panel gives its place")
        XCTAssertEqual(window.tabs(in: only).map(\.item), [.document(1), .document(2)], "in its order")
        XCTAssertEqual(window.selected(in: only), opened[1], "showing what it showed")
        XCTAssertEqual(window.active, only)

        let before = window.tabIDs(in: only)
        let again = try window.open(mark, in: region, resolving: item)
        XCTAssertTrue(Set(again).isDisjoint(with: opened), "every opening is a new tab")
        let groups = window.groups(in: region)
        XCTAssertEqual(groups.count, 2)
        XCTAssertEqual(window.tabIDs(in: groups[0]), before, "the panel standing stays as it stands")
        XCTAssertEqual(window.tabIDs(in: groups[1]), again, "the new one toward the end")
        XCTAssertEqual(window.openTabs.count, 4)
    }

    func testABookmarkThatDoesNotResolveOpensNothing() throws {
        let window = F.documents(.group([.document(5)]))
        let region = window.regions[0]
        let cases: [(String, SplitBookmark<Int>, SplitEditError)] = [
            ("an unknown resource", try decoded(#"{"version":1,"root":{"tabs":[7,0],"selected":0}}"#), .unknownResource),
            ("a tool among documents", try decoded(#"{"version":1,"root":{"tabs":[7,-3],"selected":0}}"#),
             .incompatibleDomain),
        ]
        for (name, mark, error) in cases {
            var copy = window
            XCTAssertThrowsError(try copy.open(mark, in: region, resolving: item), name) {
                XCTAssertEqual($0 as? SplitEditError, error, name)
            }
            XCTAssertEqual(copy, window, "\(name): the layout stays as it was")
            XCTAssertEqual(copy.revision, window.revision)
        }
        var copy = window
        XCTAssertThrowsError(try copy.open(SplitBookmark(single: 7), in: SplitRegionID(rawValue: 99), resolving: item))
    }

    func testTwoSpellingsOfOneBookmarkAreOneValueAndOneCanonicalCoding() throws {
        let tight = try decoded(#"{"version":1,"root":{"tabs":[17,18],"selected":1}}"#)
        let loose = try decoded("""
            { "root" : { "selected" : 1,
                         "tabs" : [ 17, 18 ] },
              "version" : 1 }
            """)
        XCTAssertEqual(tight, loose)
        XCTAssertEqual(tight.hashValue, loose.hashValue)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let canonical = String(decoding: try encoder.encode(loose), as: UTF8.self)
        XCTAssertEqual(canonical, #"{"root":{"selected":1,"tabs":[17,18]},"version":1}"#)
        XCTAssertEqual(try decoded(canonical), tight)
        XCTAssertEqual(try decoded(#"{"version":1,"root":{"tabs":[17],"selected":0}}"#), SplitBookmark(single: 17))
    }

    func testItsJSONTextIsOneSpellingThatFoundationReadsAlike() throws {
        let loose = """
            { "root" : { "selected" : 1, "tabs" : [ 17, 18 ] },
              "version" : 1 }
            """
        let mark = try XCTUnwrap(SplitBookmark<Int>(json: loose))
        XCTAssertEqual(mark, try decoded(loose))
        XCTAssertEqual(try mark.json, #"{"root":{"selected":1,"tabs":[17,18]},"version":1}"#)
        XCTAssertEqual(try decoded(try mark.json), mark, "Foundation reads the text it writes")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let written = String(decoding: try encoder.encode(mark), as: UTF8.self)
        XCTAssertEqual(SplitBookmark<Int>(json: written), mark, "and it reads what Foundation writes")
        XCTAssertEqual(written, try mark.json)
    }

    func testTextAnyoneWritesReadsAsNoBookmarkWithoutStopping() {
        let deep = String(repeating: #"{"axis":"vertical","children":["#, count: 20_000)
        for (name, text) in [
            ("nested past any layout", deep),
            ("a position past any number", #"{"version":1,"root":{"tabs":[17],"selected":1234567890123456789012345}}"#),
            ("a length past any number", #"{"version":1,"root":{"axis":"vertical","children":[{"tabs":[1],"selected":0,"size":{"kind":"fixed","value":1e999,"minimum":0}},{"tabs":[]}]}}"#),
            ("cut short", #"{"version":1,"root":{"tabs":[17],"sel"#),
        ] {
            XCTAssertNil(SplitBookmark<Int>(json: text), name)
        }
    }

    func testACodingNoLayoutCanStandIsRefused() {
        let refused = [
            ("another version", #"{"version":2,"root":{"tabs":[17],"selected":0}}"#),
            ("no resource", #"{"version":1,"root":{"tabs":[]}}"#),
            ("a selection past its tabs", #"{"version":1,"root":{"tabs":[17],"selected":1}}"#),
            ("a panel showing none", #"{"version":1,"root":{"tabs":[17]}}"#),
            ("a panel and a branch", #"{"version":1,"root":{"tabs":[17],"selected":0,"axis":"horizontal"}}"#),
            ("a branch of one", #"{"version":1,"root":{"axis":"vertical","children":[{"tabs":[17],"selected":0}]}}"#),
            ("an axis that is none", #"{"version":1,"root":{"axis":"diagonal","children":[{"tabs":[1],"selected":0},{"tabs":[]}]}}"#),
            ("a length that is none", #"{"version":1,"root":{"axis":"vertical","children":[{"tabs":[1],"selected":0,"size":{"kind":"fixed","value":-4,"minimum":0}},{"tabs":[]}]}}"#),
            ("panels naming no resource", #"{"version":1,"root":{"axis":"vertical","children":[{"tabs":[]},{"tabs":[]}]}}"#),
        ]
        for (name, json) in refused {
            XCTAssertThrowsError(try decoded(json), name)
            XCTAssertNil(SplitBookmark<Int>(json: json), name)
        }
        XCTAssertNoThrow(try decoded(#"{"version":1,"root":{"axis":"vertical","children":[{"tabs":[1],"selected":0},{"tabs":[]}]}}"#))
    }

    /// A branch bookmarked keeps the share it leaves unused: it reopens at the proportions it stood at.
    func testABranchBookmarkedKeepsTheShareItLeavesUnused() throws {
        var source = F.documents(.group([.document(17)]))
        let docs = source.groups(in: source.regions[0])[0]
        let empty = try source.split(docs, toward: .end)
        _ = try source.open(.document(18), at: .group(empty))
        let branch = try XCTUnwrap(source.parent(of: docs))
        source.slack[branch] = 0.4
        let mark = try XCTUnwrap(source.selection(of: .node(branch))?.bookmark(mapping: resource))
        var target = F.documents(.group([]))
        let opened = try target.open(mark, in: target.regions[0], resolving: item)
        let group = try XCTUnwrap(target.group(of: opened[0]))
        let reopened = try XCTUnwrap(target.parent(of: group))
        XCTAssertEqual(target.slack[reopened], 0.4)
    }
}
