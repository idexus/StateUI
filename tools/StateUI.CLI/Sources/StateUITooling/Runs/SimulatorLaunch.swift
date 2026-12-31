// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import Darwin
import Foundation
import StateUIToolingProtocol

/// A UIKit head started on a simulator - booted first where it is not - and followed until it ends; a stop ends it.
/// `simctl launch` returns once the application started, its output going to two files the run reads, so no
/// launching process outlives the run.
/// Design: docs/design/tooling/runs.md#on-a-simulator
struct SimulatorLaunch {
    var simulator: Destination
    var bundle: URL
    var identifier: String
    /// How the simulator is held while the application is installed and started.
    var holding: DeviceUse
    /// The folder the application's two streams are written in.
    var logs: URL
    /// What the run hands the application of the tool's environment.
    var environment: HandedEnvironment
    /// `xcrun simctl` asked `arguments` in `environment` for at most `limit`: a step that must succeed, its standard
    /// output returned.
    var simctl: @Sendable (_ arguments: [String], _ environment: ProcessEnvironment, _ limit: Duration) async throws -> String
        = { arguments, environment, limit in
            try await ToolStep.run(.name("xcrun"), ["simctl"] + arguments, environment: environment, limit: limit)
        }

    /// `simctl`'s own environment, handing the application `environment`: simctl hands it each variable named
    /// `SIMCTL_CHILD_<name>` as `<name>` - the running tool's own of them, in `own`, let go of.
    static func environment(handing environment: HandedEnvironment, own: [String: String]) -> ProcessEnvironment {
        let mine = own.keys.filter { $0.hasPrefix("SIMCTL_CHILD_STATEUI_") }.reduce(ProcessEnvironment.inherited) { $0.removing($1) }
        return environment.sorted.reduce(mine) { $0.setting("SIMCTL_CHILD_\($1.name)", to: $1.value) }
    }

    func run(_ built: BuildResult, held: Bool, reporter: RunReporter) async throws -> RunResult {
        reporter.build.progress("booting \(simulator.name)")
        try await ToolStep.run(.name("xcrun"), ["simctl", "bootstatus", simulator.udid, "-b"], limit: .seconds(300))
        _ = try? await ToolStep.run(.name("open"), ["-a", "Simulator", "--args", "-CurrentDeviceUDID", simulator.udid])
        let onSimulator = try await holding.lease(
            simulator.udid, for: "\(identifier) starting on \(simulator.name)", reporter: reporter.build)
        defer { onSimulator?.release() }
        reporter.build.progress("installing on \(simulator.name)")
        try await ToolStep.run(.name("xcrun"), ["simctl", "install", simulator.udid, bundle.path], limit: .seconds(300))

        let files = FileManager.default
        try files.createDirectory(at: logs, withIntermediateDirectories: true)
        let (out, err) = (logs.appendingPathComponent("stdout.log"), logs.appendingPathComponent("stderr.log"))
        for file in [out, err] { try? files.removeItem(at: file) }
        reporter.build.progress("starting \(identifier)")
        let process = try await launch(held: held, out: out, err: err, told: reporter.build.progress)
        let launched = LaunchedApplication(
            build: built, process: process, held: held, debugger: held ? DebugDescriptors.simulator(process: process) : nil)
        reporter.started(launched)
        onSimulator?.release()

        var tails = [FileTail(out, as: .standardOutput), FileTail(err, as: .standardError)]
        while Self.alive(process) {
            if Task.isCancelled {
                await ToolStep.regardless(.name("xcrun"), ["simctl", "terminate", simulator.udid, identifier])
                for index in tails.indices { tails[index].read(end: true).forEach(reporter.output) }
                throw CancellationError()
            }
            for index in tails.indices { tails[index].read().forEach(reporter.output) }
            try? await Task.sleep(for: .milliseconds(200))
        }
        for index in tails.indices { tails[index].read(end: true).forEach(reporter.output) }
        return RunResult(launched: launched, exitStatus: nil)
    }

    /// The process `simctl launch` started of the application, its two streams written to `out` and `err`. A launch
    /// simctl refuses is asked once more, `told` so with what it found, once the simulator says it has booted: a
    /// simulator slow after a build refuses a launch it then makes.
    /// Design: docs/design/tooling/runs.md#on-a-simulator
    ///
    /// - Throws: ``ToolingError`` `TOOL_FAILED` with what simctl said each time, how it ended, what launchd lists of
    ///   the application and the last of what it wrote, where the second launch started none either.
    func launch(held: Bool, out: URL, err: URL, told: @Sendable (String) -> Void) async throws -> Int {
        let asked = ["launch", "--terminate-running-process"] + (held ? ["--wait-for-debugger"] : [])
            + ["--stdout=\(out.path)", "--stderr=\(err.path)", simulator.udid, identifier]
        let environment = Self.environment(handing: environment, own: ProcessInfo.processInfo.environment)
        let said: String
        do {
            said = try await simctl(asked, environment, .seconds(60))
        } catch let first as ToolingError {
            told("\(identifier) did not start on \(simulator.name), asked once more: \(first.message)\n"
                + (await found(out: out, err: err)))
            do {
                _ = try await simctl(["bootstatus", simulator.udid, "-b"], .inherited, .seconds(300))
                said = try await simctl(asked, environment, .seconds(60))
            } catch let refused as ToolingError {
                throw ToolingError(.toolFailed, "\(identifier) did not start on \(simulator.name): \(first.message)\n"
                    + "Asked once more: \(refused.message)\n" + (await found(out: out, err: err)))
            }
        }
        guard let process = said.split(separator: ":").last.flatMap({ Int($0.trimmingCharacters(in: .whitespaces)) }) else {
            throw ToolingError(.toolFailed, "\(identifier) did not start on \(simulator.name): simctl launch named no process"
                + " - it said \"\(said)\"")
        }
        return process
    }

    /// What tells a refused launch's reasons apart: what launchd lists of the application - a process of it that
    /// never ended, one a stopped debugserver holds, or one that ended and how - and the last of what it wrote.
    func found(out: URL, err: URL) async -> String {
        let listed = (try? await simctl(["spawn", simulator.udid, "launchctl", "list"], .inherited, .seconds(30)))?
            .split(separator: "\n").filter { $0.contains(identifier) } ?? []
        var lines = [listed.isEmpty ? "launchd lists no process of it" : "launchd lists: " + listed.joined(separator: "; ")
            + " - a number first is an earlier process of it that never ended, one a stopped debugserver holds; a"
            + " dash one that ended, its status second"]
        for (stream, file) in [("standard output", out), ("standard error", err)] {
            let last = ((try? String(contentsOf: file, encoding: .utf8)) ?? "").split(separator: "\n").suffix(5)
            lines.append(last.isEmpty ? "its \(stream) holds nothing" : "its \(stream) ends:\n" + last.joined(separator: "\n"))
        }
        return lines.joined(separator: "\n")
    }

    /// Whether process `process` of this Mac still runs - a held one too.
    static func alive(_ process: Int) -> Bool {
        kill(pid_t(process), 0) == 0 || errno == EPERM
    }
}
#endif
