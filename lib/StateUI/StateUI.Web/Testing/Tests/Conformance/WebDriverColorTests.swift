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

    /// A view standing partly past an edge of the window, each of the four in turn: its points out there show
    /// nothing, those in the window its color - read together and each alone.
    func testAViewPastAnEdgeOfTheWindowReadsWhatTheWindowShows() throws {
        let home = try reading(movedBy: Point(x: 0, y: 0), at: [])
        let (box, width, height) = (home.box, home.window.x, home.window.y)
        // The shape is 20 by 12: six points of it past the edge, read along the row or the column crossing it.
        let row = stride(from: 0.5, to: 20, by: 1).map { Point(x: $0, y: 6) }
        let column = stride(from: 0.5, to: 12, by: 1).map { Point(x: 10, y: $0) }
        let edges: [(String, Point, [Point])] = [
            ("left", Point(x: -box.x - 6, y: 0), row), ("top", Point(x: 0, y: -box.y - 6), column),
            ("right", Point(x: width - box.x - 14, y: 0), row), ("bottom", Point(x: 0, y: height - box.y - 6), column),
        ]
        for (edge, moved, points) in edges {
            let read = try reading(movedBy: moved, at: points)
            // Which points stand in the window: the window's bar lies over its top, so the color there is not asked.
            let inWindow = points.map { point in
                let (x, y) = (read.box.x + point.x, read.box.y + point.y)
                return x >= 0 && x < width && y >= 0 && y < height
            }
            XCTAssertTrue(inWindow.contains(false) && inWindow.contains(true), "the shape crosses the window's \(edge) edge")
            XCTAssertEqual(read.together.map { $0 != nil }, inWindow, "past the \(edge) edge")
            XCTAssertEqual(read.alone, read.together, "each point alone, \(edge)")
        }
    }

    private static let red = Color(red: 255, green: 0, blue: 0)

    /// A page whose red shape, 20 by 12, stands moved by `moved`: its box, the window's size, and its colors at
    /// `points` read together and each alone.
    private func reading(
        movedBy moved: Point, at points: [Point]
    ) throws -> (box: Rect, window: Point, together: [Color?], alone: [Color?]) {
        let driver = WebDriver()
        let tree = driver.start(clock: nil, reducesMotion: false) {
            VStack { Rectangle().fill(Self.red).width(20).height(12).translationX(moved.x).translationY(moved.y).id("shape") }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
        }
        defer { driver.runtime?.finish() }
        driver.step()
        let shape = try XCTUnwrap(tree.root?.first(id: .named("shape")), "the shape")
        let node = try XCTUnwrap((shape.native as? WebElement)?.view).node
        let window = Point(
            x: try XCTUnwrap(WebBrowser.number("innerWidth", on: node)), y: try XCTUnwrap(WebBrowser.number("innerHeight", on: node)))
        return (
            try driver.box(of: node), window, try driver.colors(of: shape, at: points),
            try points.map { try driver.color(of: shape, at: $0) }
        )
    }
}
