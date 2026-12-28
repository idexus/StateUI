// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// An offset the tree writes moves a scroller as the host layer's rule says - waiting for its first layout, a
/// scroller that scrolls neither way standing at its beginning. The browser lays out, so the suite runs it in a
/// browser (the stateui tool's `WebSuite.inBrowser`).
@MainActor
final class WebScrollOffsetTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    func testRightToLeftDistinguishesAnExplicitZeroFromTheBrowsersNaturalStart() throws {
        let offset = State(wrappedValue: Point.zero)
        let host = WebRuntime.running {
            VStack {
                ScrollView { Rectangle().width(320).height(40) }
                    .orientations(.horizontal).scrollOffset(offset.projectedValue)
                    .width(100).height(80).id("bound")
                ScrollView { Rectangle().width(320).height(40) }
                    .orientations(.horizontal)
                    .width(100).height(80).id("free")
            }.layoutDirection(.rightToLeft)
        }
        let node = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node }
        let bound = try XCTUnwrap(node("bound"))
        let free = try XCTUnwrap(node("free"))
        host.settle { (try? WebBrowser.number("e.scrollLeft", on: bound)) == -220 }
        XCTAssertEqual(try WebBrowser.number("e.scrollLeft", on: bound), -220)
        XCTAssertEqual(try WebBrowser.number("e.scrollLeft", on: free), 0)
    }

    func testRightToLeftOffsetsUseTheLeftEdgeForWritesAndUserReports() throws {
        let offset = State(wrappedValue: Point(x: 100, y: 0))
        let host = WebRuntime.running {
            VStack {
                ScrollView { Rectangle().width(320).height(40) }
                    .orientations(.horizontal)
                    .scrollOffset(offset.projectedValue)
                    .layoutDirection(.rightToLeft)
                    .width(100).height(80)
            }
        }
        let scroller = try XCTUnwrap(host.views(WebScrollView.self).first)
        host.settle { (try? WebBrowser.number("e.scrollLeft", on: scroller.node)) == -120 }
        XCTAssertEqual(try WebBrowser.number("e.scrollLeft", on: scroller.node), -120)
        XCTAssertEqual(scroller.offset.x, 100)
        try WebBrowser.run("e.scrollLeft = -30", on: scroller.node)
        host.settle { offset.wrappedValue.x == 190 }
        XCTAssertEqual(offset.wrappedValue.x, 190)
        offset.wrappedValue = .zero
        host.settle { (try? WebBrowser.number("e.scrollLeft", on: scroller.node)) == -220 }
        XCTAssertEqual(try WebBrowser.number("e.scrollLeft", on: scroller.node), -220)
    }

    func testAnOffsetWrittenBeforeTheFirstLayoutIsMovedToAfterIt() throws {
        let offset = State(wrappedValue: Point(x: 0, y: 300))
        let host = WebRuntime.running {
            ScrollView { VStack { ForEach(0..<40) { Text("Row \($0)").height(30) } } }
                .scrollOffset(offset.projectedValue)
                .height(200)
        }
        let scroller = try XCTUnwrap(host.views(WebScrollView.self).first)
        host.settle { (try? WebBrowser.number("e.scrollTop", on: scroller.node)) == 300 }

        XCTAssertEqual(try WebBrowser.number("e.scrollTop", on: scroller.node), 300, "the offset written was lost")
    }

    func testAScrollerThatScrollsNeitherWayStandsAtItsBeginning() throws {
        let orientation = State(wrappedValue: Orientations.vertical)
        let offset = State(wrappedValue: Point(x: 0, y: 100))
        let host = WebRuntime.running {
            ScrollView { VStack { ForEach(0..<40) { Text("Row \($0)").height(30) } } }
                .orientations(orientation.projectedValue)
                .scrollOffset(offset.projectedValue)
                .height(200)
        }
        let scroller = try XCTUnwrap(host.views(WebScrollView.self).first)
        host.settle { (try? WebBrowser.number("e.scrollTop", on: scroller.node)) == 100 }

        orientation.wrappedValue = []
        host.settle { (try? WebBrowser.number("e.scrollTop", on: scroller.node)) == 0 }

        XCTAssertEqual(try WebBrowser.number("e.scrollTop", on: scroller.node), 0, "it stands where it was scrolled")
    }
}
