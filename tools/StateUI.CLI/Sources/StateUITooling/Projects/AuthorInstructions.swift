// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

enum AuthorInstructions {
    static let start = "<!-- stateui:begin -->"
    static let end = "<!-- stateui:end -->"

    static func change(in application: URL, checkout: URL, create: Bool) throws -> (URL, String)? {
        let file = application.appendingPathComponent("AGENTS.md")
        guard (try? file.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) != true else { return nil }
        let exists = FileManager.default.fileExists(atPath: file.path)
        guard exists || create else { return nil }
        let original = exists ? try String(contentsOf: file, encoding: .utf8) : ""
        let base = ApplicationMaker.relativePath(from: application, to: checkout)
        let version = Checkout(at: checkout)?.release ?? "local checkout"
        let hasIndex = FileManager.default.fileExists(atPath: checkout.appendingPathComponent(ReferenceIndex.location + "/manifest.json").path)
        let lookup = hasIndex ? "Run `stateui explain TextEditor.selection` for signatures and a checked example." :
            "Read public declarations in `\(base)/lib/StateUI/exports/api/StateUI.txt`."
        let block = """
        \(start)
        ## StateUI \(version)

        Read `\(base)/docs/authoring/README.md` in this application's checkout.
        Check the receiver, binding and event source against this version. \(lookup)
        Use `stateui test list` to find the project's suites and `stateui test run --suite <id>` to run one.
        Verify the result with a test that would fail if the behavior changed.
        \(end)
        """
        guard exists else { return (file, block + "\n") }
        guard original.contains(start) || original.contains(end) else { return nil }
        guard original.components(separatedBy: start).count == 2, original.components(separatedBy: end).count == 2,
              let a = original.range(of: start), let b = original.range(of: end), a.upperBound <= b.lowerBound else {
            throw ToolingError(.invalidConfiguration, "Check the StateUI section markers in \(file.path).")
        }
        let updated = original.replacingCharacters(in: a.lowerBound..<b.upperBound, with: block)
        return updated == original ? nil : (file, updated)
    }
}
