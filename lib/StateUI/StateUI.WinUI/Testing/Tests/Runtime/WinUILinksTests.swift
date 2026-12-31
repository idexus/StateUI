// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
import Foundation
@_spi(Host) import StateUI
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

/// An application registers its links from the program that starts it, taking them from its other copies: the
/// registrations its ledger recorded, each but its own - a case variant of its own path too - and none it did not.
final class WinUILinksTests: XCTestCase {
    /// A START TAKES AWAY WHAT ITS OTHER COPIES REGISTERED: every path its ledger holds but its own, each once - a case
    /// variant of its own path among them, which the system registered apart - and keeps its own alone.
    func testAStartTakesAwayWhatItsOtherCopiesRegistered() {
        let own = #"C:\Build\release\Gallery.exe"#
        let ledger = [#"C:\Build\debug\Gallery.exe"#, #"c:\Build\release\Gallery.exe"#, own, #"C:\Build\debug\Gallery.exe"#]

        let renewed = WinUILinks.renewed(ledger, own: own)
        XCTAssertEqual(renewed.stale, [#"C:\Build\debug\Gallery.exe"#, #"c:\Build\release\Gallery.exe"#])
        XCTAssertEqual(renewed.kept, [own])
        XCTAssertEqual(WinUILinks.renewed([], own: own).stale, [], "a first start takes nothing away")
        XCTAssertEqual(WinUILinks.renewed([own], own: own).stale, [], "nor one that started from the same program")
    }

    /// THE LEDGER KEEPS THE PROGRAM THAT STARTED LAST: a start reads what another copy left in it, takes that away,
    /// and leaves itself alone there; a start naming no link touches nothing.
    func testTheLedgerKeepsTheProgramThatStartedLast() throws {
        let identity = "dev.stateui.probe.\(UInt32.random(in: 0...UInt32.max))"
        defer { _ = try? Self.reg(["delete", #"HKCU\Software\StateUI\Links"#, "/v", identity, "/f"]) }
        let other = #"C:\Other copy\Probe.exe"#

        WinUILinks.write([other, #"c:\other copy\probe.exe"#], identity)
        XCTAssertEqual(WinUILinks.read(identity), [other, #"c:\other copy\probe.exe"#], "written and read back whole")
        XCTAssertEqual(WinUILinks.takingOver(for: identity, schemes: []), [], "no link, nothing taken")
        XCTAssertEqual(WinUILinks.read(identity).count, 2, "and the ledger untouched")

        XCTAssertEqual(WinUILinks.takingOver(for: identity, schemes: ["probe"]), [other, #"c:\other copy\probe.exe"#])
        XCTAssertEqual(WinUILinks.read(identity), [WinUILinks.program], "this program alone from now")
        XCTAssertEqual(WinUILinks.takingOver(for: identity, schemes: ["probe"]), [], "started again, nothing to take")
    }

    /// A LINK IS REGISTERED UNDER ITS APPLICATION'S NAME, ITS PICTURE ITS PROGRAM'S - a copy's registration already
    /// gone no failure - and taken away by the very path it was registered for, its program's file gone or not; a path
    /// in other letters' case finds nothing to take away: the system keeps one registration a path string.
    func testALinkIsTakenAwayByThePathItWasRegisteredFor() throws {
        let scheme = "stateui-probe-\(UInt32.random(in: 0...UInt32.max))"
        let program = #"C:\Nowhere\Probe\Probe.exe"#
        onUIThread { _ = WinUIRuntime.running { Text("Links") } }
        defer { _ = try? Self.reg(["delete", #"HKCU\Software\Classes\"# + scheme, "/f"]) }
        let registrations = { try Self.reg(["query", #"HKCU\Software\Classes"#, "/f", program, "/s", "/d"]) }

        XCTAssertTrue(stateui_winui_register_links(scheme, "Probe", #"C:\Gone\Old.exe"#, program),
                      "a copy's registration that is not there is no failure")
        let registered = try registrations()
        XCTAssertTrue(registered.contains(#"\DefaultIcon"#), "its picture the program's: \(registered)")
        XCTAssertTrue(registered.contains(#"\shell\open\command"#), "registered for a program that is not there")
        let progID = try XCTUnwrap(registered.split(separator: "\r\n").first { $0.contains("App.") }
            .flatMap { $0.split(separator: #"\"#).first { $0.hasPrefix("App.") } })
        let named = try Self.reg(["query", #"HKCU\Software\Classes\"# + progID + #"\Application"#, "/v", "ApplicationName"])
        XCTAssertTrue(named.contains("Probe"), "under its application's name: \(named)")

        stateui_winui_unregister_link(scheme, program.lowercased())
        XCTAssertTrue(try registrations().contains("App."), "a path in other letters' case takes nothing away")

        stateui_winui_unregister_link(scheme, program)
        XCTAssertFalse(try registrations().contains("App."), "the path it was registered for takes it away")
    }

    /// What `reg.exe` prints, asked `arguments`.
    private static func reg(_ arguments: [String]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: #"C:\Windows\System32\reg.exe"#)
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}
