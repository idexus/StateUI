// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import StateUIConformance
import XCTest

@MainActor
final class AppKitFrameTests: XCTestCase {
    /// Turns the host until `done` holds: its jobs, its pump, and a display frame each turn.
    @MainActor
    private func settle(_ host: AppKitRuntime, until done: () -> Bool) {
        for _ in 0..<150 {
            guard !done() else { break }
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
            host.runtime.pump.turn()
            host.displayFrameForTesting()
        }
    }

    func testVisiblePartMovesThroughTwoScrollers() throws {
        var frames: FrameSet<String>?
        let host = AppKitRuntime.running {
            VStack {
                ScrollView {
                    VStack {
                        ScrollView {
                            VStack {
                                Rectangle().height(80).frameKey("port")
                                Rectangle().height(300)
                            }.spacing(0)
                        }.height(120).id("inner")
                        Rectangle().height(300)
                    }.spacing(0)
                }.height(180).id("outer")
            }.onFramesChanged(for: String.self) { frames = $0 }
        }
        defer { host.finish() }
        settle(host) { frames?.visible("port") != nil }
        let first = try XCTUnwrap(frames)
        let y = try XCTUnwrap(first["port"]?.y)
        var moved = 0.0
        for id in ["inner", "outer"] {
            let item = try XCTUnwrap(host.runtime.tree.root?.first(id: .named(id)))
            let scroll = try XCTUnwrap((item.native as? AppKitElement)?.view as? NSScrollView)
            scroll.contentView.scroll(to: NSPoint(x: 0, y: 20))
            scroll.reflectScrolledClipView(scroll.contentView)
            moved += 20
            settle(host) { frames?["port"]?.y == y - moved }
            XCTAssertEqual(frames?["port"]?.y, y - moved)
            XCTAssertEqual(frames?.visible("port")?.height, 80 - moved)
        }
        XCTAssertFalse(try XCTUnwrap(frames).contains(Point(x: 1, y: y + 50), in: "port"))
    }

    func testFrameCollectionTracksClippingAndRemoval() throws {
        let shows = State(wrappedValue: true)
        var reports: [FrameSet<String>] = []
        let host = AppKitRuntime.running {
            VStack {
                if shows.wrappedValue {
                    ZStack {
                        Rectangle().width(120).height(48).frameKey("target")
                    }.width(60).height(48).clipsContent(true)
                }
                Text("Control")
            }.onFramesChanged(for: String.self) { reports.append($0) }
        }
        defer { host.finish() }
        settle(host) { reports.last?.visible("target") != nil }
        let first = try XCTUnwrap(reports.last)
        XCTAssertEqual(first.visible("target")?.width, 60)
        shows.wrappedValue = false
        settle(host) { reports.last?["target"] == nil }
        XCTAssertNil(reports.last?["target"])
        XCTAssertGreaterThan(try XCTUnwrap(reports.last?.revision), first.revision)
    }

    /// A view says nothing of where it stands before a layout places it: the first report its handler hears is
    /// where it is laid out.
    @MainActor
    func testAViewSaysNothingBeforeItIsLaidOut() {
        let heard = Received<[Double]>()
        let host = AppKitRuntime.running {
            VStack {
                Rectangle()
                    .fill(.steelBlue)
                    .width(120)
                    .height(60)
                    .hearsLayoutFrame { heard.values.append($0) }
            }
            .alignment(horizontal: .start, vertical: .top)
        }
        defer { host.finish() }
        settle(host) { !heard.values.isEmpty }

        XCTAssertEqual(heard.values.first.map { Array($0.prefix(4)) }, [0, 0, 120, 60])
    }

    /// A view that joins a shown page says nothing before its layout either: a display frame comes before the
    /// layout pass that places it.
    @MainActor
    func testAViewThatJoinsSaysNothingBeforeItIsLaidOut() {
        let heard = Received<[Double]>()
        let shown = State(wrappedValue: false)
        let host = AppKitRuntime.running {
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
        defer { host.finish() }
        shown.wrappedValue = true
        settle(host) { heard.values.count >= 2 || heard.values.first?[2] == 120 }

        XCTAssertEqual(heard.values.first.map { Array($0.prefix(4)) }, [0, 20, 120, 60])
    }

    /// A view on a sheet says where it stands as the sheet is laid out, before it draws, as on a window: the sheet's
    /// root is a window's, so what the report changes draws in the same frame.
    @MainActor
    func testAViewOnASheetSaysWhereItStandsAsTheSheetIsLaidOut() throws {
        let heard = Received<[Double]>()
        let shows = State(wrappedValue: true)
        let host = AppKitRuntime.running {
            Text("home").sheet(isPresented: shows.projectedValue) {
                VStack {
                    Rectangle()
                        .fill(.steelBlue)
                        .width(120)
                        .height(60)
                        .hearsLayoutFrame { heard.values.append($0) }
                }
                .alignment(horizontal: .start, vertical: .top)
            }
        }
        defer { host.finish() }
        let sheet = try XCTUnwrap(host.windowsForTesting.first?.modals.first?.window?.contentView)

        sheet.layoutSubtreeIfNeeded()

        XCTAssertTrue(sheet is AppKitWindowContentView, "the sheet's root is a window's")
        XCTAssertEqual(heard.values.first.map { Array($0.prefix(4)) }, [0, 0, 120, 60], "said as it is laid out")
    }

    /// A list's scroll moves its rows with no layout: a view in a row says where it stands once the list moved - by
    /// less than a row, so no row coming into view lays anything out.
    @MainActor
    func testAViewInAListSaysWhereItStandsOnceTheListMoved() throws {
        let heard = Received<[Double]>()
        let host = AppKitRuntime.running {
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
        defer { host.finish() }
        settle(host) { !heard.values.isEmpty }
        let before = try XCTUnwrap(heard.values.last)
        let scroller = try XCTUnwrap(host.nativeViews(AppKitItemsView.self).first?.collection.enclosingScrollView)

        scroller.contentView.scroll(to: NSPoint(x: 0, y: 30))
        scroller.reflectScrolledClipView(scroller.contentView)
        settle(host) { heard.values.last?[5] != before[5] }

        let after = try XCTUnwrap(heard.values.last)
        XCTAssertEqual(after[5], before[5] - 30, "30 higher in its window")
        XCTAssertEqual(Array(after.prefix(4)), Array(before.prefix(4)), "where it was in its cell")
    }

    /// A sidebar view's pane its sidebar view alone resized - the divider moving, as each frame of the sidebar's slide
    /// moves it - lets what reads a frame in it say where it stands in that layout pass, before the window draws: no
    /// display frame comes between.
    @MainActor
    func testAViewInAPaneTheSidebarViewResizedSaysWhereItStandsInThatPass() throws {
        let heard = Received<[Double]>()
        let shown = State(wrappedValue: true)
        let host = AppKitRuntime.running {
            SidebarView {
                Text("Menu")
            } detail: {
                Rectangle()
                    .fill(.steelBlue)
                    .hearsLayoutFrame { heard.values.append($0) }
            }
            .showsSidebar(shown.projectedValue)
        }
        defer { host.finish() }
        let split = try XCTUnwrap(host.nativeViews(AppKitSidebarView.self).first)
        settle(host) { split.isEffectivelyPresentedForTesting && !heard.values.isEmpty }
        host.displayFrameForTesting()
        let before = try XCTUnwrap(heard.values.last?[2])
        let divider = split.splitController.splitViewItems[0].viewController.view.frame.maxX

        split.splitController.splitView.setPosition(divider + 40, ofDividerAt: 0)
        split.splitController.splitView.layoutSubtreeIfNeeded()

        XCTAssertLessThan(try XCTUnwrap(heard.values.last?[2]), before, "said in the pass that narrowed it")
    }

    @MainActor
    func testFrameReportUsesParentWindowAndSafeAreaCoordinates() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var patch = HostPatch(id: .named("measured"), type: .text)
        patch.properties = [.text: .string("Measured")]
        host.applyForTesting(patch)
        let node = try XCTUnwrap(host.rootElementForTesting)
        let measured = try XCTUnwrap(node.view)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
            styleMask: .borderless,
            backing: .buffered,
            defer: false)
        let root = InsetFrameRoot(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        window.contentView = root
        let parent = FlippedFrameView(frame: NSRect(x: 25, y: 30, width: 300, height: 200))
        root.addSubview(parent)
        parent.addSubview(measured)
        measured.frame = NSRect(x: 10, y: 20, width: 100, height: 40)

        XCTAssertEqual(node.frameNumbers(), [10, 20, 100, 40, 35, 50, 30, 40])
    }

    @MainActor
    func testAnAncestorMoveQueuesAFrameReportForAStationaryChild() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(HostPatch(id: .named("measured"), type: .text))
        let node = try XCTUnwrap(host.rootElementForTesting)
        node.element.readFrame(as: ViewFrameReads(layout: true))
        node.viewFrameReadersChanged()
        let measured = try XCTUnwrap(node.view)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
            styleMask: .borderless,
            backing: .buffered,
            defer: false)
        let root = FlippedFrameView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        window.contentView = root
        let parent = FlippedFrameView(frame: NSRect(x: 20, y: 20, width: 200, height: 100))
        root.addSubview(parent)
        parent.addSubview(measured)
        measured.frame = NSRect(x: 5, y: 6, width: 40, height: 20)
        host.displayFrameForTesting()

        parent.frame.origin.y = 70
        XCTAssertTrue(host.runtime.frames.wantsFrames, "moving an ancestor asks the display's frame for a report")
        let values = try XCTUnwrap(node.frameNumbers())
        XCTAssertEqual(Array(values.prefix(4)), [5, 6, 40, 20])
        XCTAssertEqual(Array(values[4..<6]), [25, 76])
    }

    /// A CARD A PROGRAM CARRIES IS READ WHERE THE FRAME DRAWS IT, on each frame of its way: never the frame's before.
    @MainActor
    func testACardAProgramCarriesIsReadOnTheFrameThatDrawsIt() throws {
        var now = 0.0
        let (turn, read) = (State(wrappedValue: 0.0), Received<Rect>())
        let host = AppKitRuntime.running(clock: { now }) {
            VStack {
                Layout([0], parameters: turn.projectedValue) { _ in
                    Rectangle().samples(\.presentationFrame[in: .global]) { read.values.append($0) }.id("card")
                } placements: { _, at in [Placement(Rect(x: at * 160, y: 0, width: 40, height: 40))] }
                .width(240).height(60)
            }
            .motionLaw(.eased(.milliseconds(320), curve: .linear), for: turn.projectedValue)
        }
        defer { host.finish() }
        let content = try XCTUnwrap(host.windowsForTesting.first?.window?.contentView)
        func frame() {
            now += 16
            host.displayFrameForTesting()
            content.layoutSubtreeIfNeeded()
        }
        for _ in 0..<4 { frame() }
        turn.wrappedValue = 1
        host.runtime.pump.turn()
        let (rested, standing) = (read.values.count, try XCTUnwrap(read.values.last))
        var (behind, gone) = (0.0, 0.0)
        for _ in 0..<16 {
            frame()
            let card = try XCTUnwrap(host.viewForTesting(id: .named("card")))
            let drawn = Double(card.convert(card.bounds, to: nil).minX)
            behind = max(behind, abs(try XCTUnwrap(read.values.last).x - drawn))
            gone = drawn - standing.x
        }
        XCTAssertGreaterThan(gone, 100, "the program carried it")
        XCTAssertGreaterThan(read.values.count - rested, 10, "read frame after frame")
        XCTAssertLessThan(behind, 0.5, "read where the frame before drew it")
    }

    /// A PANEL SIZED BY A HAND STAYS WHERE ITS STACK PUTS IT, though what reads its size writes its words anew.
    @MainActor
    func testAPanelSizedByAHandStaysInTheMiddle() throws {
        var now = 0.0
        let width = State(wrappedValue: 220.0)
        let host = AppKitRuntime.running(clock: { now }) {
            ScrollView {
                VStack {
                    VStack {
                        GeometryReader { geometry in Text("\(Int(geometry.size.width))").id("words") }
                            .width(width.projectedValue).height(120).alignment(horizontal: .center).id("panel")
                    }
                    .id("parent")
                    Slider(width.projectedValue).minimum(140).maximum(340).id("slider")
                }
                .motionLaw(.eased(.milliseconds(500)), for: width.projectedValue)
            }
        }
        defer { host.finish() }
        let content = try XCTUnwrap(host.windowsForTesting.first?.window?.contentView)
        func frame() {
            now += 16
            host.displayFrameForTesting()
            content.layoutSubtreeIfNeeded()
        }
        for _ in 0..<10 { frame() }
        let slider = try XCTUnwrap(host.nativeViews(AppKitSliderView.self).first)
        let panel = try XCTUnwrap(host.viewForTesting(id: .named("panel")))
        let parent = try XCTUnwrap(host.viewForTesting(id: .named("parent")))
        slider.beginDrag()
        for step in 1...12 {
            slider.doubleValue = Double(220 + step * 8)
            slider.sendAction(slider.action, to: slider.target)
            frame()
            XCTAssertEqual(panel.frame.width, CGFloat(220 + step * 8), accuracy: 0.5)
            XCTAssertEqual(panel.frame.midX, parent.bounds.midX, accuracy: 0.5, "in the middle, step \(step)")
        }
        slider.endDrag()
    }
}

@MainActor
private class FlippedFrameView: NSView {
    override var isFlipped: Bool { true }
}

@MainActor
private final class InsetFrameRoot: FlippedFrameView {
    override var safeAreaRect: NSRect {
        NSRect(x: 5, y: 10, width: bounds.width - 5, height: bounds.height - 10)
    }
}

#endif
