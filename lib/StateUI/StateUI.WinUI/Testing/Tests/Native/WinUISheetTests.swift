// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import StateUIConformance
import XCTest

/// The page beneath the window's sheets, presenting the first and saying where it stands.
private struct SheetsPage: View {
    let log: Received<String>
    let first: State<Bool>
    let second: State<Bool>

    var body: some View {
        let first = self.first
        return VStack {
            Text("beneath")
            Button("Present") { first.wrappedValue = true }
        }
        .loggingPhases(log, as: "beneath")
        .sheet(isPresented: first.projectedValue) { SheetPage(presents: second) }
    }
}

/// A page presented on a sheet, which presents another.
private struct SheetPage: View {
    let presents: State<Bool>

    var body: some View {
        let presents = self.presents
        return VStack {
            Text("on first")
            Button("Another") { presents.wrappedValue = true }
        }
        .pageTitle("first")
        .sheet(isPresented: presents.projectedValue) { Text("on second").pageTitle("second") }
    }
}

final class WinUISheetTests: XCTestCase {
    /// A sheet's card stands as large as its page - here its least, its words few - and one holding a stack, whose
    /// pages come and go, at a dialog's standard size, held within the window.
    func testACardStandsAsLargeAsItsPageAndAStacksAtTheStandardSize() throws {
        try onUIThread {
            @MainActor func card(_ host: WinUIRuntime) throws -> [Double] {
                let sheet = try XCTUnwrap(host.windows.first?.sheetsForTesting.first)
                return try XCTUnwrap(WinUIStrings.read { stateui_winui_read(sheet.handle, "card", $0, $1) })
                    .split(separator: ",").compactMap { Double($0) }
            }
            let host = WinUIRuntime.running {
                Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) { Text("A note") }
            }
            host.settle { (try? card(host))?.first ?? 0 > 0 }
            XCTAssertEqual(try card(host), [320, 184], "its least")

            let stacked = WinUIRuntime.running {
                Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) { Text("Root") } destination: { _ in Text("Next") }
                }
            }
            stacked.settle { (try? card(stacked))?.first ?? 0 > 320 }
            let room = try XCTUnwrap(stacked.window?.content).laidOutFrame
            let standard = try card(stacked)
            XCTAssertEqual(standard[0], min(548, room.width - 96), accuracy: 1, "the standard width within the window")
            XCTAssertEqual(standard[1], min(640, room.height - 96), accuracy: 48, "the standard height within it")
        }
    }

    /// A stack in a sheet brings its bar to the card's head: the top page's title, the way back to the page beneath
    /// and the close button, which takes the sheet away, false onto its state.
    func testAStackInASheetBringsItsBarToTheCard() throws {
        try onUIThread {
            let (shows, path) = (State(wrappedValue: true), State(wrappedValue: [Int]()))
            let host = WinUIRuntime.running {
                Text("Beneath").sheet(isPresented: shows.projectedValue) {
                    NavigationStack(path.projectedValue) {
                        Text("Root").pageTitle("Root")
                    } destination: { number in
                        Text("Page \(number)").pageTitle("Pushed")
                    }
                }
            }
            let window = try XCTUnwrap(host.window)
            host.settle { stateui_winui_window_sheets(window.handle) == 1 }
            let sheet = try XCTUnwrap(host.windows.first?.sheetsForTesting.first)
            @MainActor func head(_ what: String) -> String? { WinUIStrings.read { stateui_winui_read(sheet.handle, what, $0, $1) } }
            XCTAssertEqual(head("title"), "Root")
            XCTAssertEqual(head("back"), "0", "no way back from the root")
            XCTAssertEqual(head("close"), "1")

            path.wrappedValue = [1]
            host.settle { head("title") == "Pushed" }
            XCTAssertEqual(head("back"), "1")

            sheet.chose(-1)
            host.settle { path.wrappedValue.isEmpty }
            XCTAssertEqual(path.wrappedValue, [], "back to the root")

            sheet.chose(-2)
            host.settle { stateui_winui_window_sheets(window.handle) == 0 }
            XCTAssertFalse(shows.wrappedValue, "the sheet closed")
        }
    }

    /// A sheet beneath another given another page comes over it: the sheets from the change up leave and come again,
    /// each holding its page - which the sheet it leaves lets go of at once.
    func testASheetGivenAnotherPageComesOverTheOthersHoldingItsPage() throws {
        try onUIThread {
            let (note, shows) = (State<Int?>(wrappedValue: 1), State(wrappedValue: false))
            let host = WinUIRuntime.running {
                VStack {
                    Text("Notes").sheet(item: note.projectedValue) { number in Text("Sheet \(number)").pageTitle("Sheet \(number)") }
                    Text("More").sheet(isPresented: shows.projectedValue) { Text("Sheet 2").pageTitle("Sheet 2") }
                }
            }
            let window = try XCTUnwrap(host.window)
            host.settle { stateui_winui_window_sheets(window.handle) == 1 }
            shows.wrappedValue = true
            host.settle { stateui_winui_window_sheets(window.handle) == 2 }

            note.wrappedValue = 3
            let read = { (sheet: WinUISheetView, what: String) in
                WinUIStrings.read { stateui_winui_read(sheet.handle, what, $0, $1) }
            }
            let sheets = { host.windows.first?.sheetsForTesting ?? [] }
            host.settle { host.views(WinUITextView.self).contains { $0.text == "Sheet 3" } }
            host.settle { false }

            XCTAssertEqual(stateui_winui_window_sheets(window.handle), 2)
            XCTAssertEqual(sheets().compactMap { read($0, "page") }, ["1", "1"], "a sheet come again holds its page")
        }
    }

    /// Escape takes the top sheet away and the way back of a sheet with none of its own takes it away too: each
    /// writes false onto its state, and the page beneath shows again.
    func testEscapeAndTheWayBackTakeTheTopSheetAway() throws {
        try onUIThread {
            let (first, second, log) = (State(wrappedValue: false), State(wrappedValue: false), Received<String>())
            let host = WinUIRuntime.running { SheetsPage(log: log, first: first, second: second) }
            let window = try XCTUnwrap(host.window)
            try XCTUnwrap(host.views(WinUIButtonView.self).first).invoke()
            host.settle { stateui_winui_window_sheets(window.handle) == 1 }
            try XCTUnwrap(host.views(WinUIButtonView.self).last).invoke()
            host.settle { stateui_winui_window_sheets(window.handle) == 2 }

            window.titleBar.chose(-3)
            host.settle { stateui_winui_window_sheets(window.handle) == 1 }
            XCTAssertEqual(stateui_winui_window_sheets(window.handle), 1, "Escape took the top away")
            XCTAssertEqual([first.wrappedValue, second.wrappedValue], [true, false])

            window.titleBar.chose(-1)
            host.settle { stateui_winui_window_sheets(window.handle) == 0 }
            XCTAssertEqual(stateui_winui_window_sheets(window.handle), 0, "the way back took the last away")
            XCTAssertFalse(first.wrappedValue)
            XCTAssertEqual(Array(log.values.suffix(2)), ["beneath appearing", "beneath navigatedTo"], "shown again, as a move")
        }
    }

    /// A search on the bar a stack in a sheet brings stands on the card's head, as it stands on a window's bar.
    func testAStacksSearchStandsOnItsSheetsHead() throws {
        try onUIThread {
            let (shows, query) = (State(wrappedValue: true), State(wrappedValue: ""))
            let host = WinUIRuntime.running {
                Text("Beneath").sheet(isPresented: shows.projectedValue) {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Root").pageTitle("Root").toolbar { SearchField(query.projectedValue).id("search") }
                    } destination: { _ in Text("Next") }
                }
            }
            let window = try XCTUnwrap(host.window)
            host.settle { stateui_winui_window_sheets(window.handle) == 1 }
            let search = try XCTUnwrap(host.view(id: .named("search")))
            host.settle { stateui_winui_is_loaded(search.handle) }
            XCTAssertTrue(stateui_winui_is_loaded(search.handle), "the search stands on the sheet")
            XCTAssertGreaterThan(search.laidOutFrame.width, 100)
        }
    }

    /// Columns in a sheet with no stack show no top bar, so an action there takes no shortcut; a stack brings it both.
    func testColumnsInASheetWithNoStackOfferNoShortcut() throws {
        try onUIThread {
            let bare = State(wrappedValue: true)
            let host = WinUIRuntime.running {
                Text("Under").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                    SidebarView {
                        Text("Folders")
                    } detail: {
                        if bare.wrappedValue {
                            Text("Draft").toolbar { Button("Save") {}.keyboardShortcut("s") }
                        } else {
                            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                                Text("Draft").toolbar { Button("Save") {}.keyboardShortcut("s") }
                            } destination: { _ in
                                Text("Next")
                            }
                        }
                    }
                }
            }
            let window = try XCTUnwrap(host.runtime.tree.root?.first(type: .window))
            host.settle { host.runtime.tree.presentedSheets(in: window).count == 1 }
            XCTAssertNil(KeyboardShortcuts.target(of: KeyboardShortcut("s"), under: window), "no bar shows it")

            bare.wrappedValue = false
            host.settle { KeyboardShortcuts.target(of: KeyboardShortcut("s"), under: window) != nil }
            XCTAssertNotNil(KeyboardShortcuts.target(of: KeyboardShortcut("s"), under: window), "a stack brings the bar it stands on")
        }
    }
}
