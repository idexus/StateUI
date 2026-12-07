// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import Synchronization
import XCTest

final class SimulatorLaunchTests: XCTestCase {
    /// A launch simctl refuses is told by simctl's own words and how it ended, as every step's refusal is.
    func testALaunchRefusedSaysWhatSimctlSaid() async throws {
        #if os(macOS)
        let logs = FileManager.default.temporaryDirectory.appendingPathComponent("launch-\(UUID().uuidString)")
        let launch = SimulatorLaunch(
            simulator: Destination(id: "none", udid: "no-such-device", name: "None", kind: .simulator, version: "27.0"),
            bundle: logs.appendingPathComponent("None.app"), identifier: "com.example.none", holding: .held, logs: logs,
            environment: HandedEnvironment(of: [:]))
        do {
            _ = try await launch.launch(
                held: false, out: logs.appendingPathComponent("out"), err: logs.appendingPathComponent("err"), told: { _ in })
            XCTFail("a launch on no simulator started")
        } catch let error as ToolingError {
            XCTAssertTrue(error.message.contains("xcrun simctl launch refused - it exited with status"), error.message)
            XCTAssertTrue(error.message.contains("Invalid device: no-such-device"), error.message)
        }
        #else
        throw XCTSkip("simctl is a Mac's")
        #endif
    }

    /// A launch simctl refuses is asked once more, the run told so, once the simulator says it has booted: a simulator
    /// slow after a build refuses a launch it then makes.
    func testALaunchRefusedOnceIsAskedOnceMore() async throws {
        #if os(macOS)
        let simctl = Simctl(refusing: 1)
        let told = Told()
        let (launch, out, err) = Self.launch(simctl)
        let process = try await launch.launch(held: false, out: out, err: err, told: told.add)
        XCTAssertEqual(process, 4242)
        XCTAssertEqual(simctl.verbs, ["launch", "spawn", "bootstatus", "launch"])
        XCTAssertEqual(told.lines.count, 1, "\(told.lines)")
        XCTAssertTrue(told.lines.first?.contains("asked once more") ?? false, "\(told.lines)")
        XCTAssertTrue(told.lines.first?.contains("No such process") ?? false, "\(told.lines)")
        #else
        throw XCTSkip("simctl is a Mac's")
        #endif
    }

    /// A launch refused twice says what tells its reasons apart: what launchd lists of the application, and the last
    /// of what it wrote to each stream.
    func testALaunchRefusedTwiceSaysWhatLaunchdAndTheApplicationSaid() async throws {
        #if os(macOS)
        let simctl = Simctl(refusing: 2, listing: "-\t11\tUIKitApplication:com.example.none[1a2b][rb-legacy]")
        let (launch, out, err) = Self.launch(simctl)
        try FileManager.default.createDirectory(at: out.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "started\n".write(to: out, atomically: true, encoding: .utf8)
        try "a first line\nthe last word before it ended\n".write(to: err, atomically: true, encoding: .utf8)
        do {
            _ = try await launch.launch(held: false, out: out, err: err, told: { _ in })
            XCTFail("a launch refused twice started")
        } catch let error as ToolingError {
            XCTAssertEqual(simctl.verbs, ["launch", "spawn", "bootstatus", "launch", "spawn"])
            for said in ["No such process", "-\t11\tUIKitApplication:com.example.none", "started",
                         "the last word before it ended"] {
                XCTAssertTrue(error.message.contains(said), "\(said) missing from: \(error.message)")
            }
        }
        #else
        throw XCTSkip("simctl is a Mac's")
        #endif
    }

    #if os(macOS)
    /// A launch with `simctl` in place of `xcrun simctl`, its streams' two files in a folder of its own.
    private static func launch(_ simctl: Simctl) -> (SimulatorLaunch, URL, URL) {
        let logs = FileManager.default.temporaryDirectory.appendingPathComponent("launch-\(UUID().uuidString)")
        var launch = SimulatorLaunch(
            simulator: Destination(id: "none", udid: "the-udid", name: "None", kind: .simulator, version: "27.0"),
            bundle: logs.appendingPathComponent("None.app"), identifier: "com.example.none", holding: .held, logs: logs,
            environment: HandedEnvironment(of: [:]))
        launch.simctl = { arguments, _, _ in try simctl.asked(arguments) }
        return (launch, logs.appendingPathComponent("stdout.log"), logs.appendingPathComponent("stderr.log"))
    }

    /// `simctl` refusing its first `refusing` launches as CI's iPad's did, then naming process 4242; launchd's list
    /// holds `listing`.
    private final class Simctl: Sendable {
        let refusing: Int
        let listing: String
        private let said = Mutex<[String]>([])

        init(refusing: Int, listing: String = "") {
            (self.refusing, self.listing) = (refusing, listing)
        }

        /// The verb of each call, in order.
        var verbs: [String] { said.withLock { $0 } }

        func asked(_ arguments: [String]) throws -> String {
            let verb = arguments.first ?? ""
            let launches = said.withLock { verbs in
                verbs.append(verb)
                return verbs.filter { $0 == "launch" }.count
            }
            switch verb {
            case "launch" where launches <= refusing:
                throw ToolingError(.toolFailed, "xcrun simctl launch refused - it exited with status 3:\n"
                    + "Simulator device failed to launch com.example.none.\nNo such process")
            case "launch": return "com.example.none: 4242"
            case "spawn": return "PID\tStatus\tLabel\n" + listing
            default: return ""
            }
        }
    }

    /// What the run was told.
    private final class Told: Sendable {
        private let said = Mutex<[String]>([])
        var lines: [String] { said.withLock { $0 } }
        func add(_ line: String) { said.withLock { $0.append(line) } }
    }
    #endif
}
