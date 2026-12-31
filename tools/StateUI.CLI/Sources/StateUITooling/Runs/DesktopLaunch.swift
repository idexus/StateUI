// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol
import Synchronization

/// A desktop head of this machine - AppKit's, GTK's, WinUI's - started from its program and followed until it ends, its
/// output told as it comes - here, or on another machine asking it. A GTK head is installed first and a copy of it running stopped: a GTK
/// application is one instance; under gdb, each GTK critical's stack and a crash's are said as they come; held for LLDB,
/// the toolchain's `lldb-dap` starts it. Cancelled, the program is stopped with everything it started.
/// Design: docs/design/tooling/runs.md#a-desktop-head
struct DesktopLaunch: Sendable {
    /// What the program is handed of the asking tool's environment, in place of the running tool's own.
    var handed: HandedEnvironment

    /// Readies `built`'s program to start: a GTK head installed for the user, a copy of it running stopped.
    static func ready(_ built: BuildResult) async throws {
        guard built.host == .gtk else { return }
        let program = try FileURI.url(built.programUri)
        _ = try await ApplicationInstaller().install(try FileURI.url(built.folderUri))
        _ = try? await ProcessRunner().run(ProcessRequest(.name("pkill"), arguments: ["-f", "^\(program.path)( |$)"]))
    }

    /// Runs `built`'s program - a GTK head's under gdb where `underGDB`, held by `lldb-dap` for LLDB where `held` - and
    /// follows it.
    func run(_ built: BuildResult, underGDB: Bool = false, held: Bool = false, reporter: RunReporter) async throws -> RunResult {
        let program = try FileURI.url(built.programUri)
        try await Self.ready(built)
        if held { return try await self.held(built, program: program, reporter: reporter) }
        let commands = FileManager.default.temporaryDirectory.appendingPathComponent("stateui-gdb-\(UUID().uuidString).cmd")
        defer { try? FileManager.default.removeItem(at: commands) }
        if underGDB { try Data(GTKHead.gdbCommands(for: built.architecture).utf8).write(to: commands) }
        reporter.started(LaunchedApplication(build: built, process: nil, held: false))
        let said = reporter.output
        let result = try await ProcessRunner().run(
            Self.request(program, gdbCommands: underGDB ? commands : nil, handing: handed, own: ProcessInfo.processInfo.environment),
            output: { line in if !underGDB || !Self.gdbNoise(line.text) { said(line) } })
        try Task.checkCancellation()
        return RunResult(launched: LaunchedApplication(build: built, process: nil, held: false), exitStatus: Int(result.exitStatus))
    }

    /// `program` held for LLDB by the toolchain's `lldb-dap`, listening on a free port of the loopback, which starts
    /// the program as the editor's debugger asks; the way said once it listens, the port held for a relay while it runs.
    private func held(_ built: BuildResult, program: URL, reporter: RunReporter) async throws -> RunResult {
        guard let adapter = ToolResolver().lldbDap else {
            throw ToolingError(.missingToolchain, "lldb-dap is not here: it comes with the Swift toolchain, beside swift.")
        }
        let port = try DebugPorts.free()
        return try await DebugPorts.holding(port) {
            let launched = LaunchedApplication(
                build: built, process: nil, held: true, debugger: DebugDescriptors.adapter(program: program, port: port))
            let result = try await ProcessRunner().run(
                Self.adapterRequest(adapter, port: port, handing: handed, own: ProcessInfo.processInfo.environment),
                output: Self.announcing(output: reporter.output, started: { reporter.started(launched) }))
            try Task.checkCancellation()
            return RunResult(launched: launched, exitStatus: Int(result.exitStatus))
        }
    }

    /// The output of an adapter's run: each line told to `output`, and `started` told once, as the adapter says it
    /// listens - a debugger connecting before then would find no one.
    static func announcing(
        output: @escaping @Sendable (ProcessOutput) -> Void, started: @escaping @Sendable () -> Void
    ) -> @Sendable (ProcessOutput) -> Void {
        let told = Mutex(false)
        return { line in
            output(line)
            if line.text.hasPrefix("Listening for:"), told.withLock({ was in defer { was = true }; return !was }) { started() }
        }
    }

    /// Whether gdb's `line` is its word on a Clang module's debug information, which it cannot read as split DWARF.
    static func gdbNoise(_ line: String) -> Bool {
        line.hasPrefix("During symbol reading: Could not find DWO CU ") && line.contains(".pcm(")
    }

    /// What starts the toolchain's `adapter`, listening on `port` of the loopback, which starts the program in its own
    /// environment: what is `handing` in place of the `STATEUI_` variables of `own`.
    static func adapterRequest(_ adapter: URL, port: UInt16, handing: HandedEnvironment, own: [String: String]) -> ProcessRequest {
        ProcessRequest(
            .path(adapter.path), arguments: ["--connection", "listen://127.0.0.1:\(port)"],
            environment: Self.environment(handing: handing, own: own))
    }

    /// The running tool's environment with what is `handing` in place of the `STATEUI_` variables of `own`.
    static func environment(handing: HandedEnvironment, own: [String: String]) -> ProcessEnvironment {
        let mine = own.keys.filter { $0.hasPrefix("STATEUI_") }.reduce(ProcessEnvironment.inherited) { $0.removing($1) }
        return handing.sorted.reduce(mine) { $0.setting($1.name, to: $1.value) }
    }

    /// What starts `program`: itself, or gdb running it with the commands in `gdbCommands` - Swift's own backtrace off,
    /// as gdb tells the stack - with what is `handing` in place of the `STATEUI_` variables of `own`, the running
    /// tool's environment, which gdb hands the program it runs.
    static func request(_ program: URL, gdbCommands: URL?, handing: HandedEnvironment, own: [String: String]) -> ProcessRequest {
        let environment = Self.environment(handing: handing, own: own)
        guard let gdbCommands else { return ProcessRequest(.path(program.path), environment: environment) }
        return ProcessRequest(
            .name("gdb"), arguments: ["-batch", "-x", gdbCommands.path, "--args", program.path],
            environment: environment.setting("SWIFT_BACKTRACE", to: "enable=no"))
    }
}
