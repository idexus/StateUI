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

    /// Every launch hands them in its platform's form, in their names' order: an extra of Android's start, a
    /// parameter of the page's address, a variable of a simulator's or a device's process - nothing where none is
    /// handed.
    func testEveryLaunchHandsTheVariablesInItsPlatformsForm() {
        let handed = HandedEnvironment(of: tool), none = HandedEnvironment(of: ["PATH": "/usr/bin"])
        XCTAssertEqual(AndroidLaunch.switches(handed), ["-e", "STATEUI_INSPECT", "1", "-e", "STATEUI_TALLY", "1"])
        XCTAssertEqual(AndroidLaunch.switches(none), [])
        #if canImport(NIOPosix)
        XCTAssertEqual(WebLaunch.query(of: handed), "?STATEUI_INSPECT=1&STATEUI_TALLY=1")
        XCTAssertEqual(WebLaunch.query(of: none), "")
        #endif
        #if os(macOS)
        XCTAssertEqual(DeviceLaunch.handing(handed), ["--environment-variables", #"{"STATEUI_INSPECT":"1","STATEUI_TALLY":"1"}"#])
        XCTAssertEqual(DeviceLaunch.handing(none), [])
        let simctl = SimulatorLaunch.environment(handing: handed).set
        XCTAssertEqual(simctl["SIMCTL_CHILD_STATEUI_TALLY"], "1")
        XCTAssertEqual(simctl["SIMCTL_CHILD_STATEUI_INSPECT"], "1")
        XCTAssertEqual(SimulatorLaunch.environment(handing: none).set.keys.filter { $0.hasPrefix("SIMCTL_CHILD_") }, [])
        #endif
    }
}
