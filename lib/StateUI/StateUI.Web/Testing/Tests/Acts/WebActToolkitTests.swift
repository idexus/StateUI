// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// The clock and the zones as the browser has them, which the acts `currentTime` and `utcOffset` answer from.
@MainActor
final class WebActToolkitTests: XCTestCase {
    /// A zone's offset is taken at the day's noon, so a day in summer and one in winter differ where the zone keeps
    /// summer time; a zone the browser does not know has none.
    func testAZonesOffsetIsItsOwnOnTheDayAsked() {
        let winter = LocalDate(year: 2026, month: 1, day: 15)
        let summer = LocalDate(year: 2026, month: 7, day: 15)
        XCTAssertEqual(WebRelay.utcOffset(of: "Europe/Warsaw", on: winter), 60)
        XCTAssertEqual(WebRelay.utcOffset(of: "Europe/Warsaw", on: summer), 120)
        XCTAssertEqual(WebRelay.utcOffset(of: "America/New_York", on: winter), -300)
        XCTAssertEqual(WebRelay.utcOffset(of: "Asia/Kolkata", on: summer), 330)
        XCTAssertEqual(WebRelay.utcOffset(of: "UTC", on: summer), 0)
        XCTAssertNil(WebRelay.utcOffset(of: "Nowhere/Land", on: summer))
    }

    /// The offset is the one in force at noon in the zone asked, not at noon UTC: where the zone changes its offset in
    /// the morning, the two stand on either side of it - Samoa left summer time at four on 2 April 2011.
    func testTheOffsetIsTheZonesAtItsOwnNoon() {
        XCTAssertEqual(WebRelay.utcOffset(of: "Pacific/Apia", on: LocalDate(year: 2011, month: 4, day: 2)), -660)
        XCTAssertEqual(WebRelay.utcOffset(of: "Pacific/Apia", on: LocalDate(year: 2011, month: 4, day: 1)), -600)
    }

    /// A day of the first century is that day, not one of the twentieth: Warsaw kept its mean time then.
    func testADayOfTheFirstCenturyIsItsOwn() {
        for year in [1, 50, 99, 100] {
            XCTAssertEqual(WebRelay.utcOffset(of: "Europe/Warsaw", on: LocalDate(year: year, month: 1, day: 15)), 84,
                           "\(year)")
        }
        XCTAssertEqual(WebRelay.utcOffset(of: "Europe/Warsaw", on: LocalDate(year: 1950, month: 1, day: 15)), 60)
    }

    /// A launch opens a page's address, mail's, a call's or the relay's own file - read as the browser reads an
    /// address, its spaces, controls, tabs and line breaks dropped - and never one that runs a script in the
    /// application's origin.
    func testALaunchOpensNoScript() {
        for address in [
            "https://example.com", "http://example.com/a", "mailto:a@example.com", "tel:+48123456789",
            "blob:https://example.com/0f1e", "HTTPS://EXAMPLE.COM",
        ] {
            XCTAssertTrue(WebFileToolkit.launches(address), address)
        }
        for address in [
            "javascript:alert(1)", "JaVaScRiPt:alert(1)", " javascript:alert(1)", "java\tscript:alert(1)",
            "java\nscript:alert(1)", "\u{1}javascript:alert(1)", "data:text/html,<script>alert(1)</script>",
            "vbscript:msgbox(1)", "file:///etc/passwd", "example.com", "", ":",
        ] {
            XCTAssertFalse(WebFileToolkit.launches(address), address.debugDescription)
        }
    }

    /// The local time of day stands within its day, and the day within its year.
    func testTheLocalTimeStandsWithinItsDay() {
        let now = WebRelay.localDateTime
        XCTAssertTrue((0..<24).contains(now.time.hour) && (0..<60).contains(now.time.minute) && (0..<60).contains(now.time.second))
        XCTAssertTrue((0..<1000).contains(now.time.millisecond))
        XCTAssertTrue(now.date.year >= 2026 && (1...12).contains(now.date.month) && (1...31).contains(now.date.day))
    }
}
