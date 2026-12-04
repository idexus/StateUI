// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Text {
    /// `label`, a bar's fresh label, as this text is on the bar: its words - written, or its state's read as the bar
    /// is described - and who it is, and nothing else written on it, which is said once.
    /// Design: docs/design/views/builders.md#a-text-on-a-bar
    func barLabel(_ fresh: Node) -> Node {
        let words = TextElementContract.text.token
        if !node.saysOnlyWhoItIs(beside: [words]) { complain(Self.leftOutOfABar) }
        var label = fresh
        label.identity = node.identity
        if let carried = node.driven[words] {
            if let current = carried.current {
                label.readsWhenDescribed(writing: words) { label in
                    if case .string(let read) = current() { label.write(TextElementContract.text, read) }
                }
            } else {
                complain(Self.unreadOnABar)
            }
        } else if let written = node.properties[words] {
            label.properties[words] = written
        } else {
            complain(Self.wordlessOnABar)
        }
        return label
    }

    /// What is said, once, of a text on a bar written with more than its words and its id.
    static let leftOutOfABar =
        "A Text on a bar is the bar's words: what was written on it beside its words and its id was left out"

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
