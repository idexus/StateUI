// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIWeb
import XCTest

@MainActor
final class WebCardButtonTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
        WebRuntime.shared?.finish()
    }

    func testClickingAButtonInsideACardDoesNotOpenTheCard() throws {
        var opened: [Int] = []
        var pressed = 0
        let host = WebRuntime.running {
            Layout([0]) { _ in
                Button("Pin") { pressed += 1 }.width(60).height(32)
            } placements: { _ in
                [Placement(Rect(x: 0, y: 0, width: 140, height: 60))]
            }
            .onItemActivated { opened.append($0) }
            .width(140).height(60)
        }
        defer { host.finish() }
        for _ in 0..<4 { host.step() }
        // The browser's own mouse, through the controller - a press and a release, its click the browser's.
        func click(_ selector: String) throws {
            let box = try WebBrowser.evaluate(
                "(() => { const b = document.querySelector('\(selector)').getBoundingClientRect(); return b.left + ',' + b.top; })()",
                on: 0) ?? ""
            let corner = box.split(separator: ",").compactMap { Double($0) }
            XCTAssertEqual(corner.count, 2, "\(selector) stands on the page")
            for type in ["mousePressed", "mouseReleased"] {
                WebBrowser.ask([
                    ("mouse", .words(type)), ("x", .number((corner.first ?? 0) + 5)), ("y", .number((corner.last ?? 0) + 5)),
                    ("count", .number(1)), ("held", .truth(false)), ("deltaY", .number(0)), ("modifiers", .number(0)),
                    ("button", .words("left")),
                ])
            }
            for _ in 0..<4 { host.step() }
        }
        try click("[data-taps] button")
        XCTAssertEqual(pressed, 1, "the browser's click pressed Pin")
        XCTAssertEqual(opened, [], "Pin owns this click")
        try click("[data-taps]")
        XCTAssertEqual(opened, [0], "The card itself still opens")
    }
}
