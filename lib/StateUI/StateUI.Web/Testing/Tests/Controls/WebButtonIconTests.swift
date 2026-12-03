// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// A platform icon in a square of a written size: the middle of its drawing its strokes keep to fills the square,
/// the whole drawing standing about it; unsized, the whole drawing stands in its 24 points.
@MainActor
final class WebButtonIconTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    func testASizedIconsLiveAreaFillsItsSquare() throws {
        let host = WebRuntime.running {
            VStack {
                Button("Info").icon(.platform(.info)).showsText(false).iconSize(48).textColor(Color(hex: 0xFF0000))
                    .horizontalAlignment(.start)
                Button("Info").icon(.platform(.info)).showsText(false).textColor(Color(hex: 0xFF0000))
                    .horizontalAlignment(.start)
            }
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }
        host.step()
        let buttons = host.views(WebButtonView.self)
        XCTAssertEqual(buttons.count, 2)
        let (sized, unsized) = (try ink(of: buttons[0]), try ink(of: buttons[1]))

        XCTAssertEqual(sized.width, 48, accuracy: 2, "the info circle spans the square: \(sized)")
        XCTAssertEqual(sized.height, 48, accuracy: 2, "the info circle spans the square: \(sized)")
        XCTAssertEqual(unsized.width, 20, accuracy: 2, "unsized, the whole drawing: \(unsized)")
        let room = "parseFloat(getComputedStyle(e.querySelector(':scope > img')).width)"
        XCTAssertEqual(try WebBrowser.number(room, on: buttons[0].node), 48, "the button lays out its square")
    }

    /// The box the button's red ink stands in, in points.
    private func ink(of button: WebButtonView) throws -> (width: Double, height: Double) {
        let box = (try WebBrowser.evaluate("stateui.box(e).join(',')", on: button.node) ?? "")
            .split(separator: ",").compactMap { Double($0) }
        XCTAssertEqual(box.count, 4)
        guard box.count == 4 else { return (0, 0) }
        let found = (WebBrowser.ask([
            ("ink", .points([Point(x: box[0], y: box[1]), Point(x: box[2], y: box[3])])), ("color", .words("255,0,0")),
        ]) ?? "").split(separator: ",").compactMap { Double($0) }
        return found.count == 4 ? (found[2], found[3]) : (0, 0)
    }
}
