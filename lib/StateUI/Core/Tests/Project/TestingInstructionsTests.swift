// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest

/// Authors and CI run tests through StateUI. SwiftPM can bootstrap the CLI's own tests.
@MainActor
final class TestingInstructionsTests: XCTestCase {
    func testOnlyTheCLIBootstrapUsesTheDirectCommand() throws {
        let root = SourceTree.repository
        let files = try SourceTree.files(under: root, entering: { path in
            path == ".github" || (SourceTree.entersSources(path)
                && !["node_modules", "out", "artifacts"].contains(SourceTree.name(of: path)))
        }).filter { path in
            path.hasSuffix(".md") || path.hasSuffix("Package.swift") || path.hasSuffix(".yml") || path.hasSuffix(".yaml")
        }
        XCTAssertTrue(files.contains(".github/workflows/build-mac.yml"))
        XCTAssertTrue(files.contains("apps/HelloWorld/Package.swift"))
        XCTAssertTrue(files.contains("docs/development.md"))
        let direct = "swift" + " test"
        let example = "\n```bash\n\(direct) --package-path tools/StateUI.CLI\n```"
        for path in files {
            var text = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
                .replacingOccurrences(of: "\r\n", with: "\n")
            if path == "docs/development.md" {
                let section = try XCTUnwrap(text.range(of: "### Testing the CLI\n"))
                let end = text[section.upperBound...].range(of: "\n##")?.lowerBound ?? text.endIndex
                let allowed = try XCTUnwrap(text[section.upperBound..<end].range(of: example))
                text.removeSubrange(allowed)
            }
            XCTAssertNil(text.range(of: #"\bswift\s+test\b"#, options: .regularExpression),
                         "Use the stateui test commands in \(path)")
        }
    }
}
