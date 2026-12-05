// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Text {
    /// What the text is on a bar, made on `fresh`, a bar's label: its words - written, or its state's read as the
    /// bar is described - who it is and the look a bar's words wear are the label's; the rest is left out, and a
    /// behavior no bar honors refuses the item; each said by name.
    /// Design: docs/design/views/builders.md#a-text-on-a-bar
    func barWords(on fresh: Node) -> Projection {
        let words = TextElementContract.text.token
        var made = node.projected(onto: fresh, by: ProjectionRules(
            own: [words], carried: Self.barLook, refusing: Self.barBehavior, passedChildren: [TextSpansContract.nodeType]))
        // Its runs are left out where its words stand beside them.
        if node.children.contains(where: { $0.type == TextSpansContract.nodeType }),
           node.properties[words] != nil || node.driven[words] != nil {
            made.leftOut.append("spans")
        }

        carryWords(into: &made)
        made.leftOut = Array(Set(made.leftOut)).sorted()
        made.refusing = Array(Set(made.refusing)).sorted()
        if !made.refusing.isEmpty {
            complain(Self.refusedOnABar(made.refusing))
        } else if !made.leftOut.isEmpty {
            complain(Self.leftOutOfABar(made.leftOut))
        }
        return made
    }

    /// The words onto the label: written, or the state's read as the bar is described; runs beside them left out.
    private func carryWords(into made: inout Projection) {
        let words = TextElementContract.text.token
        if let carried = node.driven[words] {
            if let current = carried.current {
                made.made.readsWhenDescribed(writing: words) { label in
                    if case .string(let read) = current() { label.write(TextElementContract.text, read) }
                }
            } else {
                complain(Self.unreadOnABar)
            }
        } else if let written = node.properties[words] {
            made.made.properties[words] = written
        } else {
            complain(Self.wordlessOnABar)
            return
        }
    }

    /// The members a bar's words carry: what its label wears.
    static let barLook = ProjectionRules.worn(by: ToolbarLabelContract.self)

    /// What a bar's words cannot honor, which refuses the item.
    static let barBehavior: Set<PropertyKey> = [
        EnabledElementContract.isEnabled.token, AutomationElementContract.accessibilityIdentifier.token,
    ]


    /// What is said of a text on a bar written with what a bar does not show: `names`, left out.
    static func leftOutOfABar(_ names: [String]) -> String {
        "A Text on a bar shows its words and their look: \(names.joined(separator: ", ")) written on it "
            + "\(names.count == 1 ? "was" : "were") left out"
    }

    /// What is said of a text on a bar written with what no bar honors: `names`, which keep it off the bar.
    static func refusedOnABar(_ names: [String]) -> String {
        "A Text on a bar is words nobody acts on: written with \(names.joined(separator: ", ")), it stands on no bar"
    }

    /// What is said, once, of a text on a bar with no words of its own.
    static let wordlessOnABar = "A Text on a bar with no words of its own - none, or spans - shows nothing there"

    /// What is said, once, of a text on a bar whose words come from a state the bar cannot read.
    static let unreadOnABar = "A Text on a bar shows nothing there for words from a state it cannot read as it is described"
}

extension Text {
    /// The picture before its words, standing on a bar, resolved from the application's image resources: the text as
    /// the bar's label.
    public func icon(_ value: ImageSource) -> ToolbarLabel {
        ToolbarLabel(self).icon(value)
    }

    /// Where its words stand on a bar, each part only where said: the pane of its sidebar view, the edge of the bar
    /// or its overflow - an entry nobody chooses there - and its order among the others, lower earlier.
    public func placement(
        _ pane: SidebarViewPane? = nil, at position: ToolbarPosition? = nil, order: Int? = nil
    ) -> ToolbarLabel {
        ToolbarLabel(self).placement(pane, at: position, order: order)
    }

    /// Whether its words on a bar hide with its sidebar view's sidebar rather than move to the start of the detail's
    /// part while the sidebar is not shown.
    public func hidesWithSidebar(_ value: Bool) -> ToolbarLabel {
        ToolbarLabel(self).hidesWithSidebar(value)
    }
}
