// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// An item a workspace keeps.
private enum Note: SplitItem, Codable, Hashable {
    case document(Int), tool(Int)

    var splitDomain: Kind {
        switch self {
        case .document: .document
        case .tool: .tool
        }
    }

    enum Kind: Hashable { case document, tool }
}

extension PersistentKey where Value == SplitLayout<Note> {
    fileprivate static let studio = PersistentKey("test.studio")
}

/// A workspace's layout written down and read back: it lands over the declaration of the state it lands in, by either
/// store or by a write; text that is no layout leaves the declared one; a copy put back gives no number twice.
@MainActor
final class SplitLayoutCodingTests: XCTestCase {
    private typealias Layout = SplitLayout<Note>

    override func setUp() async throws {
        PersistentStore.shared.forgetAll()
    }

    override func tearDown() async throws {
        PersistentStore.shared.forgetAll()
    }

    private static let openings: [SplitInitialTab<Note>] = [
        .init("readme", .document(17)), .init("todo", .document(18)), .init("files", .tool(1)), .init("tasks", .tool(5)),
        .init("alerts", .tool(6)),
    ]

    /// Documents beside tools; `notes` adds a region a newer declaration brings, holding `todo`.
    private static func studio(notes: Bool = false) -> Layout {
        let editors = SplitArrangement<Note.Kind>.region(
            "editors", title: "Editors", accepting: .document, content: .group(notes ? ["readme"] : ["readme", "todo"]))
        let tools = SplitArrangement<Note.Kind>.region(
            "tools", title: "Tools", accepting: .tool, content: .group(["files", "tasks", "alerts"]))
        return Layout(openings: openings, landscape: notes
            ? .columns(editors, tools, .region("notes", title: "Notes", accepting: .document, content: .group(["todo"])))
            : .columns(editors, tools), portrait: .rows(
                .region("editors", title: "Editors", accepting: .document, content: .group(["readme"])),
                .region("tools", title: "Tools", accepting: .tool, content: .group(["tasks"]))))
    }

    /// A layout the user worked on: a document opened beside the readme, `alerts` closed.
    private static func edited() throws -> Layout {
        var layout = studio()
        let editors = try XCTUnwrap(layout.region(named: "editors"))
        _ = try layout.open(.document(30), at: .group(layout.groups(in: editors)[0]))
        let alerts = try XCTUnwrap(layout.openTabs.first { $0.item == .tool(6) }?.id)
        try layout.close(.tab(alerts))
        return layout
    }

    /// What a reader sees: each region's groups, each group's items.
    private func seen(_ layout: Layout) -> [[String]] {
        layout.regions.map { region in
            layout.groups(in: region).map { group in layout.tabs(in: group).map { "\($0.item)" }.joined(separator: ",") }
        }
    }

    /// The store giving `text` under the studio's key, read as a host reads it.
    private func store(_ text: String?) {
        PersistentStore.shared.reads { name, _ in name == "test.studio" ? text.map { .string($0) } : nil }
    }

    /// A layout kept under one declaration lands over the one declared now, as an archive taken back does: the new
    /// region holds what it declares, the opening closed stays closed, the document opened comes back.
    func testALayoutKeptUnderOneDeclarationLandsOverTheOneDeclaredNow() throws {
        let kept = try Self.edited()
        store(try JSONText.write(kept))
        let state = State(wrappedValue: Self.studio(notes: true), persistentKey: .studio)

        var expected = Self.studio(notes: true)
        try expected.unarchive(kept.archive())
        XCTAssertEqual(seen(state.wrappedValue), seen(expected))
        XCTAssertTrue(state.wrappedValue.openTabs.contains { $0.item == .document(30) }, "the document opened")
        XCTAssertFalse(state.wrappedValue.openTabs.contains { $0.item == .tool(6) }, "alerts, closed, stays closed")
        XCTAssertNil(state.wrappedValue.awaiting, "landed")
    }

    /// Text that is no layout - broken, of another version, of another item - leaves the layout declared, by the
    /// persistent store and by a scene's alike, whose reading answers nothing for it.
    func testTextThatIsNoLayoutLeavesTheDeclaredOne() throws {
        let declared = Self.studio(notes: true)
        let text = try JSONText.write(try Self.edited())
        let other = text.replacing("\"version\":1", with: "\"version\":2")
        XCTAssertNotEqual(other, text, "the version is written")
        for broken in ["{", "", "{\"version\":1}", other, "\"readme\""] {
            PersistentStore.shared.forgetAll()
            store(broken)
            let state = State(wrappedValue: Self.studio(notes: true), persistentKey: .studio)
            XCTAssertEqual(seen(state.wrappedValue), seen(declared), broken)
            XCTAssertNil(state.wrappedValue.awaiting, broken)
            XCTAssertNil(JSONText.read(Layout.self, from: broken), "a scene's reading: \(broken)")
        }
    }

    /// One layout is always the same text, and two made alike are one text.
    func testALayoutIsAlwaysTheSameText() throws {
        let text = try JSONText.write(try Self.edited())
        XCTAssertEqual(try JSONText.write(try Self.edited()), text)
        XCTAssertEqual(try JSONText.write(try Self.edited()), text)
    }

    /// A layout the program reads back and writes into its state lands over that state's declaration.
    func testALayoutReadBackAndWrittenLandsOverTheStatesDeclaration() throws {
        let state = State(wrappedValue: Self.studio(notes: true))
        let read = try XCTUnwrap(JSONText.read(Layout.self, from: try JSONText.write(try Self.edited())))
        XCTAssertNotNil(read.awaiting, "it awaits a declaration")

        state.wrappedValue = read
        XCTAssertNil(state.wrappedValue.awaiting)
        XCTAssertEqual(seen(state.wrappedValue).count, 3, "the declared regions")
        XCTAssertTrue(state.wrappedValue.openTabs.contains { $0.item == .document(30) })
    }

    /// A layout put back through its state to a copy kept before a tab opened gives that tab's number to no other:
    /// a close asked of the tab and answered after another opened closes nothing of it.
    func testALayoutPutBackGivesNoNumberTwice() throws {
        let state = State(wrappedValue: Self.studio())
        let editors = try XCTUnwrap(state.wrappedValue.region(named: "editors"))
        let kept = state.wrappedValue
        let opened = try state.wrappedValue.open(.document(30), at: .group(state.wrappedValue.groups(in: editors)[0]))
        let ticket = try XCTUnwrap(state.wrappedValue.closeTicket(for: .tab(opened)))

        state.wrappedValue = kept
        let again = try state.wrappedValue.open(.document(31), at: .group(state.wrappedValue.groups(in: editors)[0]))
        try? state.wrappedValue.close(ticket)

        XCTAssertGreaterThan(again.rawValue, opened.rawValue, "a number once given stays given")
        XCTAssertTrue(state.wrappedValue.openTabs.contains { $0.id == again }, "the tab opened since stands")
    }

    /// A layout kept lands over one edited before the store's reader came: the kept one's openings, and no number
    /// the edit gave is given again.
    func testAKeptLayoutLandsOverOneEditedBeforeTheReaderCame() throws {
        let state = State(wrappedValue: Self.studio(), persistentKey: .studio)
        let editors = try XCTUnwrap(state.wrappedValue.region(named: "editors"))
        let early = try state.wrappedValue.open(.document(40), at: .group(state.wrappedValue.groups(in: editors)[0]))

        store(try JSONText.write(try Self.edited()))
        XCTAssertTrue(state.wrappedValue.openTabs.contains { $0.item == .document(30) }, "the kept layout's")
        let later = try state.wrappedValue.open(.document(41), at: .group(state.wrappedValue.groups(in: editors)[0]))
        XCTAssertGreaterThan(later.rawValue, early.rawValue, "no number given twice")
    }

    /// What comes back is the layout as it can come back: no group maximized, and the arrangement the room shows,
    /// not the one shown when it was written.
    func testALayoutReadBackKeepsNoMaximization() throws {
        var kept = try Self.edited()
        let editors = try XCTUnwrap(kept.region(named: "editors"))
        try kept.maximize(kept.groups(in: editors)[0])
        XCTAssertFalse(kept.maximized.isEmpty)
        let state = State(wrappedValue: Self.studio())

        state.wrappedValue = try XCTUnwrap(JSONText.read(Layout.self, from: try JSONText.write(kept)))
        XCTAssertTrue(state.wrappedValue.maximized.isEmpty, "no maximization")
        XCTAssertEqual(seen(state.wrappedValue), seen(kept), "the rest as it was")
    }

    /// A workspace showing a layout read back that no state laid over a declaration says so.
    func testAWorkspaceShowingALayoutReadBackOutsideAStateSaysSo() throws {
        let read = try XCTUnwrap(JSONText.read(Layout.self, from: try JSONText.write(try Self.edited())))
        let state = State(read)
        _ = Renders().render(SplitWorkspace(state.projectedValue) { context in
            SplitTab("\(context.item)") { Text("\(context.item)") }
        }.node)
        XCTAssertTrue(hasComplained("a workspace shows a layout read back outside any state"))
    }
}
