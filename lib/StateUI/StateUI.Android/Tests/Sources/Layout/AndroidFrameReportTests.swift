// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import StateUIConformance
import XCTest

/// Where a view stands, as its handler hears it. A test's root stands in no window, so each layout is told as the
/// window's layout listener tells it - except where the window's own frames and traversals are what a test proves.
final class AndroidFrameReportTests: XCTestCase {
    static var allTests: [(String, (AndroidFrameReportTests) -> () throws -> Void)] {
        [
            ("testAViewSaysNothingBeforeItIsLaidOut", testAViewSaysNothingBeforeItIsLaidOut),
            ("testAViewThatJoinsSaysNothingBeforeItIsLaidOut", testAViewThatJoinsSaysNothingBeforeItIsLaidOut),
            ("testAViewInAListSaysWhereItStandsOnceTheListMoved", testAViewInAListSaysWhereItStandsOnceTheListMoved),
            ("testAPressedRowOfAListStandsWhereItIsLaidOut", testAPressedRowOfAListStandsWhereItIsLaidOut),
            ("testAPressedViewInAScrollerStandsWhereItIsLaidOut", testAPressedViewInAScrollerStandsWhereItIsLaidOut),
            ("testARoomAndroidNarrowedPlacesItsLayoutBeforeItIsDrawn", testARoomAndroidNarrowedPlacesItsLayoutBeforeItIsDrawn),
            ("testAViewKeepsItsSizeWhereverItStands", testAViewKeepsItsSizeWhereverItStands),
        ]
    }

    /// A view is never narrower nor shorter than its size in whole pixels wherever it stands: each edge goes outward
    /// to a whole pixel - a label a pixel narrower than it measured breaks its last word onto a line nobody sees.
    func testAViewKeepsItsSizeWhereverItStands() {
        onMainActor {
            let view = AndroidSeparatorView()
            let (width, height) = (Int32((47.3 * view.density).rounded(.up)), Int32((13.7 * view.density).rounded(.up)))
            for step in 0..<20 {
                let x = Double(step) * 0.05
                view.layout(Rect(x: x, y: x, width: 47.3, height: 13.7))
                XCTAssertGreaterThanOrEqual(Java.callInt(view.outermost, JavaAPI.getWidth), width, "at \(x)")
                XCTAssertGreaterThanOrEqual(Java.callInt(view.outermost, JavaAPI.getHeight), height, "at \(x)")
            }
        }
    }

    /// A view says nothing of where it stands before a layout places it: the first report its handler hears is
    /// where it is laid out.
    func testAViewSaysNothingBeforeItIsLaidOut() {
        onMainActor {
            let heard = Received<[Double]>()
            let host = AndroidRuntime.running {
                VStack {
                    Rectangle()
                        .fill(.steelBlue)
                        .width(120)
                        .height(60)
                        .hearsLayoutFrame { heard.values.append($0) }
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            host.runtime.frames.laidOut()
            host.frame()
            host.layOut()
            host.runtime.frames.laidOut()
            host.frame()
            host.settle { !heard.values.isEmpty }

            XCTAssertEqual(heard.values.first.map { Array($0.prefix(4)) }, [0, 0, 120, 60])
        }
    }

    /// A view that joins a shown page says nothing before its layout either: a display frame comes before the
    /// layout pass that places it.
    func testAViewThatJoinsSaysNothingBeforeItIsLaidOut() {
        onMainActor {
            let heard = Received<[Double]>()
            let shown = State(wrappedValue: false)
            let host = AndroidRuntime.running {
                VStack {
                    Text("above").height(20)
                    if shown.wrappedValue {
                        Rectangle()
                            .fill(.steelBlue)
                            .width(120)
                            .height(60)
                            .hearsLayoutFrame { heard.values.append($0) }
                    }
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()
            shown.wrappedValue = true
            host.runtime.pump.turn()
            host.runtime.frames.laidOut()
            host.frame()
            host.layOut()
            host.runtime.frames.laidOut()
            host.frame()
            host.settle { heard.values.count >= 2 || heard.values.first?[2] == 120 }

            XCTAssertEqual(heard.values.first.map { Array($0.prefix(4)) }, [0, 20, 120, 60])
        }
    }

    /// A list's scroll moves its rows with no layout: a view in a row says where it stands once the list moved - by
    /// less than a row, so no row coming into view lays anything out. In the activity's window, on the display's
    /// frames, the list alone telling it: the driver's root has no window listener.
    func testAViewInAListSaysWhereItStandsOnceTheListMoved() throws {
        try onMainActor {
            let heard = Received<[Double]>()
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: false) {
                VStack {
                    ItemsView(0..<100) { item in
                        Rectangle()
                            .fill(item == 2 ? .firebrick : .steelBlue)
                            .width(120)
                            .height(60)
                            .hearsLayoutFrame { if item == 2 { heard.values.append($0) } }
                    }
                    .width(200).height(300)
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            Self.settleInTheWindow(host) { !heard.values.isEmpty }
            let before = try XCTUnwrap(heard.values.last)
            let list = try XCTUnwrap(host.views(AndroidItemsView.self).first)

            list.scrollForTesting(to: Point(x: 0, y: 30))
            Self.settleInTheWindow(host) { heard.values.last?[5] != before[5] }

            let after = try XCTUnwrap(heard.values.last)
            XCTAssertEqual(after[5], before[5] - 30, "30 higher in its window")
            XCTAssertEqual(Array(after.prefix(4)), Array(before.prefix(4)), "where it was in its cell")
        }
    }

    /// A VIEW A PRESS MOVES STANDS WHERE IT IS LAID OUT in its scroller, under an inset and in the scroller's padding too.
    func testAPressedViewInAScrollerStandsWhereItIsLaidOut() throws {
        try onMainActor {
            for several in [false, true] {
                let driver = AndroidDriver()
                let tree = driver.start(clock: nil, reducesMotion: true) {
                    Grid {
                        ScrollView {
                            Rectangle().fill(.red).height(900)
                                .interaction(.press(values: .translation) {
                                    _ in PresentationOffset(
                                        translation: Point(x: 8, y: 0))
                                })
                                .id("row")
                            if several { Text("Last").height(40) }
                        }
                        .padding(12)
                        .id("scroll")
                    }
                    .ignoresSafeArea(.top)
                    .safeAreaInset(edge: .top) {
                        Text("Heading").height(35)
                    }
                    .width(240).height(160)
                }
                defer { driver.close() }
                let host = try XCTUnwrap(driver.runtime)
                let row = try XCTUnwrap(tree.root?.first(id: .named("row")))
                let scroll = try XCTUnwrap(tree.root?.first(id: .named("scroll")))

                Self.settleInTheWindow(host) {
                    guard let a = row.native.cornerAsDrawn,
                          let b = scroll.native.cornerAsDrawn else {
                        return false
                    }
                    return a.y - b.y > 45
                }

                let before = try XCTUnwrap(row.native.frameNumbers())
                let top = try XCTUnwrap(scroll.native.cornerAsDrawn)
                XCTAssertEqual(before[5] - top.y, 47, accuracy: 1)

                row.hear(.press(.began,
                    at: Point(x: 50, y: 20),
                    size: Size(width: before[2], height: before[3]),
                    byFinger: true), in: host.runtime)

                Self.settleInTheWindow(host) {
                    row.drawingTransform.translationX == 8
                }
                XCTAssertEqual(row.drawingTransform.translationX, 8)
                let after = try XCTUnwrap(row.native.frameNumbers())
                XCTAssertEqual(after[5], before[5], accuracy: 1,
                               "the scroller lost its document, several \(several)")
                XCTAssertEqual(after[4], before[4], accuracy: 1, "what the press moved was taken for its place")
            }
        }
    }

    /// A ROW THAT GIVES UNDER THE FINGER STANDS WHERE IT IS LAID OUT in its list, all the while it is pressed.
    func testAPressedRowOfAListStandsWhereItIsLaidOut() throws {
        try onMainActor {
            let driver = AndroidDriver()
            let tree = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    ItemsView(0..<100) { item in
                        Rectangle().fill(.steelBlue).width(120).height(60)
                            .interaction(.press(values: .translation) { _ in PresentationOffset(translation: Point(x: 8, y: 0)) })
                    }
                    .width(200).height(300)
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            let third = { tree.root?.first(type: .itemsView)?.children.dropFirst(2).first }
            Self.settleInTheWindow(host) { third()?.native.frameNumbers() != nil }
            let row = try XCTUnwrap(third())
            let before = try XCTUnwrap(row.native.frameNumbers())
            row.hear(.press(.began, at: Point(x: 60, y: 30), size: Size(width: 120, height: 60), byFinger: true), in: host.runtime)
            Self.settleInTheWindow(host) { row.drawingTransform.translationX == 8 }
            XCTAssertEqual(row.drawingTransform.translationX, 8, "the press moved nothing")
            let after = try XCTUnwrap(row.native.frameNumbers())
            XCTAssertEqual(after[5], before[5], "a pressed row left its place")
            XCTAssertEqual(after[4], before[4], accuracy: 1, "what the press moved was taken for its place")
        }
    }

    /// A room Android alone narrowed places its layout in the frame that measured it: what reads a frame says where
    /// it stands before that frame is drawn, and what that moves is laid out again - not a display frame later.
    func testARoomAndroidNarrowedPlacesItsLayoutBeforeItIsDrawn() {
        onMainActor {
            let host = AndroidRuntime.running {
                Layout([0], parameters: State(wrappedValue: 0.0).projectedValue) { _ in
                    Rectangle()
                        .fill(.red)
                } placements: { context, _ in
                    [Placement(Rect(x: context.bounds.width / 2 - 10, y: 0, width: 20, height: 20))]
                }
            }
            host.followDrawing()
            let middle = { (host.views(AndroidGridView.self).first?.frame).map { $0.x + $0.width / 2 } }
            host.layOut(width: 1080, height: 1920)
            host.settle {
                host.runtime.frames.laidOut()
                host.frame()
                host.layOut(width: 1080, height: 1920)
                return middle() == 540
            }

            host.layOut(width: 880, height: 1920)
            host.runtime.frames.laidOut()
            host.drawn()

            XCTAssertEqual(middle(), 440, "in the middle of the new width")
        }
    }

    /// Runs the window's messages - its traversals, the display's frames - and the host's turns until `done` holds.
    @MainActor
    private static func settleInTheWindow(_ host: AndroidRuntime, until done: () -> Bool) {
        for _ in 0..<150 {
            guard !done() else { break }
            TestWindow.run(for: 10)
            host.runtime.pump.turn()
        }
    }
}
