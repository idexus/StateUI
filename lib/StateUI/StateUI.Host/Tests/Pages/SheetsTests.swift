// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A window's sheets as every host shares them: the pages its views present, closed by the user onto their states.

@_spi(Host) import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

@MainActor
final class SheetsTests: XCTestCase {
    // Fresh states each test: a window going takes its sheets away and writes their states, as any view leaving.
    override func setUp() async throws {
        Sheets.editing = State(wrappedValue: true)
        Sheets.picking = State(wrappedValue: true)
        Sheets.note = State(wrappedValue: "Inbox")
        Sheets.stackPath = State(wrappedValue: [])
        SheetsApplication.register()
    }

    /// The runtime of `SheetsApplication`, its window made and rendered.
    private func runtime() -> HostRuntime {
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        return runtime
    }

    /// The window of `runtime`.
    private func window(_ runtime: HostRuntime) throws -> MountedElement {
        try XCTUnwrap(runtime.tree.root?.first(type: .window))
    }

    /// The pages the window's sheets present, in the order they showed.
    private func shown(_ runtime: HostRuntime) throws -> [MountedElement] {
        runtime.tree.presentedSheets(in: try window(runtime))
    }

    /// The page of the last sheet holding the view `id`.
    private func page(holding id: String, in runtime: HostRuntime) throws -> MountedElement {
        try XCTUnwrap(try shown(runtime).last { $0.first(id: .named(id)) != nil })
    }

    /// The window's sheets stand in the order they showed: one presented in a sheet over it, one presented beside
    /// over them both.
    func testTheSheetsStandInTheOrderTheyShowed() throws {
        let runtime = runtime()

        XCTAssertEqual(try shown(runtime).map { $0.parent?.id }, try [
            page(holding: "pick", in: runtime), page(holding: "picker", in: runtime), page(holding: "note", in: runtime),
        ].map { $0.parent?.id })
    }

    /// The user closing a sheet presented by a flag writes false into it; one presented by a value writes nil.
    func testTheUsersDismissalWritesFalseIntoIsPresentedAndNilIntoItem() throws {
        let runtime = runtime()
        let window = try window(runtime)

        runtime.goBack(.dismissSheets([try page(holding: "note", in: runtime)]), in: window)
        runtime.pump.turn()
        XCTAssertNil(Sheets.note.wrappedValue, "the value's sheet closed: nil")

        runtime.goBack(.dismissSheets([try page(holding: "picker", in: runtime)]), in: window)
        runtime.pump.turn()
        XCTAssertFalse(Sheets.picking.wrappedValue, "the flag's sheet closed: false")
        XCTAssertTrue(Sheets.editing.wrappedValue, "the sheet under it stays")
        XCTAssertEqual(try shown(runtime).count, 1)
    }

    /// A sheet closing takes the sheet presented in it away, and that one's state says so too.
    func testASheetClosingTakesItsNestedSheetAndWritesItsState() throws {
        let runtime = runtime()

        runtime.goBack(.dismissSheets([try page(holding: "pick", in: runtime)]), in: try window(runtime))
        runtime.pump.turn()

        XCTAssertFalse(Sheets.editing.wrappedValue)
        XCTAssertFalse(Sheets.picking.wrappedValue, "the sheet in it went, its state written false")
    }

    /// Sheets going together, the top first, each state written.
    func testSheetsGoingTogetherWriteEachState() throws {
        let runtime = runtime()
        let going = try [page(holding: "note", in: runtime), page(holding: "picker", in: runtime)]

        runtime.goBack(.dismissSheets(going), in: try window(runtime))
        runtime.pump.turn()

        XCTAssertNil(Sheets.note.wrappedValue)
        XCTAssertFalse(Sheets.picking.wrappedValue)
        XCTAssertTrue(Sheets.editing.wrappedValue)
    }

    /// Sheets the user took away together go in one render: none between asks again for one already gone, which a
    /// toolkit would show again.
    func testSheetsGoingTogetherGoInOneRender() throws {
        let runtime = runtime()
        let rendered = Rendered { [unowned self] in (try? self.shown(runtime).count) ?? -1 }
        runtime.toolkit = rendered
        let going = try [page(holding: "note", in: runtime), page(holding: "picker", in: runtime), page(holding: "pick", in: runtime)]

        runtime.goBack(.dismissSheets(going), in: try window(runtime))
        runtime.pump.turn()

        XCTAssertEqual(rendered.sheets, [0], "one render, every sheet gone")
    }

    /// A sheet shows its window again as it comes and goes, wherever the view presenting it stands: on a page an inset
    /// is written on, and in the inset's own layer. A window shown again is how every host learns of it.
    func testASheetOnAPageWithAnInsetTouchesTheChrome() throws {
        for (name, state) in [("on the page", Sheets.editing), ("in the inset", Sheets.picking)] {
            (Sheets.editing.wrappedValue, Sheets.picking.wrappedValue) = (false, false)
            InsetSheetsApplication.register()
            let runtime = runtime()
            XCTAssertEqual(try shown(runtime).count, 0, name)
            let rendered = Rendered { [unowned self] in (try? self.shown(runtime).count) ?? -1 }
            runtime.toolkit = rendered

            state.wrappedValue = true
            runtime.pump.turn()
            XCTAssertEqual(rendered.sheets, [1], name)
            XCTAssertEqual(rendered.touched, [true], "\(name): no window was told the sheet came")
            state.wrappedValue = false
            runtime.pump.turn()
            XCTAssertEqual(rendered.sheets, [1, 0], name)
            XCTAssertEqual(rendered.touched, [true, true], "\(name): no window was told the sheet went")
        }
    }

    /// How many sheets the window showed at each render, and whether the render touched its chrome.
    private final class Rendered: RuntimeToolkit {
        let count: () -> Int
        var sheets: [Int] = []
        var touched: [Bool] = []
        init(_ count: @escaping () -> Int) { self.count = count }
        func presentRendered(touchedChrome: Bool) {
            sheets.append(count())
            touched.append(touchedChrome)
        }
        func presentFrame(movedChrome: Bool) {}
        func perform(_ call: HostActCall) {}
        func open(link address: String) {}
        func turn(_ toggle: MountedElement) {}
        func focus(_ element: MountedElement) {}
    }

    /// What stands under a sheet is out of the user's sight, the top sheet's in it; with no sheet, the window's page
    /// is in sight again.
    func testWhatStandsUnderASheetIsOutOfSight() throws {
        let runtime = runtime()
        // The window's first button, in the tree's order before the sheets' own.
        let edit = { runtime.tree.root?.first(type: .button) }

        XCTAssertEqual(edit()?.standsInSight, false, "under the sheets")
        XCTAssertEqual(try page(holding: "note", in: runtime).first(id: .named("note"))?.standsInSight, true, "the top one")
        XCTAssertEqual(try page(holding: "picker", in: runtime).first(id: .named("picker"))?.standsInSight, false)

        Sheets.note.wrappedValue = nil
        Sheets.editing.wrappedValue = false
        runtime.pump.turn()
        XCTAssertEqual(edit()?.standsInSight, true, "no sheet over it")
    }

    /// A sheet presented later from a view of a view scope shows on through the renders after.
    func testASheetPresentedLaterShowsOn() throws {
        Sheets.editing = State(wrappedValue: false)
        ScopeSheetApplication.register()
        let runtime = runtime()
        XCTAssertEqual(try shown(runtime).count, 0)

        Sheets.editing.wrappedValue = true
        var counts: [Int] = []
        for _ in 0..<4 {
            runtime.pump.turn()
            counts.append(try shown(runtime).count)
        }
        XCTAssertEqual(counts, [1, 1, 1, 1])
        XCTAssertTrue(Sheets.editing.wrappedValue)
    }

    /// A sheet whose arrangement a composed view's anchor holds shows that arrangement: its page stands in front,
    /// told it appears, and back closes the sheet.
    func testASheetsArrangementAnAnchorHoldsStandsInFront() throws {
        AnchoredSheetApplication.register()
        let runtime = runtime()
        let shownWindow = ShownWindow()
        _ = shownWindow.show(try window(runtime), in: runtime.sessionPhases)

        XCTAssertEqual(try window(runtime).first(type: .sheet)?.children.first?.type, .anchor, "the sheet holds an anchor")
        XCTAssertEqual(try shown(runtime).map(\.type), [.navigationStack], "its page is the arrangement the anchor holds")
        let front = try XCTUnwrap(shownWindow.frontPage, "a page in front")
        XCTAssertNotNil(front.first(id: .named("flow")))
        XCTAssertTrue(front.isPagePresented, "told it appears")
        guard case .dismissSheets = shownWindow.backNavigation else { return XCTFail("back closes the sheet") }
    }

    /// Back in a window takes the top sheet's own stack first, then the top sheet.
    func testTheWayBackTakesTheTopSheetsStackThenTheSheet() throws {
        Sheets.stackPath.wrappedValue = [1]
        StackSheetApplication.register()
        let runtime = runtime()
        let shownWindow = ShownWindow()
        let window = try window(runtime)
        _ = shownWindow.show(window, in: runtime.sessionPhases)

        guard case .pop(let stack) = shownWindow.backNavigation else { return XCTFail("the sheet's stack first") }
        XCTAssertEqual(stack.type, .navigationStack)
        Sheets.stackPath.wrappedValue = []
        runtime.pump.turn()
        _ = shownWindow.show(window, in: runtime.sessionPhases)
        guard case .dismissSheets(let pages) = shownWindow.backNavigation else { return XCTFail("then the top sheet") }
        XCTAssertEqual(pages.map(\.type), [.navigationStack])
    }

    /// The window acknowledges the arrangement it was shown. Its anchor owns the retained exit.
    func testAnAnchoredSheetIsReleasedWhenItsWindowSaysItWent() throws {
        AnchoredSheetApplication.register()
        let runtime = runtime()
        let window = try window(runtime)
        (window.native as? NoView)?.keepsClosingSheets = true
        let sheet = try XCTUnwrap(window.first(type: .sheet))
        let anchor = try XCTUnwrap(sheet.children.first)
        let page = try XCTUnwrap(try shown(runtime).first)
        XCTAssertEqual(anchor.type, .anchor)
        XCTAssertEqual(page.type, .navigationStack)

        Sheets.editing.wrappedValue = false
        runtime.pump.turn()
        XCTAssertTrue(runtime.tree.closingSheets(in: window).first === page)
        XCTAssertEqual(runtime.tree.exits.count, 1)

        page.sheetWent()
        page.sheetWent()

        XCTAssertEqual(anchor.lifecycle, .released)
        XCTAssertEqual(page.lifecycle, .released)
        XCTAssertEqual(runtime.tree.exits.count, 0, "the window acknowledged the sheet")
        XCTAssertTrue(runtime.tree.closingSheets(in: window).isEmpty)
    }
}

/// The states the sheets of `SheetsApplication` show by.
@MainActor
private enum Sheets {
    static var editing = State(wrappedValue: true)
    static var picking = State(wrappedValue: true)
    static var note = State<String?>(wrappedValue: "Inbox")
    static var stackPath = State<[Int]>(wrappedValue: [])
}

/// A page with an inset presenting a sheet, and a view in the inset presenting another.
private struct InsetSheetsApplication: Application {
    var body: some Scene {
        WindowGroup {
            Text("Rows")
                .safeAreaInset(edge: .bottom) {
                    Button("Pick").sheet(isPresented: Sheets.picking.projectedValue) { Text("Picker") }
                }
                .sheet(isPresented: Sheets.editing.projectedValue) { Text("Editor") }
        }
    }
}

private struct SheetsApplication: Application {
    var body: some Scene {
        WindowGroup { SheetsPage() }
    }
}

/// A page presenting a sheet by a flag, a sheet in it by another, and beside them a sheet by a value - holding a
/// stack where it shows the stack's path.
private struct SheetsPage: View {
    var body: some View {
        VStack {
            Button("Edit")
                .sheet(isPresented: Sheets.editing.projectedValue) {
                    Button("Pick")
                        .id("pick")
                        .sheet(isPresented: Sheets.picking.projectedValue) {
                            Text("Picker").id("picker")
                        }
                }
            Text("Notes")
                .sheet(item: Sheets.note.projectedValue) { note in
                    Text(note).id("note")
                }
        }
    }
}

private struct ScopeSheetApplication: Application {
    var body: some Scene {
        WindowGroup { ScopeSheetPage() }
    }
}

/// A view scope of one box or another, presenting a sheet.
private struct ScopeSheetPage: View {
    var body: some View {
        ViewScope {
            if Sheets.picking.wrappedValue {
                Rectangle()
                    .fill(.steelBlue)
                    .id("first")
            } else {
                Text("Other")
            }
        }
        .sheet(isPresented: Sheets.editing.projectedValue) {
            Rectangle()
                .fill(.firebrick)
                .width(240)
                .height(160)
                .id("sheet")
        }
    }
}

private struct StackSheetApplication: Application {
    var body: some Scene {
        WindowGroup { StackSheetPage() }
    }
}

/// A page presenting a sheet that holds a stack, on the stack's path.
private struct StackSheetPage: View {
    var body: some View {
        Text("Folders")
            .sheet(isPresented: Sheets.editing.projectedValue) {
                NavigationStack(Sheets.stackPath.projectedValue) { Text("Folders root") } destination: { _ in
                    Text("Folder")
                }
            }
    }
}

private struct AnchoredSheetApplication: Application {
    var body: some Scene {
        WindowGroup { AnchoredSheetPage() }
    }
}

/// A page presenting a sheet whose arrangement a composed view builds, one or another, with a watch written on it.
private struct AnchoredSheetPage: View {
    var body: some View {
        Text("Folders")
            .sheet(isPresented: Sheets.editing.projectedValue) {
                Flow(compact: Sheets.picking.wrappedValue).onChanged(Sheets.picking.wrappedValue) {}
            }
    }
}

/// One stack or another, by how much room it is given.
private struct Flow: View {
    let compact: Bool

    var body: some View {
        if compact {
            NavigationStack(Sheets.stackPath.projectedValue) { Text("Flow").id("flow") } destination: { _ in
                Text("Step")
            }
        } else {
            NavigationStack(Sheets.stackPath.projectedValue) { Text("Wide flow") } destination: { _ in
                Text("Wide step")
            }
        }
    }
}
