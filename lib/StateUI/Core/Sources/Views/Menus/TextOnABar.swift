// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Text {
    /// What the text is on a bar, made on `fresh`, a bar's label: its words - written, or its state's read as the
    /// bar is described - who it is, its name for automation and the look a bar's words wear are the label's; the rest
    /// is left out, and a behavior no bar honors refuses the item; each said by name, of the `view` it was written as,
    /// with the members `unshown` names, which the view kept off its text, left out too.
    /// Design: docs/design/views/builders.md#a-text-on-a-bar
    func barWords(on fresh: Node, of view: String = "Text", leaving unshown: [String] = []) -> Projection {
        let words = TextElementContract.text.token
        var made = node.projected(onto: fresh, by: ProjectionRules(
            own: [words], carried: Self.barLook, passedChildren: [TextSpansContract.nodeType], carriesStyle: true))
        switch made.carry(words, of: node) {
        case .carried: break
        case .unread: complain(Self.unreadOnABar(view))
        case .none: complain(Self.wordlessOnABar(view))
        }
        made.leftOut = Array(Set(made.leftOut + unshown)).sorted()
        made.refusing = Array(Set(made.refusing)).sorted()
        if !made.refusing.isEmpty {
            complain(Self.refusedOnABar(made.refusing, of: view))
        } else if !made.leftOut.isEmpty {
            complain(Self.leftOutOfABar(made.leftOut, of: view))
        }
        return made
    }

    /// The members a bar's words carry: what its label wears.
    static let barLook = ProjectionRules.worn(by: ToolbarLabelContract.self)


    /// What is said of a `view` on a bar written with what a bar does not show: `names`, left out.
    static func leftOutOfABar(_ names: [String], of view: String = "Text") -> String {
        "A \(view) on a bar shows its words and their look: \(names.joined(separator: ", ")) written on it "
            + "\(names.count == 1 ? "was" : "were") left out"
    }

    /// What is said of a `view` on a bar written with what no bar honors: `names`, which keep it off the bar.
    static func refusedOnABar(_ names: [String], of view: String = "Text") -> String {
        "A \(view) on a bar is words nobody acts on: written with \(names.joined(separator: ", ")), it stands on no bar"
    }

    /// What is said, once, of a `view` on a bar with no words of its own.
    static func wordlessOnABar(_ view: String = "Text") -> String {
        "A \(view) on a bar with no words of its own - none, or spans - shows nothing there"
    }

    /// What is said, once, of a `view` on a bar whose words come from a state the bar cannot read.
    static func unreadOnABar(_ view: String = "Text") -> String {
        "A \(view) on a bar shows nothing there for words from a state it cannot read as it is described"
    }
}

extension Text {

}

extension Text: ToolbarItem, BarWritten {
    var barItem: BarItem { ToolbarLabel(self).barItem }
}
