// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// What the page tells the core it stands on, as the browser has it. The browser says, so the suite runs it in one
/// (the stateui tool's `WebSuite.inBrowser`).
@MainActor
final class WebEnvironmentTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// THE PAGE TELLS THE USER'S LOCALE: the language the user put first, its region, the zone, the clock, the week
    /// and the measures of that language's country, and every language the user reads.
    func testThePageTellsTheUsersLocale() throws {
        defer { WebBrowser.ask([("languages", .words(""))]) }

        let polish = try locale(languages: "pl-PL,en-US", zone: "Europe/Warsaw")
        XCTAssertEqual(polish.language, "pl-PL")
        XCTAssertEqual(polish.language?.region, "PL")
        XCTAssertEqual(polish.timeZone, "Europe/Warsaw")
        XCTAssertTrue(polish.uses24HourClock)
        XCTAssertEqual(polish.firstDayOfWeek, .monday)
        XCTAssertTrue(polish.isMetric)
        XCTAssertEqual(polish.languages.map(\.identifier), ["pl-PL", "en-US"])

        let american = try locale(languages: "en-US", zone: "America/New_York")
        XCTAssertEqual(american.language, "en-US")
        XCTAssertEqual(american.timeZone, "America/New_York")
        XCTAssertFalse(american.uses24HourClock)
        XCTAssertEqual(american.firstDayOfWeek, .sunday)
        XCTAssertFalse(american.isMetric)
    }

    /// A zone the user changed while the page stood behind - which the browser tells no change of - is read again as
    /// the page comes back to the front.
    func testAZoneChangedMeanwhileIsReadAgainAtTheFront() throws {
        defer { WebBrowser.ask([("languages", .words(""))]) }
        _ = try locale(languages: "pl-PL", zone: "Europe/Warsaw")
        let host = WebRuntime.running { Text("Zone") }
        defer { host.finish() }
        host.step()
        XCTAssertEqual(StandardEnvironment.locale.timeZone, "Europe/Warsaw")

        WebBrowser.ask([("languages", .words("pl-PL")), ("zone", .words("Asia/Tokyo"))])
        host.step()
        XCTAssertEqual(StandardEnvironment.locale.timeZone, "Europe/Warsaw", "nothing told the page")
        host.readEnvironmentAgain()
        XCTAssertEqual(StandardEnvironment.locale.timeZone, "Asia/Tokyo")
    }

    /// What the user asked of motion and contrast is the browser's: its media queries; a page is told of no screen
    /// reader and no scale of the system's words.
    func testThePageTellsWhatTheUserAskedOfMotionAndContrast() throws {
        WebRuntime.shared?.finish()
        HostBoundary.setAccessibilityInfo(HostAccessibilityInfo(
            reducesMotion: true, prefersHigherContrast: true, isScreenReaderOn: true, textScale: 0))
        let host = WebRuntime.running { Text("Shown") }
        host.step()
        defer { host.finish() }
        let settings = StandardEnvironment.device.accessibility

        let still = try WebBrowser.truth("matchMedia('(prefers-reduced-motion: reduce)').matches", on: 0)
        let contrast = try WebBrowser.truth("matchMedia('(prefers-contrast: more)').matches", on: 0)
        XCTAssertEqual(settings.reducesMotion, still)
        XCTAssertEqual(settings.prefersHigherContrast, contrast)
        XCTAssertFalse(settings.isScreenReaderOn)
        XCTAssertEqual(settings.textScale, 1)
    }

    /// THE CHROME'S OWN BUTTONS SAY THE LIBRARY'S WORDS in the user's language (`ChromeWords`): the sidebar's toggle,
    /// the way back, a sheet's close, the overflow and the search's magnifier.
    func testTheChromesButtonsSayTheLibrarysWords() throws {
        defer { WebBrowser.ask([("languages", .words(""))]) }
        WebRuntime.shared?.finish()
        WebBrowser.ask([("languages", .words("pl-PL")), ("zone", .words("Europe/Warsaw"))])
        let host = WebRuntime.running { Text("Shown") }
        host.step()
        defer { host.finish() }

        let words = CoreLink().chromeWords
        XCTAssertEqual(words.sidebar, "Pasek boczny", "the user reads Polish")
        let said = try WebBrowser.evaluate(
            "[...document.querySelectorAll('.stateui-bar button[aria-label]')].map((b) => b.getAttribute('aria-label'))",
            on: 0)?.split(separator: "\u{0}").map(String.init) ?? []
        XCTAssertEqual(Set(said), [words.sidebar, words.back, words.close, words.more, words.search])
    }

    /// The locale the core holds once a host starts on a page whose user reads `languages` in `zone`.
    private func locale(languages: String, zone: String) throws -> UserLocale {
        WebRuntime.shared?.finish()
        WebBrowser.ask([("languages", .words(languages)), ("zone", .words(zone))])
        let host = WebRuntime.running { Text("Shown") }
        host.step()
        defer { host.finish() }
        return StandardEnvironment.locale
    }
}
