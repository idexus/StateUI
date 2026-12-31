// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Text {
    /// What the text is in a menu: words heading the section they start, made on a `MenuHeadingContract` node - its
    /// words, read from a state as the heading is described where they come from one, and who it is; its look and
    /// anything else are left out by name, and what a menu cannot honor keeps it off.
    /// Design: docs/design/views/builders.md#words-in-a-menu
    @MainActor
    func menuHeading() -> Projection {
        let words = TextElementContract.text.token
        var made = node.projected(onto: Node(contract: MenuHeadingContract.self), by: ProjectionRules(
            own: [words], carried: ProjectionRules.worn(by: MenuHeadingContract.self)))
        switch made.carry(words, of: node) {
        case .carried: break
        case .unread: complain(Self.unreadInAMenu)
        case .none: complain(Self.wordlessInAMenu)
        }
        made.leftOut = Array(Set(made.leftOut)).sorted()
        made.refusing = Array(Set(made.refusing)).sorted()
        if !made.refusing.isEmpty {
            complain(Self.refusedInAMenu(made.refusing))
        } else if !made.leftOut.isEmpty {
            complain(Self.leftOutOfAMenu(made.leftOut))
        }
        return made
    }

    /// What is said of a text in a menu written with what a menu does not show: `names`, left out.
    static func leftOutOfAMenu(_ names: [String]) -> String {
        "A Text in a menu heads its section with its words: \(names.joined(separator: ", ")) written on it "
            + "\(names.count == 1 ? "was" : "were") left out"
    }

    /// What is said of a text in a menu written with what no menu honors: `names`, which keep it out.
    static func refusedInAMenu(_ names: [String]) -> String {
        "A Text in a menu is words nobody chooses: written with \(names.joined(separator: ", ")), it stands in no menu"
    }

    /// What is said, once, of a text in a menu with no words of its own.
    static let wordlessInAMenu = "A Text in a menu with no words of its own - none, or spans - heads nothing there"

    /// What is said, once, of a text in a menu whose words come from a state it cannot read.
    static let unreadInAMenu = "A Text in a menu heads nothing for words from a state it cannot read as it is described"
}
