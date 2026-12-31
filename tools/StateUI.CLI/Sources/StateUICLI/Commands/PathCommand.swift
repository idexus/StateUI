// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import ArgumentParser
import Foundation
import StateUITooling
import StateUIToolingProtocol

struct PathCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "path", abstract: "Works with path geometry.", subcommands: [Import.self])

    struct Import: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "import", abstract: "Converts SVG path data into a Swift PathGeometry expression.")

        @Option(help: "A UTF-8 file containing the d attribute's value alone.")
        var file: String

        @OptionGroup var output: OutputOptions

        func run() async throws {
            try await output.answer({
                let data: String
                do {
                    data = try String(contentsOf: URL(fileURLWithPath: file), encoding: .utf8)
                } catch {
                    throw ToolingError(.toolFailed, "Could not read \(file) as UTF-8. \(error.localizedDescription)")
                }
                do {
                    return try PathImport.swift(from: data)
                } catch {
                    throw ToolingError(.invalidConfiguration, "\(file): \(error)")
                }
            }, text: { $0 })
        }
    }
}
