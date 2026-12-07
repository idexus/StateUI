// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIConformance
@testable import StateUIWeb
import XCTest

/// The driver reads the colors an element shows from pictures of the window: a grid of points costs two - one with
/// the element, one without it - however many the points, and each reads as it does asked alone. A host runs in the
/// page, so the suite runs it in a browser (the stateui tool's `WebSuite.inBrowser`).
@MainActor
final class WebDriverColorTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    func testAGridsColorsCostTwoPicturesAndReadAsEachPointAlone() throws {
        let (red, blue) = (Color(red: 255, green: 0, blue: 0), Color(red: 0, green: 0, blue: 255))
        let driver = WebDriver()
        let tree = driver.start(clock: nil, reducesMotion: false) {
            VStack {
                Ellipse().fill(red).stroke(blue).lineWidth(3).width(21).height(13).id("shape")
            }
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }
        defer { driver.runtime?.finish() }
        driver.step()
        let shape = try XCTUnwrap(tree.root?.first(id: .named("shape")), "the shape")
        // Whole points and halves, over the shape's curved edge and past it.
        let grid = stride(from: 0.0, to: 22, by: 1.5).flatMap { x in stride(from: 0.0, to: 14, by: 1).map { Point(x: x, y: $0) } }

        let before = WebBrowser.pictures
        let colors = try driver.colors(of: shape, at: grid)
        XCTAssertEqual(WebBrowser.pictures - before, 2, "\(grid.count) points")

        XCTAssertEqual(colors.count, grid.count)
        XCTAssertTrue(colors.contains(red) && colors.contains(blue), "its fill and its line are among them")
        XCTAssertTrue(colors.contains(nil), "and a corner the ellipse leaves bare")
        // One point in seven, asked alone: its own pixel of a picture of its own.
        for (point, color) in zip(grid, colors).enumerated().filter({ $0.offset % 7 == 0 }).map(\.element) {
            XCTAssertEqual(try driver.color(of: shape, at: point), color, "at \(point.x), \(point.y)")
        }
    }

    /// A view standing partly past the window's edge: its points out there show nothing, those in the window its color.
    func testAViewPastTheWindowsEdgeReadsWhatTheWindowShows() throws {
        let red = Color(red: 255, green: 0, blue: 0)
        let driver = WebDriver()
        let tree = driver.start(clock: nil, reducesMotion: false) {
            VStack { Rectangle().fill(red).width(20).height(12).translationX(-6).id("shape") }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
        }
        defer { driver.runtime?.finish() }
        driver.step()
        let shape = try XCTUnwrap(tree.root?.first(id: .named("shape")), "the shape")
        let left = try driver.box(of: XCTUnwrap((shape.native as? WebElement)?.view).node).x
        XCTAssertLessThan(left, -2, "the shape begins past the window's edge")
        let row = stride(from: 0.5, to: 20, by: 1).map { Point(x: $0, y: 6) }

        let colors = try driver.colors(of: shape, at: row)

        XCTAssertEqual(colors, row.map { left + $0.x < 0 ? nil : red })
        XCTAssertEqual(try row.map { try driver.color(of: shape, at: $0) }, colors, "each point alone")
    }
}
