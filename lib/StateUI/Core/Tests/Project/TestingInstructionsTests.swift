// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest

/// Authors and CI run tests through StateUI. SwiftPM can bootstrap the CLI's own tests.
@MainActor
final class TestingInstructionsTests: XCTestCase {
    /// The GTK permission cases run under an account that cannot override file modes.
    func testAGTKRunDropsContainerPrivileges() throws {
        let workflow = SourceTree.repository.appendingPathComponent(".github/workflows/gtk.yml")
        let lines = try String(contentsOf: workflow, encoding: .utf8).split(whereSeparator: \.isNewline)
        let runs = lines.filter { $0.contains("repo test --suite host:gtk") }
        XCTAssertFalse(runs.isEmpty)
        for run in runs {
            XCTAssertTrue(run.trimmingCharacters(in: .whitespaces).hasPrefix("runuser -u tester -- "),
                          "GTK needs an unprivileged user for read-only file tests: \(run)")
        }
    }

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
        XCTAssertTrue(files.contains("docs/internals/development.md"))
        let direct = "swift" + " test"
        let example = "\n```bash\n\(direct) --package-path tools/StateUI.CLI\n```"
        for path in files {
            var text = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
                .replacingOccurrences(of: "\r\n", with: "\n")
            if path == "docs/internals/development.md" {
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
