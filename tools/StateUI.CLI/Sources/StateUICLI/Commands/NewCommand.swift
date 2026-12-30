// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import ArgumentParser
import Foundation
import StateUITooling
import StateUIToolingProtocol

/// `stateui new`: an application or component from a checkout.
struct NewCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "new",
        abstract: "Makes an application or a reusable component package."
    )

    enum Kind: String, ExpressibleByArgument { case application, component }

    @Option(help: "What to create. A component is a Swift library with tests.")
    var kind: Kind = .application

    @Argument(help: "The package name: letters and digits, starting with a letter.")
    var name: String

    @Option(help: "What names it to every platform, such as pl.example.notes; com.example.<name> when left out.")
    var identifier: String?

    @Option(help: "The hosts it has a head for, a comma apart - appkit,web,winui; every host when left out.")
    var platforms: String?

    @Option(help: "The folder it is made in; the working directory when left out.")
    var directory: String?

    @Option(help: "The StateUI checkout it builds with; the one holding the folder, or beside it, when left out.")
    var checkout: String?

    @Flag(help: "Use the standalone application's own workflow in AGENTS.md instead of StateUI's authoring guide.")
    var noAuthoring = false

    @OptionGroup var output: OutputOptions

    func run() async throws {
        let here = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let parent = directory.map { URL(fileURLWithPath: $0) } ?? here
        let library = checkout.map { URL(fileURLWithPath: $0) }
        if kind == .component {
            guard identifier == nil, platforms == nil, !noAuthoring else {
                throw ValidationError("--identifier, --platforms and --no-authoring apply only to applications.")
            }
            try await output.answer({ try ToolingService().createComponent(name, in: parent, from: library) }) {
                "Created \($0)"
            }
            return
        }
        let hosts = try platforms.map { try Self.hosts($0) }
        try await output.answer({
            try await ToolingService().createApplication(
                name, identifier: identifier, platforms: hosts, in: parent, from: library, authoring: !noAuthoring)
        }) { creation in
            let made = (try? FileURI.url(creation.createdUris.first ?? "").path) ?? ""
            return "Created \(made)\n" + ProjectCommand.Describe.words(creation.project)
        }
    }

    /// The hosts `list` names, a comma apart.
    static func hosts(_ list: String) throws -> [HostFamily] {
        try list.split(separator: ",").map { word in
            let named = word.trimmingCharacters(in: .whitespaces)
            guard let host = HostFamily(rawValue: named) else {
                throw ValidationError("No host is \(named): appkit, uikit, android, winui, gtk or web.")
            }
            return host
        }
    }
}
