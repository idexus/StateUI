// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// The theme in force is the application's where it holds one, else the system's.
@MainActor
final class HostThemeTests: XCTestCase {
    func testTheApplicationsThemeWinsUntilItFollowsTheSystem() {
        XCTAssertEqual(HostTheme.inForce(held: .dark, system: .light), .dark)
        XCTAssertEqual(HostTheme.inForce(held: .light, system: .dark), .light)
        XCTAssertEqual(HostTheme.inForce(held: nil, system: .dark), .dark)
        XCTAssertEqual(HostTheme.inForce(held: nil, system: .light), .light)
    }
}
