// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation

/// A handbook recipe can run in the testing package or in an application with its own suite.
/// Design: docs/design/tooling/explain.md#records
struct RecipePackages {
    static let shared = "lib/StateUI/StateUI.Testing/Tests/Recipes"
    static let role = "explain.recipes"
    private(set) var applications: [String: String] = [:]

    init(in root: URL) throws {
        guard FileManager.default.fileExists(atPath: root.appendingPathComponent(TestManifest.name).path) else { return }
        let manifest = try TestManifest(root)
        for key in manifest.checks.keys.sorted() where key.hasPrefix(Self.role + ".") {
            let suite = String(key.dropFirst(Self.role.count + 1))
            guard manifest.checks[key]?.suite == suite, let package = try manifest.suite(suite).package,
                  package != "." else {
                throw ReferenceIndex.issue("INVALID_RECIPE", "Missing recipe package for \(key).")
            }
            applications[suite] = package
        }
    }

    var checks: [String] {
        [Self.role] + applications.keys.sorted().map { Self.role + "." + $0 }
    }

    func tests(for suite: String) -> String? {
        suite == "testing" ? Self.shared : applications[suite].map { $0 + "/Tests" }
    }
}
