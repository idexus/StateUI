// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest

@MainActor
final class LicenseTests: XCTestCase {
    /// Every Swift, Java, Gradle script, TypeScript, JavaScript (`.js`, `.mjs`),
    /// C and C++ source under `lib/`, `editors/` and `tools/` starts with the two
    /// SPDX lines. Shell fixtures carry them after the interpreter line.
    ///
    /// Outside the rule: `Package.swift`, whose first line must be the tools
    /// version, and what a build writes - `node_modules` and `out` among it,
    /// which an editor extension's tools install and compile into.
    func testEverySourceCarriesTheLicenseHeader() throws {
        let generated: Set<String> = ["bin", "obj", "build", "node_modules", "out"]
        let entered = { (path: String) -> Bool in
            let name = String(path.split(separator: "/").last ?? "")
            return !name.hasPrefix(".") && !generated.contains(name)
        }

        var read = 0
        var missing: [String] = []
        for tree in ["lib", "editors", "tools"] {
            let root = SourceTree.repository.appendingPathComponent(tree)
            var scripts = Set<String>()
            let sources = try SourceTree.files(under: root, entering: entered).filter { path in
                let name = String(path.split(separator: "/").last ?? "")
                guard !name.hasPrefix("."), name != "Package.swift" else { return false }
                let suffix = URL(fileURLWithPath: name).pathExtension
                if ["swift", "java", "kts", "ts", "js", "mjs", "c", "h", "cpp"].contains(suffix) { return true }
                guard path.split(separator: "/").contains("Fixtures") else { return false }
                let file = try FileHandle(forReadingFrom: root.appendingPathComponent(path))
                defer { try? file.close() }
                guard try file.read(upToCount: 2) == Data("#!".utf8) else { return false }
                scripts.insert(path)
                return true
            }
            XCTAssertFalse(sources.isEmpty, "the walk read no source under \(tree)/")

            for path in sources {
                read += 1
                let lines = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
                    .split(separator: "\n", omittingEmptySubsequences: false)

                let script = scripts.contains(path)
                let prefix = script ? "#" : "//"
                let header = [
                    "\(prefix) SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors",
                    "\(prefix) SPDX-License-Identifier: Apache-2.0"
                ]
                if lines.dropFirst(script ? 1 : 0).prefix(2).map(String.init) != header {
                    missing.append("\(tree)/\(path)")
                }
            }
        }

        XCTAssertGreaterThan(read, 300, "the walk read almost nothing")
        XCTAssertEqual(missing.sorted(), [])
    }
}
