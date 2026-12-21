// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// A view the browser's drag lifts, as the drag takes its picture.
@MainActor
final class WebDragPictureTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
        WebRuntime.shared?.finish()
    }

    /// A VIEW LIFTED IS PICTURED AS IT IS SEEN: a chip whose background lets the panel behind it through wears, for
    /// the drag's picture, its own background over the panel's, and its own alone again after - Safari on iOS lays
    /// the picture on a white or black platter of its own, where the chip stood as a black box in the dark; a view
    /// whose background hides what is under it is left as it is.
    func testAViewLiftedIsPicturedAsItIsSeen() throws {
        let host = WebRuntime.running {
            VStack {
                Text("Alpha").padding(8).background(Color(red: 0, green: 0, blue: 0, opacity: 0.2))
                    .dragText("Alpha").accessibilityIdentifier("chip")
                Text("Beta").padding(8).background(Color(red: 255, green: 255, blue: 255))
                    .dragText("Beta").accessibilityIdentifier("solid")
            }
            .padding(20)
            .background(Color(red: 42, green: 33, blue: 84))
        }
        defer { host.finish() }
        let chip = "document.querySelector('[data-identifier=chip]')"
        let solid = "document.querySelector('[data-identifier=solid]')"
        host.settle { (try? WebBrowser.truth("!!\(chip) && \(chip).draggable", on: 0)) == true }
        let worn = { (node: String) throws -> String? in
            try WebBrowser.evaluate("""
                ((node) => [getComputedStyle(node).backgroundImage, getComputedStyle(node).backgroundColor].join(' over '))(\(node))
                """, on: 0)
        }
        let lifted = { (node: String) throws -> String? in
            try WebBrowser.evaluate("""
                ((node) => {
                  node.dispatchEvent(new DragEvent('dragstart', { bubbles: true, cancelable: true, dataTransfer: new DataTransfer() }));
                  return [getComputedStyle(node).backgroundImage, getComputedStyle(node).backgroundColor].join(' over ');
                })(\(node))
                """, on: 0)
        }

        XCTAssertEqual(
            try lifted(chip), "linear-gradient(rgba(0, 0, 0, 0.2), rgba(0, 0, 0, 0.2)) over rgb(42, 33, 84)",
            "its own background over the panel's")
        for _ in 0..<3 { host.step() }
        XCTAssertEqual(try worn(chip), "none over rgba(0, 0, 0, 0.2)", "its own again once the picture is taken")
        XCTAssertEqual(try lifted(solid), "none over rgb(255, 255, 255)", "a background hiding what is under it")
    }
}
