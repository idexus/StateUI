// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import ArgumentParser
import Foundation
import StateUITooling
import StateUIToolingProtocol

/// What names one build: the project, the application, its host, configuration, architecture and device.
struct BuildOptions: ParsableArguments {
    @Option(help: "A folder of the project; the working directory when left out.")
    var project: String?

    @Option(help: "The application, where the project holds more than one.")
    var application: String?

    @Option(help: "The host it is built for: appkit, uikit, android, winui, gtk or web; the one chosen (stateui settings) when left out.")
    var host: HostFamily?

    @Option(help: "debug or release; debug for a build and a run, release for a package.")
    var configuration: BuildConfiguration?

    @Option(help: "The architecture it is built for; left out, this machine's for AppKit, WinUI and GTK, the device's for UIKit and Android, the guest's for GTK and WinUI in a guest - on Windows arm64 or x86_64, the other run by Windows' emulation.")
    var architecture: Architecture?

    @Option(help: "A UIKit head's device or simulator, an Android head's device or emulator, a Web head's browser, a GTK or WinUI head's guest on a Mac, by name or id (stateui devices --host <host>); left out, the one chosen for the host (stateui settings), else the booted simulator, else an iPhone - the only Android device running.")
    var device: String?

    @Option(help: "A machine paired with the project (stateui remote list) whose device --device names - its simulator or iPhone, its Android device, its browser - which builds and runs the head; left out, the device is this machine's.")
    var machine: String?

    @Option(name: .customLong("trait"), help: "A trait of the application's head the build enables, beside its host's - one the head's Package.swift declares; given again for another.")
    var traits: [String] = []

    /// The request these options name, laid in `output` where given.
    func request(output: String? = nil) -> BuildRequest {
        BuildRequest(
            projectUri: project.map { FileURI.string(URL(fileURLWithPath: $0)) }, application: application, host: host,
            configuration: configuration, architecture: architecture, device: device, machine: machine,
            outputUri: output.map { FileURI.string(URL(fileURLWithPath: $0)) }, traits: traits.isEmpty ? nil : traits)
    }

    /// The folder a project is read from where none is named.
    var here: URL { URL(fileURLWithPath: FileManager.default.currentDirectoryPath) }

    /// What a build says on the terminal: its progress and its programs' words on standard error, so standard
    /// output holds the result alone.
    static var terminal: BuildReporter {
        BuildReporter(
            progress: { FileHandle.standardError.write(Data("stateui: \($0)\n".utf8)) },
            output: { FileHandle.standardError.write(Data(($0.text + "\n").utf8)) })
    }

    /// The words naming the device or simulator a build was for, where it was for one.
    static func destination(of built: BuildResult) -> String {
        built.destination.map { " for \($0.name) (\($0.kind.rawValue), \($0.version))\($0.machine.map { " on \($0)" } ?? "")" } ?? ""
    }

    /// An operation's id of its own.
    static var operation: String { "cli-\(UUID().uuidString.lowercased())" }
}

extension BuildConfiguration: ExpressibleByArgument {}
extension Architecture: ExpressibleByArgument {}

/// `stateui build`: an application built for a host and published.
struct BuildCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "build", abstract: "Builds an application for a host and publishes what it built.")

    @OptionGroup var build: BuildOptions
    @OptionGroup var output: OutputOptions

    func run() async throws {
        try await output.answer({
            try await ToolingService().build(build.request(), in: build.here, operation: BuildOptions.operation, reporter: BuildOptions.terminal)
        }) { built in "Built \(FileURI.shown(built.programUri))\(BuildOptions.destination(of: built))" }
    }
}

/// `stateui package`: an application built for release and laid out to be shipped.
struct PackageCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "package", abstract: "Builds an application for release and lays it out to be shipped.")

    @OptionGroup var build: BuildOptions

    @Option(help: "The folder it is laid in, made anew; <workspace>/artifacts/<Name>/<Host> when left out.")
    var output: String?

    @OptionGroup var format: OutputOptions

    func run() async throws {
        try await format.answer({
            try await ToolingService().package(
                build.request(output: output), in: build.here, operation: BuildOptions.operation, reporter: BuildOptions.terminal)
        }) { laid in "Packaged \((try? FileURI.url(laid.folderUri).path) ?? laid.folderUri)\(BuildOptions.destination(of: laid))" }
    }
}

/// `stateui run`: an application built, then run in the foreground until it ends or Ctrl+C stops it - an AppKit
/// head on this Mac, a UIKit or Android head on its device, simulator or emulator, a page in a browser, a GTK or WinUI
/// head on this machine or another - its output followed.
struct RunCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "run", abstract: "Builds an application and runs it in the foreground; Ctrl+C stops it.")

    @OptionGroup var build: BuildOptions

    @Option(help: "A Web head's page's port; 8460, else another free, when left out.")
    var port: Int?

    @Option(help: "A Web head's page served on this machine alone, loopback, or shared with the network, lan.")
    var listen: String?

    @Flag(help: "Ready LLDB: a UIKit head starts held until it attaches, an Android head with the debugger's server in its sandbox, a GTK or WinUI head held by the toolchain's lldb-dap, a page in Safari reached through Safari's WebAssembly debugger - the way said as it starts.")
    var debugger = false

    @Flag(help: "A GTK head runs under gdb, each GTK critical's stack and a crash's said as they come.")
    var gdb = false

    func run() async throws {
        do {
            let request = try ApplicationBuilder.chosen(build.request(), in: build.here)
            let remotes = try RemoteMachines(project: build.project.map { URL(fileURLWithPath: $0) } ?? build.here).list()
            if let host = request.host, try host != .appkit || RemoteWork.asks(request, remotes: remotes) {
                guard listen == nil || ["loopback", "lan"].contains(listen ?? "") else {
                    throw ToolingError(.invalidConfiguration, "--listen is loopback or lan.")
                }
                let ran = try await ToolingService().run(
                    RunRequest(build: request, debugger: debugger, gdb: gdb ? true : nil, port: port, lan: listen.map { $0 == "lan" }), in: build.here,
                    operation: BuildOptions.operation,
                    reporter: RunReporter(
                        build: BuildOptions.terminal, started: { FileHandle.standardError.write(Data((Self.words($0) + "\n").utf8)) },
                        output: { line in
                            (line.stream == .standardError ? FileHandle.standardError : FileHandle.standardOutput)
                                .write(Data((line.text + "\n").utf8))
                        }))
                // A desktop head's end is the command's: a crash under gdb, its signal's.
                if let status = ran.failureStatus { throw ExitCode(status) }
                return
            }
            let built = try await ToolingService().build(request, in: build.here, operation: BuildOptions.operation, reporter: BuildOptions.terminal)
            let program = try FileURI.url(built.programUri)
            FileHandle.standardError.write(Data("stateui: running \(program.path)\n".utf8))
            let started = ProcessRequest(.path(program.path), streams: .terminal)
            let result = try await ProcessRunner().run(started)
            if result.exitStatus != 0 { throw ExitCode(result.exitStatus) }
        } catch let error as ToolingError {
            try OutputFormat.text.write(error)
            throw ExitCode(ExitStatus.of(error))
        }
    }

    /// What a run says as its application starts: where, as which process, whether it waits for a debugger, and the
    /// commands that bring LLDB to it, where the run readied one.
    static func words(_ launched: LaunchedApplication) -> String {
        let place = launched.build.destination.map { " on \($0.name)" } ?? ""
        let process = launched.process.map { ", process \($0)" } ?? ""
        let lldb = launched.debugger.flatMap { way -> String? in
            guard way.kind == .lldb else { return nil }
            if let port = way.adapterPort {
                return "\nstateui: lldb-dap reaches it at 127.0.0.1:\(port), launching \(way.programUri.map(FileURI.shown) ?? "its program")"
                    + (way.initCommands.isEmpty ? "" : " after: " + way.initCommands.joined(separator: "; "))
            }
            let attach = way.attachCommands.isEmpty ? way.process.map { ["process attach --pid \($0)"] } ?? [] : way.attachCommands
            return "\nstateui: LLDB reaches it with: " + (way.initCommands + attach).joined(separator: "; ")
        } ?? ""
        if let url = launched.url { return "stateui: serving \(launched.build.application) at \(url)\(lldb)" }
        return "stateui: started \(launched.build.application)\(place)\(process)\(launched.held ? ", held for a debugger" : "")\(lldb)"
    }
}

/// `stateui install`: a built application installed where its host shows it, never built again - a GTK head's desktop
/// entry and icon for the user.
struct InstallCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "install", abstract: "Installs a built application where its host shows it: a GTK head's desktop entry and icon.")

    @Option(help: "The artifact's folder, as stateui build said it.")
    var artifact: String

    @OptionGroup var output: OutputOptions

    func run() async throws {
        try await output.answer({ try await ToolingService().install(URL(fileURLWithPath: artifact)) }) { installed in
            installed.writtenUris.isEmpty ? "Nothing to install." : installed.writtenUris.map { "Wrote \((try? FileURI.url($0).path) ?? $0)" }.joined(separator: "\n")
        }
    }
}
