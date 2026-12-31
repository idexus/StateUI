// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

/// What the doctor of a guest finds of the way Parallels runs it.
/// Design: docs/design/tooling/guests.md#the-doctor-of-a-guest
final class GuestDoctorTests: XCTestCase {
    /// A guest Parallels gives less of the processor while the Mac works is found wanting, with the command that
    /// mends it; one that keeps its share is found.
    func testAGuestThatGivesWayToTheMacsWorkIsFoundWanting() {
        var guest = ParallelsGuests.Guest(
            id: "0758", name: "Windows 11", os: "win-11", system: .windows, state: "running", architecture: .arm64,
            shares: [:], macShare: .home, hasTools: true)
        guest.adaptiveHypervisor = true
        let wanting = GuestDoctor.processor(of: guest, host: .winui)
        XCTAssertNil(wanting.found)
        XCTAssertTrue(wanting.advice.contains(#"prlctl set "Windows 11" --adaptive-hypervisor off"#), wanting.advice)
        XCTAssertEqual(wanting.machine, "Windows 11")

        guest.adaptiveHypervisor = false
        XCTAssertNotNil(GuestDoctor.processor(of: guest, host: .winui).found)
    }
}
