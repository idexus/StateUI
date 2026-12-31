// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

/// Which machine a name stands for, told from the machines listed - nothing started, nothing laid.
final class OtherMachinesTests: XCTestCase {
    private func guest(_ name: String, id: String, os: String) -> ParallelsGuests.Guest {
        ParallelsGuests.Guest(
            id: id, name: name, os: os, system: ParallelsGuests.system(of: os), state: "stopped", architecture: .arm64,
            shares: [:], macShare: .everyDisk, hasTools: true)
    }

    private func paired(_ name: String, runs hosts: [HostFamily]) -> RemoteMachine {
        RemoteMachine(
            name: name, address: "192.168.1.20", port: 7979, client: "c", token: "t", service: name.uppercased(),
            hosts: hosts.map { HostPlace(host: $0, place: .machine) })
    }

    private func refused(
        _ machines: OtherMachines, _ device: String?, for host: HostFamily?, saying word: String, code: ToolingErrorCode = .invalidConfiguration,
        line: UInt = #line
    ) {
        XCTAssertThrowsError(try machines.named(device, for: host), line: line) { error in
            XCTAssertEqual((error as? ToolingError)?.code, code, line: line)
            XCTAssertTrue((error as? ToolingError)?.message.contains(word) == true, "\(error)", line: line)
        }
    }

    /// A NAME STANDS FOR THE MACHINE PAIRED THAT RUNS THE HOST AS ITS OWN PROGRAM; one paired that runs it not, a name
    /// of none and no name are each refused.
    func testANameStandsForTheMachinePairedRunningTheHost() throws {
        let own = try XCTUnwrap(HostPlaces.here.first { $0.place == .machine }?.host)
        let machines = OtherMachines(guests: nil, remotes: [paired("office", runs: [own]), paired("attic", runs: [])])
        guard case .paired(let office) = try machines.named("office", for: own) else { return XCTFail("office is a machine paired") }
        XCTAssertEqual(office.name, "office")
        refused(machines, "attic", for: own, saying: "No guest or machine paired named attic")
        refused(machines, "nowhere", for: own, saying: "No guest or machine paired named nowhere")
        refused(machines, nil, for: own, saying: "No machine is named")

        // For any work of the checkout - a plan's - a machine paired is one whatever it runs; a name of none is no
        // machine, which where prlctl is not here is said as a guest missing its road.
        guard case .paired(let attic) = try machines.named("attic", for: nil) else { return XCTFail("attic is a machine paired") }
        XCTAssertEqual(attic.name, "attic")
        refused(machines, "nowhere", for: nil, saying: "prlctl is not here", code: .missingToolchain)
        refused(OtherMachines(guests: [], remotes: machines.remotes), "nowhere", for: nil, saying: "No guest named nowhere")
    }

    #if os(macOS)
    /// ON A MAC A NAME STANDS FOR A GUEST OF THE HOST'S SYSTEM, by its name or its id, with its pairing where it is
    /// paired; a guest of another system and a name of no guest are refused, and so is a guest where prlctl is not
    /// here - unless it is paired, and reached as a machine paired.
    func testOnAMacANameStandsForAGuestOfTheHostsSystem() throws {
        let (ubuntu, windows) = (guest("Ubuntu", id: "{u}", os: "ubuntu"), guest("Windows 11", id: "{w}", os: "win-11"))
        let machines = OtherMachines(guests: [ubuntu, windows], remotes: [paired("Windows 11", runs: [.winui])])
        for name in ["Ubuntu", "{u}"] {
            guard case .guest(let guest, let pairing) = try machines.named(name, for: .gtk) else { return XCTFail("\(name) is a guest") }
            XCTAssertEqual(guest, ubuntu)
            XCTAssertNil(pairing)
        }
        guard case .guest(let guest, let pairing) = try machines.named("Windows 11", for: .winui) else { return XCTFail("a guest paired") }
        XCTAssertEqual(guest, windows)
        XCTAssertEqual(pairing?.name, "Windows 11")
        refused(machines, "Windows 11", for: .gtk, saying: "another system")
        refused(machines, "Fedora", for: .gtk, saying: "No guest named Fedora")
        for name in ["Ubuntu", "{w}"] {
            guard case .guest(let guest, _) = try machines.named(name, for: nil) else { return XCTFail("\(name) is a guest for any work") }
            XCTAssertEqual(guest, name == "Ubuntu" ? ubuntu : windows)
        }

        let bare = OtherMachines(guests: nil, remotes: [paired("Windows 11", runs: [.winui])])
        refused(bare, "Ubuntu", for: .gtk, saying: "prlctl is not here", code: .missingToolchain)
        guard case .paired(let service) = try bare.named("Windows 11", for: .winui) else { return XCTFail("reached as a machine paired") }
        XCTAssertEqual(service.name, "Windows 11")
    }
    #endif
}
