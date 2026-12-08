// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// How every host walks a picker in a menu and takes one of its rows chosen: one group of its options, each row
/// knowing its place and the options it was shown from.
@MainActor
final class MenuOptionTests: XCTestCase {
    /// A picker stands in its menu as one group of its options among the other entries, the selected one checked,
    /// every row knowing its place and the version of the options it was shown from.
    func testAPickerStandsInItsMenuAsOneGroupOfItsOptions() throws {
        let menu = try Self.menu(options: ["S", "M", "L"], selectedIndex: 1, version: 4)
        let entries = MenuEntry.entries(of: menu)

        XCTAssertEqual(entries.map(\.kind), [.item, .choices, .item])
        let rows = entries[1].entries
        XCTAssertEqual(rows.map(\.title), ["S", "M", "L"])
        XCTAssertEqual(rows.map(\.kind), (0..<3).map { .option(MenuOption(index: $0, version: 4)) })
        XCTAssertEqual(rows.map(\.isOn), [false, true, false])
        XCTAssertEqual(rows.map { $0.element?.type }, [.menuPicker, .menuPicker, .menuPicker])
    }

    /// A picker of no options stands in its menu as nothing - no group a host would part with lines.
    func testAPickerOfNoOptionsStandsAsNothing() throws {
        let entries = MenuEntry.entries(of: try Self.menu(options: [], selectedIndex: -1, version: 0))

        XCTAssertEqual(entries.map(\.kind), [.item, .item])
    }

    /// A picker selecting none checks no row.
    func testAPickerSelectingNoneChecksNoRow() throws {
        let rows = MenuEntry.entries(of: try Self.menu(options: ["S", "M"], selectedIndex: -1, version: 0))[1].entries

        XCTAssertEqual(rows.map(\.isOn), [false, false])
    }

    /// What a group says moves with the version of its options, so a host builds its rows again even where their
    /// words stand the same.
    func testWhatAGroupSaysMovesWithItsOptionsVersion() throws {
        let before = MenuEntry.entries(of: try Self.menu(options: ["A", "A"], selectedIndex: -1, version: 0)).map(\.said)
        let after = MenuEntry.entries(of: try Self.menu(options: ["A", "A"], selectedIndex: -1, version: 1)).map(\.said)

        XCTAssertNotEqual(before, after)
    }

    /// A ROW CHOSEN SELECTS ITS OPTION ONCE: the state takes it before the handler hears it, and the row chosen
    /// again, standing selected, says nothing more.
    func testARowChosenSelectsItsOptionOnce() throws {
        let (model, runtime) = Self.session(["S", "M", "L"])
        let row = try Self.rows(in: runtime)[2]
        let picker = try XCTUnwrap(row.element)
        guard case .option(let option) = row.kind else { return XCTFail("a row of options") }

        picker.chosen(option, in: runtime)
        runtime.pump.turn()

        XCTAssertEqual(model.picked, "L")
        XCTAssertEqual(model.heard, ["L"], "the handler finds the state already where the user left it")
        XCTAssertEqual(try Self.rows(in: runtime).map(\.isOn), [false, false, true])

        guard case .option(let again) = try Self.rows(in: runtime)[2].kind else { return XCTFail("a row of options") }
        picker.chosen(again, in: runtime)
        runtime.pump.turn()

        XCTAssertEqual(model.heard, ["L"], "the selected row chosen again says nothing")
    }

    /// A ROW SHOWN BEFORE ITS OPTIONS MOVED CHANGES NOTHING: two options of one caption swapped make the same words,
    /// and the row held from before chooses neither; a row of the menu as it stands now chooses what it shows.
    func testARowShownBeforeItsOptionsMovedChangesNothing() throws {
        let (model, runtime) = Self.session(["Document", "Document"], tagged: true)
        guard case .option(let stale) = try Self.rows(in: runtime)[1].kind else { return XCTFail("a row of options") }
        let picker = try XCTUnwrap(try Self.rows(in: runtime)[1].element)

        model.items.reverse()
        runtime.pump.turn()
        picker.chosen(stale, in: runtime)
        runtime.pump.turn()

        XCTAssertNil(model.picked, "a row of the options before they moved chooses nothing")
        XCTAssertEqual(model.heard, [])
        XCTAssertEqual(try Self.rows(in: runtime).map(\.isOn), [false, false], "and checks no row")

        guard case .option(let fresh) = try Self.rows(in: runtime)[0].kind else { return XCTFail("a row of options") }
        picker.chosen(fresh, in: runtime)
        runtime.pump.turn()

        XCTAssertEqual(model.picked, model.items[0], "the row as it stands now chooses what it shows")
        XCTAssertEqual(model.heard.count, 1)
        XCTAssertEqual(try Self.rows(in: runtime).map(\.isOn), [true, false])
    }

    /// A row no option stands at, a row of a picker the user cannot choose from, and a row of one that left, choose
    /// nothing.
    func testARowOfNoOptionOfADisabledOrOfALeftPickerChoosesNothing() throws {
        let (model, runtime) = Self.session(["S", "M"])
        let picker = try XCTUnwrap(try Self.rows(in: runtime)[0].element)
        guard case .option(let first) = try Self.rows(in: runtime)[0].kind else { return XCTFail("a row of options") }

        picker.chosen(MenuOption(index: 2, version: first.version), in: runtime)
        picker.chosen(MenuOption(index: -1, version: first.version), in: runtime)
        runtime.pump.turn()
        XCTAssertEqual(model.heard, [], "no option stands at the row")

        model.enabled = false
        runtime.pump.turn()
        picker.chosen(first, in: runtime)
        runtime.pump.turn()
        XCTAssertEqual(model.heard, [], "the user cannot choose from a disabled picker")

        model.enabled = true
        model.shown = false
        runtime.pump.turn()
        picker.chosen(first, in: runtime)
        runtime.pump.turn()
        XCTAssertNil(model.picked, "a picker that left takes no choice")
        XCTAssertEqual(model.heard, [])
    }

    // MARK: - A menu and a session

    /// A context menu holding an item, a picker of `options` and another item, as a host mounts it.
    private static func menu(options: [String], selectedIndex: Int, version: Int) throws -> MountedElement {
        let runtime = HostRuntime.still()
        var picker = HostPatch(id: .named("size"), type: .menuPicker)
        picker.properties = [
            .options: .strings(options), .selectedIndex: selectedIndex.memberValue, .optionsVersion: version.memberValue,
        ]
        var menu = HostPatch(id: .named("menu"), type: .contextMenu)
        menu.children = .arranged([
            HostPatch(id: .named("before"), type: .menuItem), picker, HostPatch(id: .named("after"), type: .menuItem),
        ])
        var root = HostPatch(id: .named("root"), type: .text)
        root.children = .arranged([menu])
        runtime.tree.apply(root, complete: true)
        kept.append(runtime)
        return try XCTUnwrap(runtime.tree.root?.first(id: .named("menu")))
    }

    /// A session showing a context menu with a picker of `captions`' items, `tagged` giving each item its own value
    /// behind the same words.
    private static func session(_ captions: [String], tagged: Bool = false) -> (Shelf, HostRuntime) {
        let model = Shelf(items: captions.enumerated().map { tagged ? "\($1)#\($0)" : $1 })
        shelf = model
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        Renderer.shared.setApplication(ShelfApplication())
        let clock = WoundClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        clock.time += 16
        runtime.displayCycle.frame(now: clock.time)
        runtime.pump.turn()
        return (model, runtime)
    }

    /// The rows of the session's picker, as its menu stands now.
    private static func rows(in runtime: HostRuntime) throws -> [MenuEntry] {
        let menu = try XCTUnwrap(runtime.tree.root?.first(type: .contextMenu))
        let group = try XCTUnwrap(MenuEntry.entries(of: menu).first { $0.kind == .choices })
        return group.entries
    }

    private static var kept: [HostRuntime] = []
}

/// The items a picker chooses from, the one picked, what its handler heard, and whether it stands and can be chosen
/// from.
@MainActor
private final class Shelf {
    @State var items: [String]
    @State var picked: String?
    @State var enabled = true
    @State var shown = true
    var heard: [String?] = []

    init(items: [String]) {
        _items = State(wrappedValue: items)
    }
}

@MainActor private var shelf = Shelf(items: [])

private struct ShelfApplication: Application {
    var body: some Scene { WindowGroup { ShelfPage() } }
}

private struct ShelfPage: View {
    var body: some View {
        let model = shelf
        if model.shown {
            Text("Draft").contextMenu {
                Picker(model.items, selection: model.$picked) { $0.split(separator: "#").first.map(String.init) ?? $0 }
                    .onSelectionChanged { model.heard.append(model.picked) }
                    .isEnabled(model.enabled)
            }
        } else {
            Text("Gone")
        }
    }
}
