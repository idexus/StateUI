// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIConformance
@_spi(Host) import StateUIHost
import XCTest

@MainActor
final class WebRecordedMarksTests: XCTestCase {
    /// The marks recorded of the Web say what its register does today: a member realized since, in part, or no
    /// more, moves its mark with no change to the cases.
    /// Design: docs/design/contracts/dictionary.md#a-mark-the-register-moves
    func testTheRecordedMarksAreWhatTheRegisterSaysToday() {
        let driver = WebDriver()
        XCTAssertEqual(
            Conformance.outdated(
                on: "web", by: driver.register, byHost: driver.byHost, revisions: WebExports.revisions,
                reading: WebExports.marks),
            [], "run each family named again: stateui repo conformance run --host web --family <name> --record")
    }
}
