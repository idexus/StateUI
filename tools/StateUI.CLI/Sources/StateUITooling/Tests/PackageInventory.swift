// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// SwiftPM lists each runner separately under one build lease.
/// Design: docs/design/tooling/tests.md#every-name-matches
struct PackageInventory {
    let entries: [TestEntry]
    private let functions: Set<TestName>

    init(project: [TestEntry]) {
        entries = project
        functions = []
    }

    init(xctest: [String], swiftTesting: [String]) throws {
        let cases = xctest.compactMap(Self.entry)
        let tests = swiftTesting.compactMap(Self.entry)
        entries = cases + tests
        functions = Set(tests.map { TestName($0.id) })
        guard Set(entries.map { TestName($0.id) }).count == entries.count else {
            throw ToolingError(.invalidConfiguration, "Duplicate test IDs in SwiftPM discovery.")
        }
    }

    private static func entry(_ line: String) -> TestEntry? {
        let scalars = line.unicodeScalars
        guard let slash = scalars.firstIndex(of: "/"), !scalars[..<slash].contains(where: { $0.properties.isWhitespace }),
              let dot = scalars[..<slash].firstIndex(of: "."), dot != scalars.startIndex else { return nil }
        let start = scalars.index(after: dot)
        let name = String(scalars[start...])
        return TestEntry(id: line, name: name, selectors: [String(scalars[start..<slash]), name])
    }

    static func withoutLocation(_ id: String) -> String? {
        let scalars = id.unicodeScalars
        guard let slash = scalars.lastIndex(of: "/"), scalars[..<slash].contains("/"),
              String(scalars[scalars.index(after: slash)...]).wholeMatch(of: /[^\/]+:[0-9]+:[0-9]+/) != nil else { return nil }
        return String(scalars[..<slash])
    }

    func filters(_ ids: [String]) -> [[String]] {
        var cases: [String] = []
        var tests: [String] = []
        for id in ids {
            let pattern = NSRegularExpression.escapedPattern(for: id)
            if functions.contains(TestName(id)) {
                tests.append(pattern + (Self.withoutLocation(id) == nil ? "(/[^/]+:[0-9]+:[0-9]+)?" : ""))
            } else {
                cases.append(pattern)
            }
        }
        var result: [[String]] = []
        if !cases.isEmpty { result.append(XCTestFilter("^(" + cases.joined(separator: "|") + ")$").arguments) }
        if !tests.isEmpty { result.append(["--disable-xctest", "--filter", "^(" + tests.joined(separator: "|") + ")$"]) }
        return result
    }
}
