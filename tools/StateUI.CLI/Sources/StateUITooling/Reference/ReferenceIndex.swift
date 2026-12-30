// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// A checkout owns the records and the evidence behind them. No receiver or recipe list is built into the reader.
/// Design: docs/design/tooling/explain.md#records
struct ReferenceIndex: Codable, Sendable {
    static let schema = 1
    static let location = "lib/StateUI/exports/explain"
    static let symbols = "symbols.jsonl"

    struct Manifest: Codable, Sendable {
        let schema: Int
        let version: String
        let fingerprint: String
        let files: [String: String]
        let swift: String
        let target: String
        let tool: String
        let features: [String]
        let conditions: [String]
    }

    struct Symbol: Codable, Sendable {
        let module: String
        let kind: String
        let name: String
        let signature: String
        let documentation: String?
        let source: String?
        let line: Int?

        /// The name an author writes: a member the library adds to a type of its models' module is recorded under that module's.
        var spelling: String { Self.spelling(name) }

        static func spelling(_ name: String) -> String {
            let borrowed = "@StateUIFoundation"
            return name.hasPrefix(borrowed) ? String(name.dropFirst(borrowed.count)) : name
        }

        var receiver: String { spelling.split(separator: ".").dropLast().joined(separator: ".") }
        var member: String { String(name.split(separator: ".").last ?? "").components(separatedBy: "(")[0] }
    }

    struct Example: Codable, Sendable {
        let document: String
        let line: Int
        let source: String
        let compiled: String
    }

    struct Contract: Codable, Sendable {
        let key: String
        let kind: String
        let layer: String
        let document: String
        let line: Int
    }

    struct Recipe: Codable, Sendable {
        let guide: String
        let code: String
        let test: String
        let run: String
    }

    struct Evidence: Codable, Sendable {
        var contracts: [String: Contract] = [:]
        var unavailable: [String: String] = [:]
        var examples: [String: Example] = [:]
        var exampleFor: [String: String] = [:]
        var gallery: [String: [String]] = [:]
        var recipes: [String: Recipe] = [:]
        var marks: [String: [String: String]] = [:]
    }

    let manifest: Manifest
    let declarations: [Symbol]
    let evidence: Evidence

    static func issue(_ code: String, _ detail: String) -> ToolingError {
        ToolingError(ToolingErrorCode(rawValue: "EXPLAIN_" + code), detail)
    }

    static func load(_ root: URL) throws -> Self {
        let directory = root.appendingPathComponent(location)
        let manifestURL = directory.appendingPathComponent("manifest.json")
        guard FileManager.default.fileExists(atPath: manifestURL.path) else {
            throw issue("NO_INDEX", "No reference index at \(directory.path). Read \(root.path)/lib/StateUI/exports/api and verify the call with the project's compiler.")
        }
        let decoder = JSONDecoder()
        let bytes = try Data(contentsOf: manifestURL)
        let schema = (try? JSONSerialization.jsonObject(with: bytes) as? [String: Any])?["schema"] as? Int
        guard schema == Self.schema else { throw issue("UNKNOWN_SCHEMA", "Unsupported reference schema at \(manifestURL.path).") }
        let manifest = try decoder.decode(Manifest.self, from: bytes)
        guard try fingerprint(root) == manifest.fingerprint else {
            throw issue("STALE_INDEX", "The checkout has changed. Run stateui repo explain record in \(root.path).")
        }
        func file(_ name: String) throws -> Data {
            let url = directory.appendingPathComponent(name)
            guard let data = try? Data(contentsOf: url), SHA256.hex(data) == manifest.files[name] else {
                throw issue("INVALID_INDEX", "Missing or changed record \(url.path). Run stateui repo explain check.")
            }
            return data
        }
        let declarations = try file(symbols).split(separator: 10).map { try decoder.decode(Symbol.self, from: Data($0)) }
        let evidence = try decoder.decode(Evidence.self, from: file("evidence.json"))
        return ReferenceIndex(manifest: manifest, declarations: declarations, evidence: evidence)
    }

    static func fingerprint(_ root: URL) throws -> String {
        var parts = Data()
        var folders = ["lib/StateUI/Core/Sources", "lib/StateUI/Foundation/Sources", "lib/StateUI/StateUI.Testing/Sources",
                       RecipePackages.shared, "lib/StateUI/exports/api", "lib/StateUI/exports/marks",
                       "docs", "apps/Gallery/Sources/Samples"]
        var files = ["README.md", "Package.swift", "stateui-tests.json", "lib/StateUI/StateUI.Testing/Package.swift",
                     "apps/Gallery/Tests/GalleryTests/DocumentationExamplesTests.swift",
                     "apps/Gallery/Tests/GalleryTests/ReferenceCalls.swift",
                     "lib/StateUI/StateUI.Conformance/revisions.txt"]
        for package in try RecipePackages(in: root).applications.values.sorted() {
            folders += [package + "/Sources", package + "/Tests"]
            files.append(package + "/Package.swift")
        }
        for folder in folders {
            let url = root.appendingPathComponent(folder)
            guard let scan = FileManager.default.enumerator(atPath: url.path) else { continue }
            for case let file as String in scan where file.hasSuffix(".swift") || file.hasSuffix(".md") || file.hasSuffix(".txt") {
                let path = folder + "/" + file.replacingOccurrences(of: "\\", with: "/")
                if !["docs/design/", "docs/assets/", "docs/hosts/", "docs/internals/"].contains(where: path.hasPrefix) {
                    files.append(path)
                }
            }
        }
        for file in files.sorted() {
            let url = root.appendingPathComponent(file)
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            let data = try Data(contentsOf: url)
            parts.append(Data("\(file.utf8.count):\(file):\(data.count):".utf8))
            parts.append(data)
        }
        return SHA256.hex(parts)
    }
}
