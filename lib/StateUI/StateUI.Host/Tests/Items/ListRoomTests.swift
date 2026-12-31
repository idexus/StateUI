// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// How many entries the list in a column shows, and whether it is hidden or folded by its author, which a test sets.
private enum Column {
    nonisolated(unsafe) static var entries = 3
    nonisolated(unsafe) static var hidden = false
    nonisolated(unsafe) static var folded = false
}

private struct ColumnApplication: Application {
    var body: some Scene { WindowGroup { ColumnPage() } }
}

/// A list standing in a column, as an author writes it with no height of its own.
private struct ColumnPage: View {
    var body: some View {
        VStack {
            Text("Above")
            if Column.folded {
                ItemsView(0..<Column.entries) { Text("\($0)") }.height(0)
            } else {
                ItemsView(0..<Column.entries) { Text("\($0)") }.isVisible(!Column.hidden)
            }
        }
    }
}

/// A scroller still moving: the host is not at rest while it wants frames.
@MainActor
private final class Moving: FramedScroller {
    var wantsFrames = true
    func frame(now: Double) {}
}

/// A toolkit that draws nothing: what the frames serve counts only while a toolkit stands behind the runtime.
@MainActor
private final class Drawing: RuntimeToolkit {
    func presentRendered(touchedChrome: Bool) {}
    func presentFrame(movedChrome: Bool) {}
    func perform(_ call: HostActCall) {}
    func open(link address: String) {}
    func focus(_ element: MountedElement) {}
    func turn(_ toggle: MountedElement) {}
}

/// What the library said, as a test hears it.
private final class Heard: @unchecked Sendable {
    var said: [Complaint] = []
    var emptyViewports: Int { said.filter { $0.code == .emptyViewport }.count }
}

/// A list with entries that its toolkit laid out with no room says so once the host is at rest - on every host, from
/// the one rule the host layer keeps.
@MainActor
final class ListRoomTests: XCTestCase {
    private var runtime: HostRuntime!
    private var holders: ItemHolders!
    private let heard = Heard()
    private let toolkit = Drawing()

    override func setUp() async throws {
        Column.entries = 3
        Column.hidden = false
        Column.folded = false
        heard.said = []
        let heard = heard
        Complaints.route(to: { heard.said.append($0) })
    }

    override func tearDown() async throws {
        Complaints.route(to: nil)
    }

    private func start() throws {
        ColumnApplication.register()
        runtime = HostRuntime.still()
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        holders = ItemHolders(list, in: runtime)
        holders.takeEntries()
    }

    /// The toolkit lays the list out at `width` × `height`, and tells the host layer it laid out.
    private func layOut(width: Double, height: Double) throws {
        try place(width: width, height: height)
        runtime.frames.laidOut()
        runtime.frames.reportLaidOut()
    }

    private func place(width: Double, height: Double) throws {
        let list = try XCTUnwrap(holders.element)
        try XCTUnwrap(list.native as? NoView).frame = [0, 20, width, height, 0, 20, 0, 20]
    }

    /// A list with entries its column gave no height, laid out with the host at rest, is said once, under its code -
    /// and a later layout at the same nought says nothing more.
    func testAListWithEntriesItsColumnGaveNoHeightIsSaidOnce() throws {
        try start()
        try layOut(width: 311, height: 0)
        XCTAssertEqual(heard.emptyViewports, 1, "said once the toolkit laid it out with the host at rest")
        try layOut(width: 311, height: 0)
        XCTAssertEqual(heard.emptyViewports, 1, "and not again while it stands so")
    }

    /// A list laid out with no room while the host still moves says nothing then: the room may come before the
    /// host rests, and then nothing is said at all; a list still with no room once the host rests is said then.
    func testANoughtWhileTheHostMovesIsSaidOnlyWhereItLastsToRest() throws {
        try start()
        let moving = Moving()
        runtime.frames.serve(moving, order: 1)
        try layOut(width: 312, height: 0)
        XCTAssertEqual(heard.emptyViewports, 0, "the host moves: a passing nought")
        try layOut(width: 312, height: 200)
        moving.wantsFrames = false
        runtime.displayCycle.hold()
        XCTAssertEqual(heard.emptyViewports, 0, "the room came before the rest")

        moving.wantsFrames = true
        runtime.frames.serve(moving, order: 1)
        try layOut(width: 313, height: 0)
        XCTAssertEqual(heard.emptyViewports, 0, "moving again")
        moving.wantsFrames = false
        runtime.displayCycle.hold()
        XCTAssertEqual(heard.emptyViewports, 1, "still nought at rest: said then")
    }

    /// Only the toolkit's word that it laid out arms the check: a frame presenting before the toolkit lays out - a
    /// list not yet given its room - says nothing, however long the host rests.
    func testAListTheToolkitHasNotLaidOutIsNotSaid() throws {
        try start()
        try place(width: 314, height: 0)
        runtime.frames.laidOut()
        runtime.displayCycle.hold()
        XCTAssertEqual(heard.emptyViewports, 0)
    }

    /// A list with room, an empty list, a hidden one, one only measured and one its author folded say nothing.
    func testOnlyAListWithEntriesInSightAndRoomGivenByItsParentIsSaid() throws {
        try start()
        try layOut(width: 315, height: 240)
        XCTAssertEqual(heard.emptyViewports, 0, "room to show its entries")

        let list = try XCTUnwrap(holders.element)
        list.measuringOnly = true
        try layOut(width: 316, height: 0)
        XCTAssertEqual(heard.emptyViewports, 0, "a variant only measured stands out of sight")
        list.measuringOnly = false

        Column.entries = 0
        try start()
        try layOut(width: 317, height: 0)
        XCTAssertEqual(heard.emptyViewports, 0, "no entries to show")

        Column.entries = 3
        Column.hidden = true
        try start()
        try layOut(width: 318, height: 0)
        XCTAssertEqual(heard.emptyViewports, 0, "hidden")

        Column.hidden = false
        Column.folded = true
        try start()
        try layOut(width: 319, height: 0)
        XCTAssertEqual(heard.emptyViewports, 0, "folded by its author")
    }
}
