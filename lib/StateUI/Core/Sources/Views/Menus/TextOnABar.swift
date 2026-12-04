// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a bar makes of a text: its label, and whether the text stands on no bar.
struct BarWords {
    /// The label: the text's words, who it is and the look a bar's words wear.
    var label: Node

    /// The names of what was written on the text and left out of the bar.
    var leftOut: [String] = []

    /// The names of what was written on the text that refuses the item.
    var refusing: [String] = []

    /// Whether it was given not to be shown, as a value.
    var hidden = false

    /// Whether the text stands on no bar.
    var refused: Bool { hidden || !refusing.isEmpty }
}

extension Text {
    /// What the text is on a bar, made on `fresh`, a bar's label: its words - written, or its state's read as the
    /// bar is described - who it is and the look a bar's words wear are the label's; the rest is left out, and a
    /// behavior no bar honors refuses the item; each said by name.
    /// Design: docs/design/views/builders.md#a-text-on-a-bar
    func barWords(on fresh: Node) -> BarWords {
        var made = BarWords(label: fresh)
        made.label.identity = node.identity
        let words = TextElementContract.text.token

        for (key, value) in node.properties where key != words {
            if key == VisualElementContract.isVisible.token {
                made.hidden = value == .bool(false)
            } else if Self.barBehavior.contains(key) {
                made.refusing.append(Self.member(key.name))
            } else if key != StyledElementContract.style.token, Self.barLook.contains(key.key) {
                made.label.properties[key] = value
            } else {
                made.leftOut.append(Self.member(key.name))
            }
        }
        // A member from a state - carried, or read as the text is described - refuses what refuses, else is left out.
        let fromAState = node.driven.keys.filter { $0 != words } + node.describedReads.compactMap(\.property)
        for key in fromAState {
            if key == VisualElementContract.isVisible.token || key == PresentedElementContract.isPresented.token
                || Self.barBehavior.contains(key) {
                made.refusing.append(Self.member(key.name))
            } else {
                made.leftOut.append(Self.member(key.name))
            }
        }
        made.refusing += node.events.keys.map { Self.member($0.name) }
        for key in node.programs.keys {
            if key == ViewContract.interaction.key { made.refusing.append("interaction") } else { made.leftOut.append("\(key)") }
        }
        // What stands in the text's slots: its runs are left out; a sheet, a menu or a bar of its own refuses it.
        for child in node.children {
            if child.type != TextSpansContract.nodeType {
                made.refusing.append(child.type.name)
            } else if node.properties[words] != nil || node.driven[words] != nil {
                made.leftOut.append("spans")
            }
        }
        for (field, written) in [
            ("control", node.control != nil), ("onChanged", !node.watches.isEmpty), ("onCreated", !node.created.isEmpty),
            ("onDestroying", !node.destroying.isEmpty), ("onHostEvent", !node.hostEvents.isEmpty),
            ("engine", !node.engines.isEmpty), ("samples", !node.shownReadings.isEmpty),
            ("onControlStateChanged", !node.controlStateListeners.isEmpty),
        ] where written { made.refusing.append(field) }
        for (field, written) in [
            ("motionLaw", node.motion != nil || !node.motionDeclarations.isEmpty),
            ("environment", !node.environments.isEmpty), ("controlState", !node.controlStates.isEmpty),
            ("composed", node.composed != nil), ("page", node.pageValues != nil), ("producer", node.producer != nil),
            ("split", node.split != nil), ("items", node.itemIdentities != nil),
        ] where written { made.leftOut.append(field) }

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
    private func carryWords(into made: inout BarWords) {
        let words = TextElementContract.text.token
        if let carried = node.driven[words] {
            if let current = carried.current {
                made.label.readsWhenDescribed(writing: words) { label in
                    if case .string(let read) = current() { label.write(TextElementContract.text, read) }
                }
            } else {
                complain(Self.unreadOnABar)
            }
        } else if let written = node.properties[words] {
            made.label.properties[words] = written
        } else {
            complain(Self.wordlessOnABar)
            return
        }
    }

    /// The members a bar's words carry: what its label wears.
    static let barLook: Set<InternedName> = {
        var keys: Set<InternedName> = []
        for contract in ToolbarLabelContract.worn {
            for case let member as any KeyedMember in contract.members { keys.insert(member.memberKey) }
        }
        return keys
    }()

    /// What a bar's words cannot honor, which refuses the item.
    static let barBehavior: Set<PropertyKey> = [
        EnabledElementContract.isEnabled.token, AutomationElementContract.accessibilityIdentifier.token,
    ]

    /// A member's own name, its contract's left off.
    private static func member(_ name: String) -> String {
        name.split(separator: ".").last.map(String.init) ?? name
    }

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
