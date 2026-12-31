// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@_spi(Host) @testable import StateUI

// The views StateUI composes of others: no host makes one, so none has a contract, and an author looks them up as any
// control. Their pages say what they are, how they are used and what each of their own modifiers does.
// Design: docs/design/contracts/dictionary.md#a-view-with-no-contract
extension ControlDictionary {
    /// A view composed of others: its name, what it is, and its guide, written as an element's.
    typealias Composition = (name: String, words: String, guide: String)

    /// Every page of a composed view, by its path under docs/controls.
    static func compositionPages() throws -> [String: String] {
        var pages: [String: String] = [:]
        for composition in compositions {
            let every = "What every view takes is on [View](tiers/View.md) and [VisualElement](tiers/VisualElement.md)."
            let modifiers = try modifierTable(of: composition.name)
            pages["\(composition.name).md"] = ending([
                rendered, "", "# \(composition.name)", "", composition.words, "", composition.guide, "",
            ] + (modifiers.isEmpty
                // A link is a button in a link's form, so its members and their marks are a button's.
                ? ["## On each platform", "", "It is the platform's own link, and what the tables on [Button](Button.md) say of a "
                    + "platform holds for it. \(every)"]
                : ["## Its own modifiers", "", "StateUI composes it of other views, so it looks and behaves the same on every "
                    + "platform and has no table of marks. \(every)", ""] + modifiers))
        }
        return pages
    }

    /// The public modifiers the sources of `name` declare, each with the first sentence of its documentation; the later
    /// overloads of one name stand with the first.
    private static func modifierTable(of name: String) throws -> [String] {
        var rows: [(name: String, spelled: [String], words: String)] = []
        for source in try SourceTree.allSources()
        where source.path.hasPrefix("Views/") && SourceTree.name(of: source.path) == "\(name).swift" {
            var doc: [String] = []
            for line in source.text.components(separatedBy: "\n") {
                let said = line.trimmingCharacters(in: .whitespaces)
                if said.hasPrefix("///") {
                    doc.append(said.dropFirst(3).trimmingCharacters(in: .whitespaces))
                    continue
                }
                if said.hasPrefix("@") { continue }
                defer { doc = [] }
                guard let declared = said.firstMatch(of: /^public func (\w+)/), declared.1 != "modified" else { continue }
                let called = String(declared.1), words = firstSentence(doc.prefix { !$0.isEmpty }.joined(separator: " "))
                if let at = rows.firstIndex(where: { $0.name == called }) {
                    if rows[at].words.isEmpty { rows[at].words = words }
                } else {
                    rows.append((called, [called], words))
                }
            }
        }
        guard !rows.isEmpty else { return [] }
        return ["| Modifier | What it does |", "| --- | --- |"] + rows.map { row(["`.\($0.name)`", $0.words]) }
    }
}
