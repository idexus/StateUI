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

    private static let optOut = "<!-- stateui:authoring=off -->"

    case enable(URL)
    case disable
    case refresh(URL)

    private var refreshing: Bool {
        if case .refresh = self { return true }
        return false
    }

    private func section(in folder: URL) -> String {
        let checkout: URL
        switch self {
        case .enable(let root), .refresh(let root): checkout = root
        case .disable:
            return """
            \(Self.start)
            \(Self.optOut)
            This project uses its own workflow. StateUI's authoring guide does not apply.
            `stateui project describe` says which StateUI this project builds with and where it is. Its handbook is in that checkout's `docs/`.
            `stateui explain <Type>.<member>` gives a name's signatures and, where there is one, a checked example. `stateui test list` finds the project's suites and `stateui test run --suite <id>` runs one.
            \(Self.end)
            """
        }
        let base = ApplicationMaker.relativePath(from: folder, to: checkout)
        let version = Checkout(at: checkout)?.release ?? "local checkout"
        return """
        \(Self.start)
        ## StateUI \(version)

        Read `\(base)/docs/authoring/README.md` in the checkout this project builds with.
        Check the receiver, binding and event source against this version. Run `stateui explain TextEditor.selection` for signatures and a checked example.
        Use `stateui test list` to find the project's suites and `stateui test run --suite <id>` to run one.
        Verify the result with a test that would fail if the behavior changed.
        Write code a person or another agent can join at any line, reviewed or not: readable, in the library's own way, and with the library's elements, events and policies doing what they already do.
        Follow the guide's steps and keep decisions in the project, not in a conversation.
        Keep this file short. When work outlasts a session or a choice is hard to undo, see "As the project grows" in the guide for where it is written.
        Do not change StateUI or work around it: write a gap or a defect of the library in `stateui-suggestions.md` here, weighed against `\(base)/docs/concepts/why.md`.
        \(Self.end)
        """
    }

    /// A library change prepares the edit alongside the manifests. Only an explicit choice changes the workflow.
    func change(in folder: URL) throws -> (URL, String)? {
        let file = folder.appendingPathComponent("AGENTS.md")
        if (try? file.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == true {
            if refreshing { return nil }
            throw ToolingError(.invalidConfiguration, "Cannot change authoring through a symbolic link at \(file.path).")
        }
        guard FileManager.default.fileExists(atPath: file.path) else {
            return refreshing ? nil : (file, section(in: folder) + "\n")
        }
        let original = try String(contentsOf: file, encoding: .utf8)
        let lines = original.split(whereSeparator: \.isNewline)
        let markers = lines.filter { $0 == Self.start || $0 == Self.end }
        if refreshing && markers.isEmpty { return nil }
        guard markers.count == 2, markers[0] == Self.start, markers[1] == Self.end else {
            throw ToolingError(.invalidConfiguration, "Check the StateUI section markers in \(file.path).")
        }
        let range = markers[0].startIndex..<markers[1].endIndex
        if refreshing && lines.contains(where: { range.contains($0.startIndex) && $0 == Self.optOut }) { return nil }
        let newline = String(original[markers[0].endIndex])
        let block = section(in: folder).replacingOccurrences(of: "\n", with: newline)
        let updated = original.replacingCharacters(in: range, with: block)
        return updated == original ? nil : (file, updated)
    }

    @discardableResult
    func write(in folder: URL) throws -> String {
        if let (url, text) = try change(in: folder) {
            try Data(text.utf8).write(to: url, options: .atomic)
        }
        return folder.appendingPathComponent("AGENTS.md").path
    }
}
