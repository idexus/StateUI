// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import XCTest

/// What the library said, as a test hears it.
private final class Said: @unchecked Sendable {
    var complaints: [Complaint] = []
    var emptyViewports: [String] { complaints.filter { $0.code == .emptyViewport }.map(\.message) }
}

final class AndroidItemsViewTests: XCTestCase {
    static var allTests: [(String, (AndroidItemsViewTests) -> () throws -> Void)] {
        [
            ("testAGridKeepsItsLastItemWhenARailTakesAColumn", testAGridKeepsItsLastItemWhenARailTakesAColumn),
            ("testAGridLeftAtItsEndThisMomentStaysThere", testAGridLeftAtItsEndThisMomentStaysThere),
            ("testAListCutsItsRowsAtItsEdges", testAListCutsItsRowsAtItsEdges),
            ("testAScrollToAnItemJustComeGlidesThere", testAScrollToAnItemJustComeGlidesThere),
            ("testAListLeavingInAGlideStandsStill", testAListLeavingInAGlideStandsStill),
            ("testAListLaidOutWithNoRoomIsSaidOnce", testAListLaidOutWithNoRoomIsSaidOnce),
        ]
    }

    /// A list with entries that Android lays out with no room says so once the host rests: one in a column with no height of its own, one whose column was given none. A list given its
    /// height says nothing.
    func testAListLaidOutWithNoRoomIsSaidOnce() throws {
        try onMainActor {
            let said = Said()
            Complaints.route(to: { said.complaints.append($0) })
            defer { Complaints.route(to: nil) }
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    Text("Above")
                    ItemsView(0..<5) { Text("Natural \($0)") }
                    VStack { ItemsView(0..<3) { Text("Folded \($0)") } }.height(0)
                    ItemsView(0..<4) { Text("Kept \($0)") }.height(160)
                }
                .width(303)
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            // The test window's traversal is the driver's: nothing draws it, so the host hears no pre-draw
            // (`StateUIDrawing`). The test says it after each settle, as an activity's window does.
            for _ in 0..<20 {
                guard said.emptyViewports.count < 2 else { break }
                Self.settleInTheWindow(host)
                host.runtime.frames.reportLaidOut()
            }
            Self.settleInTheWindow(host)
            XCTAssertEqual(said.emptyViewports.count, 2, "\(said.emptyViewports)")
            XCTAssertTrue(said.emptyViewports.contains { $0.contains("5 entries") }, "the list in a column")
            XCTAssertTrue(said.emptyViewports.contains { $0.contains("3 entries") }, "the list its column gave nought")
            XCTAssertFalse(said.emptyViewports.contains { $0.contains("4 entries") }, "the list given its height")
        }
    }

    /// A list cuts its rows off at its edges, as every platform's list does, though a StateUI layout lets its
    /// children draw past its own: a row scrolled half past the list's top shows nothing over the view above it.
    func testAListCutsItsRowsAtItsEdges() throws {
        try onMainActor {
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: false) {
                VStack {
                    Rectangle()
                        .fill(.white)
                        .width(200)
                        .height(60)
                    ItemsView(0..<100) { _ in
                        Rectangle()
                            .fill(.firebrick)
                            .width(200)
                            .height(60)
                    }
                        .width(200).height(300)
                }
                .spacing(0)
                .alignment(horizontal: .start, vertical: .top)
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            Self.settleInTheWindow(host)
            let list = try XCTUnwrap(host.views(AndroidItemsView.self).first)
            let above = try XCTUnwrap(host.views(AndroidShapeView.self).first)

            list.scrollForTesting(to: Point(x: 0, y: 30))
            Self.settleInTheWindow(host)

            // The first row stands from half the view above's height to half its own into the list.
            let (_, _, width, height) = above.frame
            XCTAssertEqual(Self.color(of: above, at: (width / 2, height * 3 / 4)), 0xFFFF_FFFF,
                           "the view above, not the row past the list's top")
        }
    }

    /// A scroll the program asks for to an item that has just come past the list's end - not laid out yet - glides
    /// there as the recycler glides over a distance, and reaches it: a message sent slides into view, never jumps.
    func testAScrollToAnItemJustComeGlidesThere() throws {
        try onMainActor {
            let numbers = State(wrappedValue: Array(0..<30))
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: false) {
                VStack {
                    Text("Rows")
                    ItemsView(numbers.wrappedValue) { Text("Row \($0)").font(.size(14)).padding(10) }
                        .width(300).height(400)
                }
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            Self.settleInTheWindow(host)
            let list = try XCTUnwrap(host.views(AndroidItemsView.self).first)
            list.scrollForTesting(to: Point(x: 0, y: 10_000))
            Self.settleInTheWindow(host)
            let start = list.standing.offset.y

            numbers.wrappedValue.append(30)
            host.runtime.pump.turn()
            list.scroll(to: try XCTUnwrap(list.holders.entries.sections.first?.items.last), alignment: .end, answering: nil)
            TestWindow.run(for: 50)
            XCTAssertLessThan(list.standing.offset.y, list.standing.reach.y - 1, "on its way, not there at once (from \(start))")

            Self.settleInTheWindow(host)
            XCTAssertEqual(list.standing.offset.y, list.standing.reach.y, accuracy: 1, "at the new item")
            XCTAssertGreaterThan(list.standing.offset.y, start + 1, "moved on to it")
        }
    }

    /// A list whose panel leaves by an effect in the middle of a glide stands still where it is while the panel fades:
    /// it left the tree, and a row it glided to would come empty.
    func testAListLeavingInAGlideStandsStill() throws {
        try onMainActor {
            let shown = State(wrappedValue: true)
            let driver = AndroidDriver()
            // The fade stands on the test's clock, however long the glide's frames take.
            _ = driver.start(clock: DriverClock(), reducesMotion: false) {
                VStack {
                    Text("Above")
                    if shown.wrappedValue {
                        VStack { ItemsView(0..<200) { Text("Row \($0)").height(40) }.width(300).height(400) }
                            .transition(Transition(enter: .identity, exit: .opacity))
                            .motionLaw(.eased(.milliseconds(900), curve: .linear))
                    }
                }
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            Self.settleInTheWindow(host)
            let list = try XCTUnwrap(host.views(AndroidItemsView.self).first)
            list.scroll(to: try XCTUnwrap(list.holders.entries.sections.first?.items.last), alignment: .end, answering: nil)
            TestWindow.run(for: 50)
            XCTAssertGreaterThan(list.standing.offset.y, 0, "on its way")

            shown.wrappedValue = false
            host.runtime.pump.turn()
            let stood = list.standing.offset.y
            for _ in 0..<10 {
                TestWindow.run(for: 20)
                host.runtime.pump.turn()
                XCTAssertEqual(list.standing.offset.y, stood, accuracy: 1, "still while its panel fades")
            }
        }
    }

    /// The color the window shows at `point` of the view's pixels, as ARGB (`TestPixels.colors`).
    @MainActor
    private static func color(of view: AndroidView, at point: (x: Int32, y: Int32)) -> UInt32 {
        Java.frame {
            let shown = Java.callStaticObject(
                AndroidDriver.testPixels, AndroidDriver.pixels, .object(view.reference),
                .object(Java.ints([point.x, point.y])))
            return shown.map { UInt32(bitPattern: Java.intsOf($0).first ?? 0) } ?? 0
        }
    }

    /// Runs the window's messages - its traversals, the display's frames - and the host's turns a while.
    @MainActor
    private static func settleInTheWindow(_ host: AndroidRuntime) {
        for _ in 0..<30 {
            TestWindow.run(for: 10)
            host.runtime.pump.turn()
        }
    }

    /// The user brings a grid to its end and a rail takes a column before the UI thread's next message, on a thread so busy
    /// that the recycler has yet to say what it shows at all: the grid knows what it ends by from the entries it was given.
    func testAGridLeftAtItsEndThisMomentStaysThere() throws {
        try onMainActor {
            let rail = State(wrappedValue: 0.0)
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    ItemsView(0..<60) { Text("Row \($0)").height(44) }
                        .layout(.grid(minimumItemWidth: 90, spacing: 0))
                        .ignoresSafeArea(.start)
                        .safeAreaInset(edge: .start) { Rectangle().fill(.blue).width(rail.wrappedValue) }
                        .width(300).height(220)
                }
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            host.layOut()
            let list = try XCTUnwrap(host.views(AndroidItemsView.self).first)
            let last = try XCTUnwrap(list.holders.entries.sections.first?.items.last)

            list.scrollForTesting(to: Point(x: 0, y: 100_000))
            XCTAssertEqual(list.standing.offset.y, list.standing.reach.y, accuracy: 1, "at its end")
            rail.wrappedValue = 100
            host.runtime.pump.turn()
            host.layOut()
            Self.settleInTheWindow(host)

            XCTAssertNotNil(list.cellForTesting(last)?.shown, "the last item left as the grid lost a column")
            XCTAssertEqual(list.standing.offset.y, list.standing.reach.y, accuracy: 1)
        }
    }

    func testAGridKeepsItsLastItemWhenARailTakesAColumn() throws {
        try onMainActor {
            let rail = State(wrappedValue: 0.0)
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    ItemsView(0..<60) { Text("Row \($0)").height(44) }
                        .layout(.grid(minimumItemWidth: 90, spacing: 0))
                        .ignoresSafeArea(.start)
                        .safeAreaInset(edge: .start) {
                            Rectangle().fill(.blue).width(rail.wrappedValue)
                        }
                        .width(300).height(220)
                }
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            Self.settleInTheWindow(host)
            let list = try XCTUnwrap(host.views(AndroidItemsView.self).first)
            let last = try XCTUnwrap(
                list.holders.entries.sections.first?.items.last)

            list.scrollForTesting(to: Point(x: 0, y: 100_000))
            Self.settleInTheWindow(host)
            XCTAssertNotNil(list.cellForTesting(last)?.shown)
            XCTAssertEqual(list.standing.offset.y,
                           list.standing.reach.y, accuracy: 1)

            rail.wrappedValue = 100
            driver.turn()
            Self.settleInTheWindow(host)

            XCTAssertEqual(list.holders.viewportInsets.left, 100, accuracy: 1)
            XCTAssertNotNil(list.cellForTesting(last)?.shown,
                            "the last item left when the grid lost a column")
            XCTAssertEqual(list.standing.offset.y,
                           list.standing.reach.y, accuracy: 1)
        }
    }
}
