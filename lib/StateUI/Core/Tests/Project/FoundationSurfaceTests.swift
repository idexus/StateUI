// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest

/// `StateUIFoundation` is the platform's C library behind one import, and the
/// model's days, times and zone names: an application that imports it meets
/// those and nothing else. What the foundation builds on the library - which
/// thread runs, the environment, the standard error - is the host's, behind
/// `@_spi(Host)`.
///
/// Design: docs/design/foundation/c-library.md
final class FoundationSurfaceTests: XCTestCase {
    /// Every foundation source, as `(path, text)`.
    private static func sources() throws -> [(path: String, text: String)] {
        try SourceTree.allSources().filter { $0.path.hasPrefix("StateUIFoundation/") }
    }

    /// The sources of the model's types, which `APISurfaceTests` records.
    private static let model = ["LocalDate.swift", "LocalDateTime.swift", "LocalTime.swift", "TimeZoneName.swift"]

    /// NOTHING PUBLIC BUT THE MODEL'S TYPES: every other declaration the
    /// foundation opens is the host's.
    func testItOpensTheModelsTypesAndNothingElse() throws {
        let every = try Self.sources()
        let sources = every.filter { source in !Self.model.contains { source.path.hasSuffix("/" + $0) } }
        XCTAssertEqual(every.count - sources.count, Self.model.count, "the model's types stand in a source each")
        XCTAssertFalse(sources.isEmpty, "no foundation source was read")

        for (path, text) in sources {
            for (number, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                let code = line.trimmingCharacters(in: .whitespaces)
                guard !code.hasPrefix("//"), code.range(of: #"\b(public|open)\s"#, options: .regularExpression) != nil
                else { continue }

                XCTAssertTrue(code.contains("@_spi(Host)"), "\(path):\(number + 1) opens `\(code)` to an "
                    + "application - the foundation passes its C library on and keeps its own for the host")
            }
        }
    }

    /// A CONDITION ASKS FOR A MODULE ONLY TO IMPORT IT: `canImport` stands
    /// before an import, and what a platform does is asked by `os()`.
    func testItAsksForAModuleOnlyToImportIt() throws {
        for (path, text) in try Self.sources() {
            let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespaces) }

            for (number, line) in lines.enumerated() where line.contains("canImport(") {
                let next = lines.dropFirst(number + 1).first { !$0.isEmpty } ?? ""

                XCTAssertTrue(next.hasPrefix("import ") || next.hasPrefix("@_exported import "),
                    "\(path):\(number + 1) asks `\(line)` and then does `\(next)` - what a platform does is "
                        + "asked by os()")
            }
        }
    }
}
