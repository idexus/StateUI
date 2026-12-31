// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// A program a build or a run takes as a step - `codesign`, `actool`, `simctl` - which must succeed.
enum ToolStep {
    /// Runs `executable` with `arguments` in `environment`, for at most `limit`, and returns what it printed to its
    /// standard output, a line each.
    ///
    /// - Throws: ``ToolingError`` `TOOL_FAILED` with the last of what it said, where it failed.
    @discardableResult
    static func run(
        _ executable: ProcessExecutable, _ arguments: [String], environment: ProcessEnvironment = .inherited,
        limit: Duration = .seconds(120)
    ) async throws -> String {
        let said = Gathered()
        let request = ProcessRequest(executable, arguments: arguments, environment: environment, timeout: limit)
        let result = try await ProcessRunner().run(request, output: said.add)
        guard result.succeeded else {
            let words = (said.lines(of: .standardError) + said.lines(of: .standardOutput)).suffix(5).joined(separator: "\n")
            let program = switch executable {
            case .name(let name): name
            case .path(let path): URL(fileURLWithPath: path).lastPathComponent
            }
            throw ToolingError(.toolFailed, "\(name(program, asked: arguments)) refused - \(ending(result, limit: limit)):\n\(words)")
        }
        return said.lines(of: .standardOutput).joined(separator: "\n")
    }

    /// The words naming a step of `program` asked `arguments`: the program and what it was asked first.
    static func name(_ program: String, asked arguments: [String]) -> String {
        // adb's `-s <serial>` points it at a device: what it is asked follows.
        let asked = program == "adb" && arguments.first == "-s" ? Array(arguments.dropFirst(2)) : arguments
        // xcrun and adb's shell run another's program: that one and what it was asked name the step.
        let runsAnother = program == "xcrun" || (program == "adb" && asked.first == "shell")
        return ([program] + asked.prefix(runsAnother ? 2 : 1)).joined(separator: " ")
    }

    /// How a step that failed ended, in words: a step saying nothing is still told apart.
    static func ending(_ result: ProcessResult, limit: Duration) -> String {
        switch (result.stop, result.termination) {
        case (.timeout?, _): "it ran past \(limit)"
        case (.cancellation?, _): "it was cancelled"
        case (nil, .exited(let status)): "it exited with status \(status)"
        case (nil, .signaled(let signal)): "signal \(signal) ended it"
        }
    }

    /// Runs `executable` with `arguments` to its end even where the caller was cancelled: a stop's own step.
    static func regardless(_ executable: ProcessExecutable, _ arguments: [String]) async {
        await Task.detached {
            _ = try? await ProcessRunner().run(ProcessRequest(executable, arguments: arguments, timeout: .seconds(30)))
        }.value
    }
}
