// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIConformance
@testable import StateUIWeb
import XCTest

/// A view says where it stands only where the browser lays it out: on a covered tab it says nothing, so the frame it
/// said last stands - never zeros, which a frame driving a size would turn into a page of no width; it says where it
/// went when its layout moves it on the way, its size the same all along; a filling picture says its room, and a
/// shape whose frame is read is drawn again at its new size. A host runs here, so the suite runs it in a browser
/// (the stateui tool's `WebSuite.inBrowser`).
@MainActor
final class WebFrameReportTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    func testAViewOnACoveredTabSaysNoFrame() throws {
        let frames = Received<[Double]>()
        let host = WebRuntime.running {
            TabView([0, 1]) { tab in
                tab == 0 ? Text("Tab 0").onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) } : Text("Tab 1")
            }
        }
        host.settle { MemberCases.laidOut(frames) }
        let tabs = try XCTUnwrap(host.views(WebTabView.self).first)

        for place in [1, 0] {
            try WebBrowser.run("e.querySelectorAll(':scope > .stateui-tab-strip > [role=tab]')[\(place)].click()", on: tabs.node)
            for _ in 0..<12 { host.step() }
        }

        XCTAssertTrue(MemberCases.laidOut(frames), "laid out at a size again")
        XCTAssertFalse(frames.values.contains { ViewFrameReport.size($0).allSatisfy { $0 == 0 } },
                       "a covered tab's view said it stood at no size: \(frames.values)")
    }

    /// A picture filling its room says that room as its frame, never the margin it reaches past each edge.
    func testAFillingPictureSaysItsRoomAsItsFrame() throws {
        let frames = Received<[Double]>()
        let host = WebRuntime.running {
            VStack {
                Image("test_dot.png").contentMode(.fill).width(60).height(40)
                    .onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }
            }
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }
        host.settle { !frames.values.isEmpty }

        XCTAssertEqual(frames.values.last.map(ViewFrameReport.size), [60, 40], "\(frames.values)")
    }

    /// A shape whose frame the tree reads, its room growing, is drawn again at its new size and says its new frame:
    /// one observer of the element carries both, never one in the other's place.
    func testAShapeWhoseFrameIsReadIsDrawnAgainAtItsNewSize() throws {
        let wide = State(wrappedValue: false)
        let frames = Received<[Double]>()
        let host = WebRuntime.running {
            VStack {
                VStack {
                    Rectangle()
                        .fill(.red)
                        .height(20)
                        .onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }
                }
                .width(wide.wrappedValue ? 160 : 80)
                Button("Wider").onClicked { wide.wrappedValue = true }
            }
            .horizontalAlignment(.start)
        }
        host.settle { frames.values.last.map(ViewFrameReport.size)?.first == 80 }
        let shape = try XCTUnwrap(host.views(WebShapeView.self).first)
        try XCTUnwrap(host.views(WebButtonView.self).first).onClicked()
        host.settle { frames.values.last.map(ViewFrameReport.size)?.first == 160 }

        let width = "e.querySelector('path').getBBox().width"
        host.settle { (try? WebBrowser.number(width, on: shape.node)).map { abs($0 - 160) < 0.5 } ?? false }

        XCTAssertEqual(frames.values.last.map(ViewFrameReport.size)?.first, 160, "the frame said the old width")
        let drawn = try XCTUnwrap(WebBrowser.number(width, on: shape.node))
        let box = try WebBrowser.evaluate(
            "[e.clientWidth, e.getBoundingClientRect().width, e.querySelector('svg').getBoundingClientRect().width].join(' ')",
            on: shape.node) ?? ""
        XCTAssertEqual(drawn, 160, accuracy: 0.5, "the shape was not drawn again at its new width - its box: \(box)")
    }

    func testAViewItsLayoutMovesOnTheWaySaysWhereItWent() throws {
        let wide = State(wrappedValue: false)
        let frames = Received<[Double]>()
        let host = WebRuntime.running {
            VStack {
                VStack {
                    Rectangle()
                        .fill(.red)
                        .width(20)
                        .height(20)
                        .horizontalAlignment(.start)
                        .onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }
                }
                .padding(wide.wrappedValue ? Insets(start: 20, top: 12, end: 0, bottom: 0) : Insets(start: 10, top: 6, end: 0, bottom: 0))
                Button("Wider").onClicked { wide.wrappedValue = true }
            }
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }
        host.settle { frames.values.last.map(ViewFrameReport.place)?.prefix(2) == [10, 6] }

        try XCTUnwrap(host.views(WebButtonView.self).first).onClicked()
        host.settle { frames.values.last.map(ViewFrameReport.place)?.prefix(2) == [20, 12] }

        XCTAssertEqual(frames.values.last.map(ViewFrameReport.place).map { Array($0.prefix(2)) }, [20, 12], "\(frames.values)")
    }

    /// A PICTURE THAT ARRIVES IS PLACED AGAIN BY THE LAYOUT MEASURING IT, with no patch behind it: its file read by
    /// the browser after the layout measured its view, it stands the words after it right of its width.
    /// Design: docs/design/host/layout.md#a-view-its-toolkit-sized-anew
    func testAPictureThatArrivesIsPlacedAgainByTheLayoutMeasuringIt() throws {
        let host = WebRuntime.running {
            MotionLayout([0, 1], parameters: State(wrappedValue: 0.0).projectedValue) { index in
                if index == 0 { Image("nowhere.png") } else { Text("after") }
            } placements: { context, _ in
                var across = 0.0
                return context.subviews.map { view in
                    let size = view.sizeThatFits()
                    defer { across += size.width }
                    return Placement(Rect(x: across, y: 0, width: size.width, height: size.height))
                }
            }
        }
        defer { host.finish() }
        let picture = try XCTUnwrap(host.views(WebImageView.self).first)
        let layout = try XCTUnwrap(host.runtime.tree.root?.first(type: .motionLayout))
        // Where the layout's program puts the words: after the picture, as wide as it measured.
        let words = { layout.placements?.places.last?.bounds.x ?? -1 }
        host.settle { words() == 0 }
        XCTAssertEqual(words(), 0, "no picture yet: the words stand where the row begins")

        let drawing = "data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='40' height='20'/%3E"
        picture.attribute("src", drawing)
        host.settle { words() > 0 }
        XCTAssertEqual(words(), 40, accuracy: 0.5, "placed by the size the picture arrived at")
    }
}
