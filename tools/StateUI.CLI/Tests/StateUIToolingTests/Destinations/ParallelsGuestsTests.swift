// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

final class ParallelsGuestsTests: XCTestCase {
    /// What `prlctl list --all --info --json` says of a Linux guest sharing named folders and a Windows guest sharing
    /// every disk, as Parallels Desktop 27 writes it, with what the tool does not read cut away.
    private let listed = #"""
        [{"ID": "71a243c0-79db-4b67-a771-61a9bb2fe6a0", "Name": "Ubuntu 26", "State": "running", "OS": "ubuntu",
          "Host Shared Folders": {"enabled": true,
            "stateui": {"enabled": true, "path": "/Users/me/Projects/StateUI", "mode": "rw"},
            "old": {"enabled": false, "path": "/Users/me/old", "mode": "rw"}},
          "Host defined sharing": "Unknown", "GuestTools": {"state": "installed", "version": "27.0.1-58670"},
          "Optimization": {"Faster virtual machine": "on", "Adaptive hypervisor": "off"},
          "Hardware": {"cpu": {"cpus": 2, "type": "arm"}}},
         {"ID": "0758bcb2-db54-42e8-a620-fa15105f9c40", "Name": "Windows 11", "State": "suspended", "OS": "win-11",
          "Host Shared Folders": {"enabled": true, "nuget": {"enabled": false, "path": "~/Projects/nuget", "mode": "rw"}},
          "Host defined sharing": "All host disks", "GuestTools": {"state": "installed"},
          "Optimization": {"Faster virtual machine": "on", "Adaptive hypervisor": "on"},
          "Hardware": {"cpu": {"cpus": 4, "type": "arm"}}},
         {"ID": "a1", "Name": "macOS", "State": "stopped", "OS": "macosx", "Hardware": {"cpu": {"type": "arm"}}}]
        """#

    /// Each guest is read with its system, state, architecture, the folders it shares - enabled ones alone - and
    /// what it shares of the Mac as a whole; a guest of another system serves no host.
    func testAGuestIsReadWithItsSystemAndWhatItShares() {
        let guests = ParallelsGuests.guests(fromJSON: Data(listed.utf8))
        XCTAssertEqual(guests.map(\.name), ["Ubuntu 26", "Windows 11", "macOS"])
        XCTAssertEqual(guests.map(\.system), [.linux, .windows, .other])
        XCTAssertEqual(guests[0].shares, ["stateui": "/Users/me/Projects/StateUI"])
        XCTAssertEqual(guests[0].macShare, .none)
        XCTAssertEqual(guests[1].shares, [:])
        XCTAssertEqual(guests[1].macShare, .everyDisk)
        XCTAssertEqual(guests.map(\.state), ["running", "suspended", "stopped"])
        XCTAssertEqual(guests[0].architecture, .arm64)
        XCTAssertEqual(guests.map(\.hasTools), [true, true, false])
        XCTAssertEqual(guests.map(\.adaptiveHypervisor), [false, true, false])
        XCTAssertEqual(ParallelsGuests.guests(fromJSON: Data("not a list".utf8)), [])
    }

    /// A Mac folder is reached through the shared folder holding it - the nearest - else every disk where they all
    /// are shared, else not at all; its path in the guest is the share's - `/media/psf/<name>` on Linux,
    /// `\\Mac\<name>` on Windows - or `AllFiles`.
    func testAMacFolderIsReachedThroughTheShareHoldingIt() {
        let guests = ParallelsGuests.guests(fromJSON: Data(listed.utf8))
        let (linux, windows) = (guests[0], guests[1])
        let application = URL(fileURLWithPath: "/Users/me/Projects/StateUI/apps/Notes")
        XCTAssertEqual(linux.share(of: application, home: "/Users/me"), "stateui")
        XCTAssertEqual(linux.path(of: application, home: "/Users/me"), "/media/psf/stateui/apps/Notes")
        XCTAssertEqual(linux.path(of: URL(fileURLWithPath: "/Users/me/Projects/StateUI"), home: "/Users/me"), "/media/psf/stateui")
        XCTAssertNil(linux.share(of: URL(fileURLWithPath: "/Users/me/Projects/StateUIOther"), home: "/Users/me"))
        XCTAssertEqual(windows.share(of: application, home: "/Users/me"), "AllFiles")
        XCTAssertEqual(windows.path(of: application, home: "/Users/me"), #"\\Mac\AllFiles\Users\me\Projects\StateUI\apps\Notes"#)
        var named = windows
        named.shares = ["projects": "~/Projects"]
        XCTAssertEqual(named.path(of: application, home: "/Users/me"), #"\\Mac\projects\StateUI\apps\Notes"#)
    }

    /// A guest sharing the Mac's home folder alone - Parallels 27's `User home directory`, no folder named - reaches
    /// what stands in that home through `Home`, and nothing outside it; a folder it shares by name still comes first.
    func testAMacFolderInTheHomeIsReachedThroughHomeWhereTheGuestSharesIt() {
        let listed = #"""
            [{"ID": "65842213-1f2b-4d26-8e8c-162c6351d684", "Name": "Ubuntu 26.04 ARM64", "State": "running",
              "OS": "ubuntu", "Host Shared Folders": {"enabled": true}, "Host defined sharing": "User home directory",
              "GuestTools": {"state": "installed", "version": "27.1.0-58756"}, "Hardware": {"cpu": {"type": "arm"}}},
             {"ID": "b2", "Name": "Windows 11", "State": "running", "OS": "win-11", "Host Shared Folders": {"enabled": true},
              "Host defined sharing": "User home directory", "GuestTools": {"state": "installed"}}]
            """#
        let guests = ParallelsGuests.guests(fromJSON: Data(listed.utf8))
        let (linux, windows) = (guests[0], guests[1])
        let tool = URL(fileURLWithPath: "/Users/me/Projects/StateUI/tools/StateUI.CLI")
        XCTAssertEqual(linux.share(of: tool, home: "/Users/me"), "Home")
        XCTAssertEqual(linux.path(of: tool, home: "/Users/me"), "/media/psf/Home/Projects/StateUI/tools/StateUI.CLI")
        XCTAssertEqual(linux.path(of: URL(fileURLWithPath: "/Users/me"), home: "/Users/me"), "/media/psf/Home")
        XCTAssertEqual(windows.path(of: tool, home: "/Users/me"), #"\\Mac\Home\Projects\StateUI\tools\StateUI.CLI"#)
        XCTAssertNil(linux.path(of: URL(fileURLWithPath: "/Users/meOther/StateUI"), home: "/Users/me"))
        XCTAssertNil(linux.path(of: URL(fileURLWithPath: "/Volumes/Work/StateUI"), home: "/Users/me"))
        var named = linux
        named.shares = ["stateui": "/Users/me/Projects/StateUI"]
        XCTAssertEqual(named.path(of: tool, home: "/Users/me"), "/media/psf/stateui/tools/StateUI.CLI")
        named.shares = ["mine": "~"]
        XCTAssertEqual(named.path(of: tool, home: "/Users/me"), "/media/psf/mine/Projects/StateUI/tools/StateUI.CLI")
    }

    /// What the tool lays in a guest stands under its user's home, `stateui-guest`, the tool in its `bin`.
    func testWhatIsLaidStandsUnderTheUsersHome() {
        XCTAssertEqual(WorkPlaces(home: "/home/me", windows: false).tool, "/home/me/stateui-guest/bin/stateui")
        XCTAssertEqual(WorkPlaces(home: #"C:\Users\me"#, windows: true).tool, #"C:\Users\me\stateui-guest\bin\stateui.exe"#)
    }

    /// A GTK head is built in a Linux guest, a WinUI head in a Windows one; a guest is a destination by its name,
    /// its state said where a device says how it is reached.
    func testAGuestIsADestinationOfItsSystemsHost() {
        XCTAssertEqual(ParallelsGuests.system(for: .gtk), .linux)
        XCTAssertEqual(ParallelsGuests.system(for: .winui), .windows)
        XCTAssertNil(ParallelsGuests.system(for: .appkit))
        let guest = ParallelsGuests.guests(fromJSON: Data(listed.utf8))[1]
        XCTAssertEqual(
            ParallelsGuests.destination(of: guest),
            Destination(
                id: "Windows 11", udid: "0758bcb2-db54-42e8-a620-fa15105f9c40", name: "Windows 11", kind: .guest,
                version: "win-11", booted: false, connection: "suspended", architecture: .arm64, emulated: [.x86_64],
                debugger: false))
    }

    /// A guest's addresses are read as Parallels Tools report them, IPv4 first, each once.
    func testAGuestsAddressesAreReadIPv4First() {
        let entry: [String: Any] = ["Network": ["ipAddresses": [
            ["type": "ipv6", "ip": "fe80::1"], ["type": "ipv4", "ip": "10.0.7.77"], ["type": "ipv4", "ip": "10.211.55.4"],
            ["type": "ipv4", "ip": "10.0.7.77"],
        ]]]
        XCTAssertEqual(ParallelsGuests.addresses(of: entry), ["10.0.7.77", "10.211.55.4", "fe80::1"])
        XCTAssertEqual(ParallelsGuests.addresses(of: [:]), [])
    }
}
