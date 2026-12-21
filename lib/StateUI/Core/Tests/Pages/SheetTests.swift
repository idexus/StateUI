// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A sheet as the core writes it: a slot of the view presenting it, holding its page while it shows, closed as its
// state says - the user's dismissal written back, the view leaving written too.

import XCTest
@_spi(Host) @testable import StateUI

/// What a sheet presents of a value.
private struct Note: Hashable {
    let name: String
}

/// A view presenting a sheet while its state says so.
private struct Presenting: View {
    let editing: Binding<Bool>

    var body: some View {
        Button("Edit")
            .sheet(isPresented: editing) {
                Text("Editor").pageTitle("Editor")
            }
    }
}

/// A view presenting a page of the note its state holds.
private struct PresentingANote: View {
    let note: Binding<Note?>

    var body: some View {
        Text("Notes")
            .sheet(item: note) { note in
                Text(note.name).pageTitle(note.name)
            }
    }
}

/// A view presenting a stack of pages in its sheet.
private struct PresentingAStack: View {
    let shown: Binding<Bool>
    @State private var path: [Int] = []

    var body: some View {
        Text("Folders")
            .sheet(isPresented: shown) {
                NavigationStack($path) { Text("Inbox") } destination: { _ in Text("Mail") }
            }
    }
}

/// A sheet written on a view scope holding a branch.
private struct ScopePresenting: View {
    let shows: Binding<Bool>
    let wide: Binding<Bool>

    var body: some View {
        ViewScope {
            if wide.wrappedValue {
                Text("Wide")
            } else {
                Text("Narrow")
            }
        }
        .sheet(isPresented: shows) {
            Text("Sheet")
        }
    }
}

/// A view standing while its state says so, presenting a sheet.
private struct Leaving: View {
    let stands: Binding<Bool>
    let editing: Binding<Bool>

    var body: some View {
        VStack {
            if stands.wrappedValue {
                Presenting(editing: editing)
            }
        }
    }
}

@MainActor
final class SheetTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// A sheet is one slot of the view presenting it: while its state is false it holds no page, its state
    /// described - never carried by the host, as the view builds its page again; while true, the page its content
    /// makes.
    func testASheetHoldsItsPageWhileItShows() throws {
        let editing = State(wrappedValue: false)
        let hidden = Presenting(editing: editing.projectedValue).node.built
        let sheet = try XCTUnwrap(hidden.children.first { $0.type == .sheet })

        XCTAssertNil(sheet.driven[.isPresented], "described, not carried")
        XCTAssertEqual(sheet.properties[.isPresented], .bool(false))
        XCTAssertTrue(sheet.children.isEmpty, "nothing built while it does not show")

        editing.wrappedValue = true
        let patch = Renders().render(Presenting(editing: editing.projectedValue).node)
        let shown = try XCTUnwrap(patch.subtree.first { $0.type == .sheet })
        XCTAssertEqual(shown.children.map(\.type), [.page])
        XCTAssertEqual(shown.children.first?.properties["PageElement.title"], .string("Editor"))
    }

    /// The user's dismissal writes false into the state - described, which the host does not carry.
    func testTheDismissalWritesFalseIntoIsPresented() throws {
        let editing = State(wrappedValue: true)
        let renders = Renders()
        let patch = renders.render(Presenting(editing: editing.projectedValue).node)
        let sheet = try XCTUnwrap(patch.subtree.first { $0.type == .sheet })

        XCTAssertEqual(sheet.properties[.isPresented], .bool(true))
        XCTAssertTrue(renders.fire(try XCTUnwrap(sheet.events?[.isPresentedChanged]), with: [.bool(false)]))
        XCTAssertFalse(editing.wrappedValue, "the dismissal written into the state")
    }

    func testAReopenedSheetCorrectsThePresentationReportedByTheHost() throws {
        let editing = State(wrappedValue: true)
        let renders = Renders()
        let root = renders.render(Presenting(editing: editing.projectedValue).node)
        let sheet = try XCTUnwrap(root.subtree.first { $0.type == .sheet })
        Renderer.shared.clearInvalidation()
        XCTAssertTrue(renders.fire(try XCTUnwrap(sheet.events?[.isPresentedChanged]), with: [.bool(false)]))
        editing.wrappedValue = true
        let changed = renders.revisit(changed: Renderer.shared.pendingChanges)
        let correction = try XCTUnwrap(changed.subtree.first { $0.type == .sheet })
        XCTAssertEqual(correction.properties[.isPresented], .bool(true))
    }

    /// A value presents the page its content makes of it, keyed by it; the user's dismissal writes nil.
    func testTheDismissalWritesNilIntoItem() throws {
        let note = State<Note?>(wrappedValue: Note(name: "Inbox"))
        let renders = Renders()
        let patch = renders.render(PresentingANote(note: note.projectedValue).node)
        let sheet = try XCTUnwrap(patch.subtree.first { $0.type == .sheet })

        XCTAssertEqual(sheet.properties[.isPresented], .bool(true))
        XCTAssertEqual(sheet.children.first?.properties["PageElement.title"], .string("Inbox"))
        XCTAssertTrue(renders.fire(try XCTUnwrap(sheet.events?[.isPresentedChanged]), with: [.bool(false)]))
        XCTAssertNil(note.wrappedValue, "the dismissal written into the state")
    }

    /// Another value presents another page, standing in the place of the first.
    func testAnotherItemIsAnotherPage() throws {
        let note = State<Note?>(wrappedValue: Note(name: "Inbox"))
        let first = try XCTUnwrap(PresentingANote(note: note.projectedValue).node.built.children.first { $0.type == .sheet })
        note.wrappedValue = Note(name: "Sent")
        let second = try XCTUnwrap(PresentingANote(note: note.projectedValue).node.built.children.first { $0.type == .sheet })

        XCTAssertNotEqual(first.children.first?.identity, second.children.first?.identity)
        let patch = Renders().render(PresentingANote(note: note.projectedValue).node)
        XCTAssertEqual(patch.subtree.first { $0.type == .sheet }?.children.first?.properties["PageElement.title"], .string("Sent"))
    }

    /// The view presenting a sheet leaves the tree: its sheet closes, and its state is written false.
    func testAViewLeavingClosesItsSheet() throws {
        let (stands, editing) = (State(wrappedValue: true), State(wrappedValue: true))
        let renders = Renders()
        _ = renders.settled(Leaving(stands: stands.projectedValue, editing: editing.projectedValue).node)

        stands.wrappedValue = false
        _ = renders.settled(
            Leaving(stands: stands.projectedValue, editing: editing.projectedValue).node,
            changed: Renderer.shared.pendingChanges)
        XCTAssertFalse(editing.wrappedValue, "the state says the sheet is closed")
    }

    /// A sheet written on a composed view stays as the view builds again - its state written by nothing: shown, it
    /// shows on.
    func testASheetOnAComposedViewStaysAsItBuildsAgain() throws {
        let (shows, wide) = (State(wrappedValue: false), State(wrappedValue: false))
        let renders = Renders()
        let view = { ScopePresenting(shows: shows.projectedValue, wide: wide.projectedValue).node }
        _ = renders.settled(view())

        shows.wrappedValue = true
        let shown = renders.settled(view(), changed: Renderer.shared.pendingChanges)
        _ = renders.settled(view(), changed: Renderer.shared.pendingChanges)
        XCTAssertTrue(shows.wrappedValue, "nothing closed it")
        XCTAssertEqual(shown.subtree.first { $0.type == .sheet }?.children.count, 1)
    }

    /// A SHEET OR A POPOVER SHOWN STAYS AS A BAR'S ACTION WRITTEN BEFORE IT COMES AND GOES: the same element, still
    /// shown, its state written by nothing - with an inset between them or none.
    func testAPresentationStaysAsABarsActionComesAndGoesBeforeIt() throws {
        let path = State(wrappedValue: [Int]())
        let (sharing, sheet, popover) = (State(wrappedValue: false), State(wrappedValue: true), State(wrappedValue: true))
        func stack() -> NavigationStack {
            NavigationStack(path.projectedValue) { Text("Root") } destination: { Text("\($0)") }
                .toolbar { if sharing.wrappedValue { Button("Share") {} } }
        }
        let trees: [(String, () -> Node)] = [
            ("a sheet", { stack().sheet(isPresented: sheet.projectedValue) { Text("Sheet") }.node }),
            ("a popover", { stack().popover(isPresented: popover.projectedValue) { Text("Popover") }.node }),
            ("a sheet past an inset", {
                stack().safeAreaInset(edge: .top) { Text("Banner") }
                    .sheet(isPresented: sheet.projectedValue) { Text("Sheet") }.node
            }),
        ]
        for (what, tree) in trees {
            (sharing.wrappedValue, sheet.wrappedValue, popover.wrappedValue) = (false, true, true)
            let renders = Renders()
            func shown() -> [ElementID] {
                renders.elements.filter { $0.type == .sheet || $0.type == .popover }.map(\.id)
            }
            _ = renders.settled(tree())
            let first = shown()
            XCTAssertEqual(first.count, 1, "\(what): shown")
            for next in [true, false] {
                sharing.wrappedValue = next
                _ = renders.settled(tree(), changed: Renderer.shared.pendingChanges)
                XCTAssertEqual(shown(), first, "\(what): the same as the action \(next ? "came" : "went")")
                XCTAssertTrue(sheet.wrappedValue && popover.wrappedValue, "\(what): nothing closed it")
            }
        }
    }

    /// The same on a window's page, its branch flipping: shown, it shows on.
    func testASheetOnAWindowsPageShowsOnAsItsBranchFlips() throws {
        let (shows, wide) = (State(wrappedValue: false), State(wrappedValue: false))
        let session = WindowSession()
        let renders = Renders()
        let window = { Node.window(ScopePresenting(shows: shows.projectedValue, wide: wide.projectedValue), session: session) }
        _ = renders.settled(window())

        shows.wrappedValue = true
        let shown = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(shown.subtree.first { $0.type == .sheet }?.children.count, 1, "it shows its page")

        wide.wrappedValue = true
        _ = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertTrue(shows.wrappedValue, "nothing closed it")
    }

    /// An arrangement stands as a sheet's page: its stack is presented, not left out.
    func testAStackStandsAsASheetsPage() throws {
        let patch = Renders().render(PresentingAStack(shown: State(wrappedValue: true).projectedValue).node)
        let sheet = try XCTUnwrap(patch.subtree.first { $0.type == .sheet })

        XCTAssertEqual(sheet.children.map(\.type), [.navigationStack])
    }
}
