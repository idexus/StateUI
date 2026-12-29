// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// A platform icon in a square of a written size - a button's or an image's - holds the middle of its drawing its
/// strokes keep to, the whole drawing standing about it; unsized, the whole drawing stands in its 24 points.
@MainActor
final class WebIconTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// A button showing its picture alone, stretched across a column, stands at its own height - its picture's, its
    /// look's least - not at the height its width would draw the picture at: the view after it stays in reach.
    func testALonePictureInAStretchedButtonKeepsItsOwnHeight() throws {
        let host = WebRuntime.running {
            VStack {
                Button(label: { Label("Save", icon: "test_dot.png") }).shows(.iconOnly)
                Button("Change")
                Button(label: { Label("Save", icon: "test_dot.png") }).shows(.iconOnly).alignment(horizontal: .start)
            }
        }
        for _ in 0..<5 { host.step() }
        let buttons = host.views(WebButtonView.self)
        let box = { (view: WebDOMView, side: String) in
            try WebBrowser.number("e.getBoundingClientRect().\(side)", on: view.node) ?? 0
        }
        let picture = { (view: WebDOMView, side: String) in
            try WebBrowser.number("e.querySelector('img').getBoundingClientRect().\(side)", on: view.node) ?? 0
        }
        let (stretched, own) = (buttons[0], buttons[2])

        XCTAssertGreaterThan(try box(stretched, "width"), try box(own, "width") * 4, "stretched")
        XCTAssertEqual(try box(stretched, "height"), try box(own, "height"), accuracy: 0.5,
                       "its own height, not its width's")
        for button in [stretched, own] {
            XCTAssertGreaterThan(try picture(button, "height"), 0, "its picture shows")
            XCTAssertGreaterThan(try picture(button, "width"), 0, "its picture shows")
        }
        XCTAssertLessThan(try box(buttons[1], "bottom"), try WebBrowser.number("window.innerHeight", on: buttons[1].node) ?? 0,
                          "the view after it in reach")
    }

    func testTheOpenShackleExtendsBeyondTheLockBody() throws {
        let host = WebRuntime.running {
            VStack { Image(.unlock).width(40).height(40) }
                .alignment(horizontal: .start, vertical: .top)
        }
        host.step()
        let image = try XCTUnwrap(host.views(WebImageView.self).first)
        let whole = try ink(of: image.node).width
        let body = try ink(of: image.node, lowerHalf: true).width
        XCTAssertGreaterThan(body, 20)
        XCTAssertGreaterThan(whole - body, 6)
    }

    /// An icon of the platform's, given no size, stands at the Web's own: its 24-point square, drawn.
    func testAnUnsizedIconStandsAtItsOwnSize() throws {
        let host = WebRuntime.running {
            VStack { Image(.home) }
                .alignment(horizontal: .start, vertical: .top)
        }
        for _ in 0..<5 { host.step() }
        let image = try XCTUnwrap(host.views(WebImageView.self).first)
        let box = { (side: String) in try WebBrowser.number("e.getBoundingClientRect().\(side)", on: image.node) ?? 0 }

        XCTAssertEqual(try box("width"), 24, accuracy: 0.5)
        XCTAssertEqual(try box("height"), 24, accuracy: 0.5)
    }

    func testASizedIconsLiveAreaFillsItsSquare() throws {
        let host = WebRuntime.running {
            VStack {
                Button(label: { Label("Info", icon: .info).iconSize(48) }).shows(.iconOnly).textColor(Color(hex: 0xFF0000))
                    .alignment(horizontal: .start)
                Button(label: { Label("Info", icon: .info) }).shows(.iconOnly).textColor(Color(hex: 0xFF0000))
                    .alignment(horizontal: .start)
            }
            .alignment(horizontal: .start, vertical: .top)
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

    /// An icon image with a written side holds the icon's live area in the square it is fitted in - its sides
    /// written, a style's or a state's - its margin drawn whole past it, its own scale over that; one at the icon's
    /// own size its whole drawing.
    /// Design: docs/design/host/layout.md#an-icon
    func testAnIconImageWithAWrittenSideHoldsItsLiveArea() throws {
        let iconStyle = StyleKey<Image>("test.icon")
        let side = State(wrappedValue: 48.0)
        let host = WebRuntime.running {
            VStack {
                Image(.info).width(48).height(48).alignment(horizontal: .start)
                Image(.info).alignment(horizontal: .start)
                Image(.info).style(iconStyle).alignment(horizontal: .start)
                Image(.info).width(side.projectedValue).height(side.projectedValue).alignment(horizontal: .start)
                Image(.info).width(48).height(48).scale(2).alignment(horizontal: .start).margin(start: 48, top: 0, end: 0, bottom: 0)
                Image(.warning).width(48).height(48).alignment(horizontal: .start).margin(start: 8, top: 0, end: 0, bottom: 0)
            }
            .spacing(60)
            .alignment(horizontal: .start, vertical: .top)
        }
        HostBoundary.application.styles = StyleSheet { Style<Image>(iconStyle).width(16).height(16) }
        host.runtime.pump.turn()
        host.step()
        let images = host.views(WebImageView.self)
        XCTAssertEqual(images.count, 6)
        guard images.count == 6 else { return }
        // Each read a little past the box it is drawn in - which its own scale draws larger - clear of its neighbors.
        let widths = try zip(images, [6.0, 6, 6, 6, 0, 8]).map { try ink(of: $0.node, past: $1).width }

        XCTAssertEqual(widths[0], 48, accuracy: 2, "the info circle spans its square: \(widths)")
        XCTAssertEqual(widths[1], 20, accuracy: 2, "at its own size, the whole drawing: \(widths)")
        XCTAssertEqual(widths[2], 16, accuracy: 2, "its sides a style's: \(widths)")
        XCTAssertEqual(widths[3], 48, accuracy: 2, "its sides a state's: \(widths)")
        XCTAssertEqual(widths[4], 96, accuracy: 3, "its own scale over its square: \(widths)")
        XCTAssertGreaterThan(widths[5], 49, "a warning's triangle past its square, whole: \(widths)")
        let room = "parseFloat(getComputedStyle(e).width)"
        XCTAssertEqual(try WebBrowser.number(room, on: images[0].node), 48, "its place as laid out")
    }

    /// The box the button's red ink stands in, in points.
    private func ink(of button: WebButtonView) throws -> (width: Double, height: Double) {
        try ink(of: button.node, color: "255,0,0")
    }

    /// The box the ink of `node` - its words' color, else `color` - stands in, in points, read `past` points beyond
    /// its box on every side.
    private func ink(
        of node: Int32, color: String? = nil, past: Double = 0, lowerHalf: Bool = false
    ) throws -> (width: Double, height: Double) {
        let box = (try WebBrowser.evaluate("stateui.box(e).join(',')", on: node) ?? "")
            .split(separator: ",").compactMap { Double($0) }
        XCTAssertEqual(box.count, 4)
        guard box.count == 4 else { return (0, 0) }
        let words = try color ?? WebBrowser.evaluate("getComputedStyle(e).color.match(/\\d+/g).slice(0, 3).join(',')", on: node) ?? ""
        let top = lowerHalf ? box[3] / 2 : 0
        let found = (WebBrowser.ask([
            ("ink", .points([Point(x: max(0, box[0] - past), y: max(0, box[1] - past + top)),
                             Point(x: box[2] + 2 * past, y: box[3] + 2 * past - top)])),
            ("color", .words(words)),
        ]) ?? "").split(separator: ",").compactMap { Double($0) }
        return found.count == 4 ? (found[2], found[3]) : (0, 0)
    }
}
