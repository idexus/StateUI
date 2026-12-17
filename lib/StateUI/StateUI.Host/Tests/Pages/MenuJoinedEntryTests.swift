// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// What a window's menu bar shows of the menus its path declares: an entry of the id of one declared further in stands
/// in its place, and the one left out - mounted still - takes no choice, held or queued from before.
@MainActor
final class MenuJoinedEntryTests: XCTestCase {
    /// A ROW OF A PICKER THE MENU NO LONGER SHOWS CHOOSES NOTHING: a picker of the same id declared further in stands
    /// in its place in the window's File; the one further out stays mounted, and its row held from before chooses
    /// neither picker's option. The row of the menu as it stands now chooses the inner one's.
    func testARowOfAPickerTheMenuNoLongerShowsChoosesNothing() throws {
        let model = Scope()
        scope = model
        let runtime = Self.session()

        let outerRow = try Self.firstRow(in: runtime)
        let outer = try XCTUnwrap(outerRow.element)
        guard case .option(let stale) = outerRow.kind else { return XCTFail("a row of options") }

        model.joined = true
        runtime.pump.turn()
        let innerRow = try Self.firstRow(in: runtime)
        XCTAssertFalse(innerRow.element === outer, "the inner picker stands in the outer one's place")
        XCTAssertEqual(outer.lifecycle, .active, "and the outer one stays mounted")

        outer.chosen(stale, in: runtime)
        runtime.pump.turn()
        XCTAssertNil(model.outer, "a row of a picker the menu no longer shows chooses nothing")
        XCTAssertNil(model.inner)
        XCTAssertEqual(model.heard, [])

        guard case .option(let fresh) = innerRow.kind else { return XCTFail("a row of options") }
        innerRow.element?.chosen(fresh, in: runtime)
        runtime.pump.turn()
        XCTAssertNil(model.outer)
        XCTAssertEqual(model.inner, "S")
        XCTAssertEqual(model.heard, ["inner S"])
    }

    /// AN ENTRY THE MENU NO LONGER SHOWS IS CHOSEN BY NOTHING: a button of an id declared further in stands in the
    /// place of the one further out, which stays mounted; chosen - a click held from before, its shortcut - it does
    /// nothing, and the one standing now acts.
    func testAnEntryTheMenuNoLongerShowsIsChosenByNothing() throws {
        let model = Scope()
        scope = model
        let runtime = Self.session()

        let outer = try XCTUnwrap(Self.fileEntry(in: runtime, kind: .item).element)
        model.joined = true
        runtime.pump.turn()
        let inner = try XCTUnwrap(Self.fileEntry(in: runtime, kind: .item).element)
        XCTAssertFalse(inner === outer, "the inner button stands in the outer one's place")

        outer.chosen(in: runtime)
        runtime.pump.turn()
        XCTAssertEqual(model.heard, [], "the button the menu no longer shows does nothing")

        inner.chosen(in: runtime)
        runtime.pump.turn()
        XCTAssertEqual(model.heard, ["inner saved"])
    }

    /// A SHORTCUT REACHES THE ENTRY THE MENU SHOWS: an inner entry of an outer one's id stating its shortcut takes the
    /// key - it runs once, and the outer one left behind not at all.
    func testAShortcutReachesTheEntryTheMenuShows() throws {
        let model = Scope()
        scope = model
        let runtime = Self.session()
        model.joined = true
        runtime.pump.turn()
        let root = try XCTUnwrap(runtime.tree.root)

        XCTAssertTrue(KeyboardShortcuts.press(KeyboardShortcut("s", modifiers: [.primary]), under: root, in: runtime))
        runtime.pump.turn()
        XCTAssertEqual(model.heard, ["inner saved"], "the entry standing in the bar takes the key, once")
        XCTAssertEqual(
            KeyboardShortcuts.stating(KeyboardShortcut("s", modifiers: [.primary]), under: root).count, 1,
            "one entry stating it stands in sight - no shortcut stated twice")
    }

    /// AN ENTRY A SHOWN MENU HOLDS IS CHOSEN: one of a menu nothing joins, one of no id in a joined menu, one of a
    /// sidebar page's menu and one of a sheet's page's - each acts.
    func testAnEntryAShownMenuHoldsIsChosen() throws {
        let model = Scope()
        scope = model
        var runtime = Self.session()
        model.joined = true
        runtime.pump.turn()
        try Self.entry("Run", in: runtime).chosen(in: runtime)
        try Self.entry("Print", in: runtime).chosen(in: runtime)
        runtime.pump.turn()
        XCTAssertEqual(model.heard, ["run", "print"], "a menu nothing joins, an entry of no id")

        model.heard = []
        runtime = Self.session(SidebarApplication())
        try Self.entry("Import", in: runtime).chosen(in: runtime)
        runtime.pump.turn()
        XCTAssertEqual(model.heard, ["import"], "a sidebar page's menu")

        model.heard = []
        runtime = Self.session(SheetApplication())
        try Self.entry("Done", in: runtime).chosen(in: runtime)
        runtime.pump.turn()
        XCTAssertEqual(model.heard, ["done"], "a sheet's page's menu")
    }

    /// The menu entry worded `words` anywhere in the session's tree.
    private static func entry(_ words: String, in runtime: HostRuntime) throws -> MountedElement {
        func find(_ element: MountedElement) -> MountedElement? {
            if element.type == .menuItem, element.value(.text)?.string == words { return element }
            return element.held.lazy.compactMap(find).first
        }
        return try XCTUnwrap(runtime.tree.root.flatMap(find), "no entry \(words)")
    }

    /// The first row of the picker in the File menu the window's visible page composes.
    private static func firstRow(in runtime: HostRuntime) throws -> MenuEntry {
        try XCTUnwrap(fileEntry(in: runtime, kind: .choices).entries.first)
    }

    /// The first entry of `kind` in the File menu the window's visible page composes.
    private static func fileEntry(in runtime: HostRuntime, kind: MenuEntry.Kind) throws -> MenuEntry {
        let page = try XCTUnwrap(runtime.tree.root?.first(type: .page))
        let file = try XCTUnwrap(page.chromeMenus.menus.first { $0.standard == .file })
        return try XCTUnwrap(file.entries.first { $0.kind == kind })
    }

    /// A session of `application` - the stack of a page, each declaring File, unless another is given.
    private static func session(_ application: some Application = ScopeApplication()) -> HostRuntime {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        Renderer.shared.setApplication(application)
        let clock = WoundClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        clock.time += 16
        runtime.displayCycle.frame(now: clock.time)
        runtime.pump.turn()
        return runtime
    }
}

@MainActor
private final class Scope {
    @State var joined = false
    @State var outer: String?
    @State var inner: String?
    var heard: [String] = []
}

@MainActor private var scope = Scope()

private struct ScopeApplication: Application {
    var body: some Scene { WindowGroup { ScopeStack() } }
}

private struct ScopeStack: View {
    var body: some View {
        let model = scope
        NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
            ScopePage()
        } destination: { _ in Text("Pushed") }
        .menuBar {
            Menu("File") {
                Button("Save") { model.heard.append("outer saved") }.id("save")
                    .keyboardShortcut("s", modifiers: [.primary])
                Picker(["S", "M"], selection: model.$outer)
                    .onSelectionChanged { model.heard.append("outer \(model.outer ?? "")") }
                    .id("scope")
            }
            .joins(.file)
            Menu("Tools") { Button("Run") { model.heard.append("run") } }
        }
    }
}

private struct SidebarApplication: Application {
    var body: some Scene {
        WindowGroup {
            SidebarView {
                Text("Library").menuBar { Menu("Library") { Button("Import") { scope.heard.append("import") } } }
            } detail: {
                Text("Detail")
            }
            .showsSidebar(State(wrappedValue: true).projectedValue)
        }
    }
}

private struct SheetApplication: Application {
    var body: some Scene {
        WindowGroup {
            Text("Page").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                Text("Sheet").menuBar { Menu("Sheet") { Button("Done") { scope.heard.append("done") } } }
            }
        }
    }
}

private struct ScopePage: View {
    var body: some View {
        let model = scope
        Text("Page")
            .menuBar {
                if model.joined {
                    Menu("File") {
                        Button("Save") { model.heard.append("inner saved") }.id("save")
                            .keyboardShortcut("s", modifiers: [.primary])
                        Button("Print") { model.heard.append("print") }
                        Picker(["S", "M"], selection: model.$inner)
                            .onSelectionChanged { model.heard.append("inner \(model.inner ?? "")") }
                            .id("scope")
                    }
                    .joins(.file)
                }
            }
    }
}
