// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIConformance
@testable import StateUIWeb
import XCTest

/// A progress bar as the browser draws it. The browser draws, so the suite runs it in a browser (the stateui tool's
/// `WebSuite.inBrowser`).
@MainActor
final class WebProgressBarTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// A BAR STANDS WHERE ITS VALUE DOES, AT ONCE: how a value travels is the application's law to say, and a way of
    /// the page's own, begun again at each value a hand drags through, falls behind the hand and catches up in jumps.
    func testABarStandsWhereItsValueDoesAtOnce() throws {
        let level = State(wrappedValue: 0.0)
        let driver = WebDriver()
        let tree = driver.start(clock: nil, reducesMotion: false) {
            VStack { ProgressBar(level.projectedValue).width(200).height(20).id("bar") }
                .motionLaw(.none, for: level.projectedValue)
                .alignment(horizontal: .start, vertical: .top)
        }
        defer { driver.runtime?.finish() }
        driver.step()
        let bar = try XCTUnwrap(tree.root?.first(id: .named("bar")))
        let nearItsEnd = Point(x: 185, y: 10)
        let empty = try XCTUnwrap(driver.color(of: bar, at: nearItsEnd), "the track")

        level.wrappedValue = 1
        driver.step()
        let atOnce = try driver.color(of: bar, at: nearItsEnd)
        XCTAssertNotEqual(atOnce, empty, "the bar was still on a way of its own")
        XCTAssertEqual(try driver.color(of: bar, at: nearItsEnd), atOnce)
    }
}
