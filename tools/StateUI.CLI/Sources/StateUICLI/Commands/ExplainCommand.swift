// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import ArgumentParser
import Foundation
import StateUITooling
import StateUIToolingProtocol

struct ExplainCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "explain", abstract: "Shows a public StateUI symbol using the project's local reference.")

    @Argument(help: "A receiver or member, for example TextEditor or TextEditor.selection.")
    var symbol: String
    @Option(help: "A project or application directory. Defaults to the current directory.")
    var project: String?
    @Option(help: "An explicit StateUI checkout when working outside a project.")
    var checkout: String?
    @Option(help: "Restrict the platform evidence to this host.")
    var host: HostFamily?
    @Flag(help: "Include declarations, limitations, platform results, sources and a standalone example.")
    var full = false
    @Flag(help: "Look up a scenario ID in the project inventory.")
    var scenario = false
    @OptionGroup var output: OutputOptions

    func validate() throws {
        if project != nil && checkout != nil { throw ValidationError("Select either --project or --checkout.") }
    }

    func run() async throws {
        let directory = URL(fileURLWithPath: project ?? FileManager.default.currentDirectoryPath)
        if scenario {
            guard checkout == nil else { throw ValidationError("Select the project with --project.") }
            try await output.answer({
                try ToolingService().scenario(symbol, in: directory, host: host)
            }, text: { "\($0.id) — \($0.intent)\n\($0.initial)\n\($0.suite) \($0.test)" })
            return
        }
        let source = checkout.map { URL(fileURLWithPath: $0) }
        try await output.answer({
            try await ToolingService().explain(symbol, in: directory, checkout: source, host: host)
        }, text: { $0.text(full: full) })
    }
}

extension RepoCommand {
    struct Explain: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "explain", abstract: "Checks or records the checkout's symbol reference.",
            subcommands: [Record.self, Check.self])

        struct Record: AsyncParsableCommand {
            static let configuration = CommandConfiguration(abstract: "Writes verified symbol records in the checkout.")
            @OptionGroup var output: OutputOptions
            func run() async throws { try await Explain.build(update: true, output: output) }
        }

        struct Check: AsyncParsableCommand {
            static let configuration = CommandConfiguration(abstract: "Checks the reference against the compiler and handbook.")
            @OptionGroup var output: OutputOptions
            func run() async throws { try await Explain.build(update: false, output: output) }
        }

        static func build(update: Bool, output: OutputOptions) async throws {
            let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            try await output.answer({
                try await ToolingService().reference(in: root, record: update, reporter: BuildOptions.terminal)
            }, text: { $0 })
        }
    }
}
