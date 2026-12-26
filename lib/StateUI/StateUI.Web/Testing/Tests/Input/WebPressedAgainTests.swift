// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// The button of an open menu or popover pressed again: the press closes it, and its click opens none anew, whichever of
/// the two the browser tells first.
/// Design: docs/design/platforms/web/pages.md#pressed-again
@MainActor
final class WebPressedAgainTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// A press of a button as the browser makes one: down, up - which takes down what stands open beside it - and its
    /// click, told once the closing was where `closingFirst` says, as Safari tells a finger's.
    private func press(_ node: Int32, closingFirst: Bool) throws {
        let down = "const at = { pointerId: 9, pointerType: 'touch', isPrimary: true, bubbles: true, cancelable: true }; "
            + "e.dispatchEvent(new PointerEvent('pointerdown', at)); "
            + "const open = [...document.querySelectorAll('[popover=auto]:popover-open')]; "
            + "open.forEach((each) => each.hidePopover()); e.dispatchEvent(new PointerEvent('pointerup', at)); "
        let click = "window.clicked = false; const click = () => { e.click(); setTimeout(() => { window.clicked = true; }, 50); }; "
        try WebBrowser.run(down + click + (closingFirst ? "setTimeout(click, 60);" : "click();"), on: node)
        for _ in 0..<300 {
            guard (try? WebBrowser.truth("window.clicked === true", on: 0)) != true else { break }
            WebBrowser.pause()
        }
    }

    private func shown(_ selector: String) throws -> Bool {
        try WebBrowser.truth("document.querySelector('\(selector):popover-open') !== null", on: 0)
    }

    func testAMenusButtonPressedAgainClosesIt() throws {
        let host = WebRuntime.running {
            VStack { Menu("Share") { Button("Copy") } }
        }
        let button = try XCTUnwrap(host.views(WebButtonView.self).first).node

        for closingFirst in [false, true] {
            try press(button, closingFirst: closingFirst)
            XCTAssertTrue(try shown(".stateui-menu"), "the first press opens it")
            try press(button, closingFirst: closingFirst)
            XCTAssertFalse(try shown(".stateui-menu"), "the second closes it, its closing told first: \(closingFirst)")
        }
    }

    func testAPopoversButtonPressedAgainClosesIt() throws {
        let filtering = State(wrappedValue: false)
        let host = WebRuntime.running {
            VStack {
                Button("Filters") { filtering.wrappedValue = true }
                    .popover(isPresented: filtering.projectedValue) { Text("Unread only") }
            }
        }
        let button = try XCTUnwrap(host.views(WebButtonView.self).first).node

        for closingFirst in [false, true] {
            try press(button, closingFirst: closingFirst)
            host.settle { (try? shown(".stateui-popover")) == true }
            XCTAssertTrue(try shown(".stateui-popover"), "the first press opens it")
            try press(button, closingFirst: closingFirst)
            host.settle { !filtering.wrappedValue }
            XCTAssertFalse(try shown(".stateui-popover"), "the second closes it, its closing told first: \(closingFirst)")
            XCTAssertFalse(filtering.wrappedValue, "and the state says so")
        }
    }

    /// Another item its button asks for is another popover: the press that closed the one before shows it.
    func testAnotherItemsPopoverShowsForThePressThatClosedTheOneBefore() throws {
        let shownItem = State<Int?>(wrappedValue: nil)
        let host = WebRuntime.running {
            VStack {
                Button("Next") { shownItem.wrappedValue = (shownItem.wrappedValue ?? 0) + 1 }
                    .popover(item: shownItem.projectedValue) { Text("Item \($0)") }
            }
        }
        let button = try XCTUnwrap(host.views(WebButtonView.self).first).node

        try press(button, closingFirst: false)
        host.settle { (try? shown(".stateui-popover")) == true }
        try press(button, closingFirst: false)
        host.settle { (try? shown(".stateui-popover")) == true }

        XCTAssertTrue(try shown(".stateui-popover"), "the second item's stands")
        XCTAssertEqual(shownItem.wrappedValue, 2)
    }
}
