// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

final class HandedEnvironmentTests: XCTestCase {
    private let tool = ["STATEUI_TALLY": "1", "STATEUI_INSPECT": "1", "PATH": "/usr/bin", "HOME": "/Users/a"]

    /// A run hands an application it starts elsewhere each `STATEUI_` variable of the tool's environment, and nothing
    /// else of it.
    func testARunHandsItsApplicationEveryStateUIVariable() {
        XCTAssertEqual(HandedEnvironment(of: tool).variables, ["STATEUI_TALLY": "1", "STATEUI_INSPECT": "1"])
        XCTAssertEqual(HandedEnvironment(of: ["PATH": "/usr/bin"]).variables, [:])
    }

    /// What a run hands is the asking machine's: a run another machine asks for carries that machine's `STATEUI_`
    /// variables, which stand in for those of the machine running it - none where it has none; a run asked here hands
    /// this tool's own.
    func testARunAskedFromAnotherMachineHandsTheAskersVariables() {
        let own = ["STATEUI_INSPECT": "1", "PATH": "/usr/bin"]
        let asked = RunRequest(build: BuildRequest(host: .gtk), environment: ["STATEUI_TALLY": "1"])
        XCTAssertEqual(HandedEnvironment(for: asked, own: own).variables, ["STATEUI_TALLY": "1"])
        XCTAssertEqual(HandedEnvironment(for: RunRequest(build: BuildRequest(host: .gtk), environment: [:]), own: own).variables, [:])
        XCTAssertEqual(HandedEnvironment(for: RunRequest(build: BuildRequest(host: .gtk)), own: own).variables, ["STATEUI_INSPECT": "1"])
        // The hop to the other machine carries the asker's, and keeps what a request carries already.
        XCTAssertEqual(RemoteWork.handing(RunRequest(build: BuildRequest(host: .gtk)), own: own).environment, ["STATEUI_INSPECT": "1"])
        XCTAssertEqual(RemoteWork.handing(asked, own: own).environment, ["STATEUI_TALLY": "1"])
    }

    /// A desktop program - itself, or gdb running it - starts with the variables handed in place of the running tool's
    /// own `STATEUI_` ones, the rest of the environment as it stands.
    func testADesktopProgramIsHandedTheVariables() {
        let handed = HandedEnvironment(of: ["STATEUI_TALLY": "1"]), own = ["STATEUI_INSPECT": "1", "PATH": "/usr/bin"]
        let program = URL(fileURLWithPath: "/home/me/Notes/NotesGTK")
        let plain = DesktopLaunch.request(program, gdbCommands: nil, handing: handed, own: own).environment
        XCTAssertEqual(plain.set, ["STATEUI_TALLY": "1"])
        XCTAssertEqual(plain.removed, ["STATEUI_INSPECT"])
        let gdb = DesktopLaunch.request(program, gdbCommands: URL(fileURLWithPath: "/tmp/gdb.cmd"), handing: handed, own: own)
        XCTAssertEqual(gdb.environment.set, ["STATEUI_TALLY": "1", "SWIFT_BACKTRACE": "enable=no"])
        // Held for LLDB, the adapter starts the program in its own environment: it is handed them the same.
        let adapter = DesktopLaunch.adapterRequest(URL(fileURLWithPath: "/usr/bin/lldb-dap"), port: 41300, handing: handed, own: own)
        XCTAssertEqual(adapter.arguments, ["--connection", "listen://127.0.0.1:41300"])
        XCTAssertEqual(adapter.environment.set, ["STATEUI_TALLY": "1"])
        XCTAssertEqual(adapter.environment.removed, ["STATEUI_INSPECT"])
    }

    /// What is handed arrives whole whatever its words hold: a page's parameter encoded, an Android extra quoted for
    /// the device's shell, a simulator's `SIMCTL_CHILD_STATEUI_` variables of the running tool let go of; and what
    /// crosses to another machine is the `STATEUI_` variables alone.
    func testWhatIsHandedArrivesWhole() {
        let label = HandedEnvironment(of: ["STATEUI_LABEL": "A&B C'd+"])
        #if canImport(NIOPosix)
        XCTAssertEqual(WebLaunch.query(of: label), "?STATEUI_LABEL=A%26B%20C'd%2B")
        #endif
        XCTAssertEqual(AndroidLaunch.switches(label), ["-e", "STATEUI_LABEL", #"'A&B C'\''d+'"#])
        #if os(macOS)
        let simctl = SimulatorLaunch.environment(handing: HandedEnvironment(of: [:]), own: ["SIMCTL_CHILD_STATEUI_TALLY": "1"])
        XCTAssertEqual(simctl.removed, ["SIMCTL_CHILD_STATEUI_TALLY"])
        #endif
        let asked = RunRequest(build: BuildRequest(host: .gtk), environment: ["STATEUI_TALLY": "1", "PATH": "/x"])
        XCTAssertEqual(RemoteWork.handing(asked, own: [:]).environment, ["STATEUI_TALLY": "1"])
    }

    /// Every launch hands them in its platform's form, in their names' order: an extra of Android's start, a
    /// parameter of the page's address, a variable of a simulator's or a device's process - nothing where none is
    /// handed.
    func testEveryLaunchHandsTheVariablesInItsPlatformsForm() {
        let handed = HandedEnvironment(of: tool), none = HandedEnvironment(of: ["PATH": "/usr/bin"])
        XCTAssertEqual(AndroidLaunch.switches(handed), ["-e", "STATEUI_INSPECT", "'1'", "-e", "STATEUI_TALLY", "'1'"])
        XCTAssertEqual(AndroidLaunch.switches(none), [])
        #if canImport(NIOPosix)
        XCTAssertEqual(WebLaunch.query(of: handed), "?STATEUI_INSPECT=1&STATEUI_TALLY=1")
        XCTAssertEqual(WebLaunch.query(of: none), "")
        #endif
        #if os(macOS)
        XCTAssertEqual(DeviceLaunch.handing(handed), ["--environment-variables", #"{"STATEUI_INSPECT":"1","STATEUI_TALLY":"1"}"#])
        XCTAssertEqual(DeviceLaunch.handing(none), [])
        let simctl = SimulatorLaunch.environment(handing: handed, own: [:]).set
        XCTAssertEqual(simctl["SIMCTL_CHILD_STATEUI_TALLY"], "1")
        XCTAssertEqual(simctl["SIMCTL_CHILD_STATEUI_INSPECT"], "1")
        XCTAssertEqual(SimulatorLaunch.environment(handing: none, own: [:]).set.keys.filter { $0.hasPrefix("SIMCTL_CHILD_") }, [])
        #endif
    }

    /// A request on the wire tells the running tool's environment, the field left out, from an empty one.
    func testARequestTellsNoEnvironmentFromAnEmptyOne() throws {
        let own = ["STATEUI_TALLY": "1"]
        var fields: [String: JSONValue] = ["build": .object([:]), "debugger": .bool(false)]
        let local = try JSONValue.object(fields).decode(RunRequest.self)
        XCTAssertEqual(HandedEnvironment(for: local, own: own).variables, own)
        XCTAssertEqual(try JSONValue(encoding: local), .object(fields))

        fields["environment"] = .object([:])
        let remote = try JSONValue.object(fields).decode(RunRequest.self)
        XCTAssertEqual(HandedEnvironment(for: remote, own: own).variables, [:])
        XCTAssertEqual(try JSONValue(encoding: remote), .object(fields))
    }

    /// A request refuses a null environment and a variable whose value is not a string.
    func testAMalformedEnvironmentIsRefused() {
        var fields: [String: JSONValue] = ["build": .object([:]), "debugger": .bool(false), "environment": .null]
        XCTAssertThrowsError(try JSONValue.object(fields).decode(RunRequest.self)) {
            XCTAssertEqual(($0 as? StrictDecodingError)?.unread, ["/environment"])
        }
        fields["environment"] = .object(["STATEUI_TALLY": .number(1)])
        XCTAssertThrowsError(try JSONValue.object(fields).decode(RunRequest.self)) {
            XCTAssertTrue($0 is DecodingError)
        }
    }

    /// An asker's empty value crosses to the other machine and replaces the desktop's own there.
    func testAnEmptyValueCrossesAndReplacesTheDesktopsOwn() throws {
        let asked = RunRequest(build: BuildRequest(host: .gtk))
        let sent = RemoteWork.handing(asked, own: ["STATEUI_TALLY": "", "PATH": "/caller"])
        let received = try JSONValue(encoding: sent).decode(RunRequest.self)
        let own = ["STATEUI_TALLY": "1", "STATEUI_INSPECT": "1", "PATH": "/desktop"]
        let environment = DesktopLaunch.environment(handing: HandedEnvironment(for: received, own: own), own: own)
        XCTAssertEqual(environment.set, ["STATEUI_TALLY": ""])
        XCTAssertEqual(environment.removed, ["STATEUI_INSPECT"])
    }

    #if canImport(NIOPosix)
    /// A page reads back every name and value as handed: an empty value, a literal percent escape, a delimiter.
    func testAPageReadsBackEveryNameAndValue() throws {
        let variables = ["STATEUI_EMPTY": "", "STATEUI_#&": "100% + %2B & = #é"]
        let query = WebLaunch.query(of: HandedEnvironment(of: variables))
        let page = try XCTUnwrap(URLComponents(string: "http://localhost/" + query))
        XCTAssertNil(page.fragment)
        XCTAssertEqual(page.queryItems, variables.keys.sorted().map { URLQueryItem(name: $0, value: variables[$0]) })
    }
    #endif
}
