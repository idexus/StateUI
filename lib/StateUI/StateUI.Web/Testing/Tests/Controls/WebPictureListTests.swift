// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// A picture is looked up in the files the page says the application holds, and fetched once it is found: nothing
/// is fetched to find out whether a file is there.
/// Design: docs/design/platforms/web/controls.md#pictures
@MainActor
final class WebPictureListTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// THE PAGE SAYS THE PICTURES THE APPLICATION HOLDS: the suite's own, by name.
    func testThePageSaysThePicturesTheApplicationHolds() throws {
        let held = try XCTUnwrap(WebRelay.pictures, "the page lists its pictures")
        for name in ["test_dot.png", "test_wide.svg", "test_theme.png", "test_theme_dark.png"] {
            XCTAssertTrue(held.contains(name), "\(name) among \(held.sorted())")
        }
        XCTAssertFalse(held.contains("test_dot_dark.png"))
    }

    /// A PICTURE WITH NO DARK FILE COSTS ONE FETCH IN THE DARK THEME, NONE OF THEM FAILED: asked for by its dark
    /// file's name, it is shown from its own file at once; a picture with a dark file is shown from that; a drawing
    /// asked for by a bitmap's name from the drawing; and a name the application holds no file for fetches nothing.
    func testAPictureIsFetchedOnceItIsFound() throws {
        let shows = { (name: String) throws -> String? in
            let picture = WebImageView()
            defer { picture.release() }
            picture.apply(picture: .file(name), aspect: .fit)
            return try WebBrowser.evaluate("e.getAttribute('src') ?? 'none'", on: picture.node)
        }
        XCTAssertEqual(try shows("test_dot_dark.png"), "Images/test_dot.png", "no dark file: its own, with nothing tried before it")
        XCTAssertEqual(try shows("test_theme_dark.png"), "Images/test_theme_dark.png", "its dark file")
        XCTAssertEqual(try shows("test_wide.png"), "Images/test_wide.svg", "the drawing under the bitmap's name")
        XCTAssertEqual(try shows("nowhere_dark.png"), "none", "no file under any of its names: nothing fetched")

        let host = WebRuntime.running { VStack { Image("test_dot_dark.png") } }
        for _ in 0..<10 { host.step() }
        let image = try XCTUnwrap(host.views(WebImageView.self).first)
        let fetched = try WebBrowser.evaluate(
            "performance.getEntriesByType('resource').map((entry) => entry.name).filter((name) => name.includes('test_dot_dark') || name.includes('nowhere')).join(' ')",
            on: image.node)
        XCTAssertEqual(fetched, "", "no file the application does not hold was asked of the server")
        XCTAssertEqual(try WebBrowser.number("e.naturalWidth", on: image.node), 6, "and its own file came")
    }
}
