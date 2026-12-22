// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A stack a window under test shows, declaring what stands around it.
private protocol StackPage: View {
    init()
}

/// Its pages, `root` the first.
@MainActor
private func stack(_ root: some View = Text("Root")) -> NavigationStack {
    NavigationStack(State(wrappedValue: [Int]()).projectedValue) { root } destination: { number in Text("Page \(number)") }
}

private struct Bare: StackPage {
    var body: some View { stack() }
}

private struct Framed: StackPage {
    var body: some View {
        stack().safeAreaInset(edge: .start) { Text("Rail") }.safeAreaInset(edge: .top) { Text("Banner") }
    }
}

private struct Hidden: StackPage {
    var body: some View { stack().safeAreaInset(edge: .top) { Text("Banner").isVisible(false) } }
}

private struct Inside: StackPage {
    var body: some View { stack(Text("Root").safeAreaInset(edge: .top) { Text("Banner") }) }
}

private struct StackApplication<Page: StackPage>: Application {
    var body: some Scene { WindowGroup { Page() } }
}

/// Where an arrangement's own insets stand, and the room they leave it.
@MainActor
final class ArrangementPlacesTests: XCTestCase {
    /// A window 400 by 800 under a status bar 60 deep, a home indicator 30 deep at its foot.
    private let space = LayoutSpace(
        whole: Rect(x: 0, y: 0, width: 400, height: 800), safe: Rect(x: 0, y: 60, width: 400, height: 710),
        ground: Rect(x: 0, y: 0, width: 400, height: 800))

    private var runtimes: [HostRuntime] = []

    /// The stack a window of `page` shows.
    private func stack<Page: StackPage>(of page: Page.Type) throws -> MountedElement {
        StackApplication<Page>.register()
        let runtime = HostRuntime(
            clock: WoundClock(), reducesMotion: { true }, makeNative: { _ in NoView() }, log: { XCTFail($0) })
        runtimes.append(runtime)
        runtime.connectWindow()
        runtime.pump.turn()
        return try XCTUnwrap(runtime.tree.root?.first(type: .navigationStack))
    }

    /// Twenty deep, a rail 100 wide, a hidden view nothing.
    private func measure(_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size {
        view.first(type: .text)?.value(.text)?.string == "Rail"
            ? Size(width: 100, height: height ?? 0) : Size(width: width ?? 0, height: 20)
    }

    /// AN ARRANGEMENT STANDS CLEAR OF ITS INSETS, the last written outermost: past one nothing more covers it, and on a
    /// side none stands on it reaches the room's own edge under what covers that.
    func testAnArrangementStandsBetweenItsInsets() throws {
        let placed = try XCTUnwrap(try stack(of: Framed.self).arrangementPlaces(in: space, measure: measure))
        XCTAssertEqual(placed.insets.map(\.frame), [
            Rect(x: 0, y: 60, width: 400, height: 20), Rect(x: 0, y: 80, width: 100, height: 690),
        ], "the banner across the top, the rail beside the pages under it")
        XCTAssertEqual(placed.space.whole, Rect(x: 100, y: 80, width: 300, height: 720), "down to the window's foot")
        XCTAssertEqual(placed.space.safe, Rect(x: 100, y: 80, width: 300, height: 690), "clear of the home indicator")
        let size = try stack(of: Framed.self).arrangementSize(width: 400, height: nil, measure: measure) { width, _ in
            Size(width: width ?? 0, height: 300)
        }
        XCTAssertEqual(size, Size(width: 400, height: 320), "its pages in what they leave across, the banner over them")
    }

    /// AN ARRANGEMENT READS AS THE APPLICATION'S LANGUAGE DOES: in one read right to left its rail at the start stands on
    /// the right, its pages beside it.
    func testAnArrangementsRailStandsWhereItsLanguageStarts() throws {
        let framed = try stack(of: Framed.self)
        let core = try XCTUnwrap(runtimes.last?.core)
        let leftToRight = try XCTUnwrap(HostUserLocale(words: ["en-GB", "Europe/London", "1", "1", "1", "0"]))
        core.setUserLocale(try XCTUnwrap(HostUserLocale(words: ["he-IL", "Asia/Jerusalem", "1", "0", "1", "1"])))
        defer { core.setUserLocale(leftToRight) }

        let placed = try XCTUnwrap(framed.arrangementPlaces(in: space, measure: measure))
        XCTAssertEqual(placed.insets.map(\.frame), [
            Rect(x: 0, y: 60, width: 400, height: 20), Rect(x: 300, y: 80, width: 100, height: 690),
        ])
        XCTAssertEqual(placed.space.safe, Rect(x: 0, y: 80, width: 300, height: 690))
        XCTAssertEqual(framed.arrangementSides.map(\.side), [.top, .right])
    }

    /// AN INSET WHOSE VIEW IS HIDDEN LEAVES THE ARRANGEMENT ITS WHOLE ROOM, under the status bar again.
    func testAHiddenInsetLeavesTheWholeRoom() throws {
        let placed = try XCTUnwrap(try stack(of: Hidden.self).arrangementPlaces(in: space, measure: measure))
        XCTAssertEqual(placed.space, space)
    }

    /// ONLY AN ARRANGEMENT HOLDS INSETS AROUND IT: one with none has no places, and a page's content wears its own.
    func testOnlyAnArrangementHoldsInsetsAroundIt() throws {
        XCTAssertNil(try stack(of: Bare.self).arrangementPlaces(in: space, measure: measure))
        XCTAssertTrue(try stack(of: Inside.self).arrangementInsets.isEmpty, "the page's own")
    }
}
