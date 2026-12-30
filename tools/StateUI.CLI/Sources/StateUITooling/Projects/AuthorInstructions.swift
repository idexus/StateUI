// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// The marked StateUI section of a project's `AGENTS.md`: an application's standing alone, a workspace's for every
/// application it lists.
/// Design: docs/design/tooling/projects.md#the-stateui-section
enum AuthorInstructions {
    static let start = "<!-- stateui:begin -->"
    static let end = "<!-- stateui:end -->"

    /// The `AGENTS.md` of the project in `folder` with its section naming `checkout`, and its new text; nil where
    /// it is a link, has no section - none made unless `create` - or says this already.
    static func change(in folder: URL, checkout: URL, create: Bool) throws -> (URL, String)? {
        let file = folder.appendingPathComponent("AGENTS.md")
        guard (try? file.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) != true else { return nil }
        let exists = FileManager.default.fileExists(atPath: file.path)
        guard exists || create else { return nil }
        let original = exists ? try String(contentsOf: file, encoding: .utf8) : ""
        let base = ApplicationMaker.relativePath(from: folder, to: checkout)
        let version = Checkout(at: checkout)?.release ?? "local checkout"
        let block = """
        \(start)
        ## StateUI \(version)

        Read `\(base)/docs/authoring/README.md` in the checkout this project builds with.
        Check the receiver, binding and event source against this version. Run `stateui explain TextEditor.selection` for signatures and a checked example.
        Use `stateui test list` to find the project's suites and `stateui test run --suite <id>` to run one.
        Verify the result with a test that would fail if the behavior changed.
        Write code a person or another agent can join at any line, reviewed or not: readable, in the library's own way, and with the library's elements, events and policies doing what they already do.
        Work by the steps of that page, and keep what was decided in the code, its tests and this file, not in a conversation.
        Do not change StateUI or work around it: write a gap or a defect of the library in `stateui-suggestions.md` here, weighed against `\(base)/docs/concepts/why.md`.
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
