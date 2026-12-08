// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Toggle {
    /// What the toggle is as a menu's entry or a bar's item, made on `fresh` - a `MenuToggleContract` or a
    /// `ToolbarToggleContract` node: its words, value and being enabled - written, or their states' read as the entry
    /// is described, a choice writing the value before the toggle's handlers run - who it is and what the made node
    /// wears; the rest is left out, and a behavior the context cannot honor, or no words, keeps it off; each said by
    /// name.
    /// Design: docs/design/views/builders.md#a-toggle-in-a-menu-or-on-a-bar
    @MainActor
    func entry(on fresh: Node) -> Projection {
        let words = TextElementContract.text.token
        let isOn = ToggleElementContract.isOn.token
        let toggled = ToggleElementContract.toggled.token
        var made = node.projected(onto: fresh, by: ProjectionRules(
            own: [words, isOn], carried: ProjectionRules.worn(by: fresh.contract ?? MenuToggleContract.self),
            readStates: [EnabledElementContract.isEnabled.token], carriedEvents: [toggled]))

        made.wordless = made.carry(words, of: node) != .carried
        if let isOnSource {
            made.made.write(ToggleElementContract.isOn, false)
            made.made.readsWhenDescribed(writing: isOn) { $0.write(ToggleElementContract.isOn, isOnSource.wrappedValue) }
            // The choice lands on the state first; the toggle's own handlers hear it after.
            let handlers = made.made.events[toggled] ?? []
            made.made.events[toggled] = nil
            made.made.addHandler(toggled) {
                if let turned = EventBuffer.current.value()?.bool { isOnSource.wrappedValue = turned }
            }
            made.made.events[toggled, default: []] += handlers
        } else if let written = node.properties[isOn] {
            made.made.properties[isOn] = written
        }

        made.leftOut = Array(Set(made.leftOut)).sorted()
        made.refusing = Array(Set(made.refusing)).sorted()
        if made.wordless {
            complain(Self.wordlessInAMenuOrOnABar)
        } else if !made.refusing.isEmpty {
            complain(Self.refusedInAMenuOrOnABar(made.refusing))
        } else if !made.leftOut.isEmpty {
            complain(Self.leftOutOfAMenuOrABar(made.leftOut))
        }
        return made
    }

    /// What a toggle's node is as a menu's entry, made on `fresh`: its words, its value - written, or the state
    /// driving it read as the entry is described, a choice writing it before the toggle's handlers run - being
    /// enabled, who it is and what the made node wears; the rest left out by name, said by its caller. A state the
    /// entry can neither read nor write keeps it off.
    /// Design: docs/design/views/builders.md#a-toggle-in-a-menu-or-on-a-bar
    @MainActor
    static func entry(of toggle: Node, on fresh: Node) -> Projection {
        let words = TextElementContract.text.token
        let isOn = ToggleElementContract.isOn.token
        let toggled = ToggleElementContract.toggled.token
        var made = toggle.projected(onto: fresh, by: ProjectionRules(
            own: [words, isOn], carried: ProjectionRules.worn(by: fresh.contract ?? MenuToggleContract.self),
            readStates: [EnabledElementContract.isEnabled.token], carriedEvents: [toggled]))
        made.wordless = made.carry(words, of: toggle) != .carried
        if let tie = toggle.driven[isOn] {
            guard let current = tie.current, let write = tie.write else {
                made.refusing.append(Node.memberName(isOn.name))
                return made
            }
            made.made.write(ToggleElementContract.isOn, false)
            made.made.readsWhenDescribed(writing: isOn) { $0.write(ToggleElementContract.isOn, Bool(carried: current()) ?? false) }
            // The choice lands on the state first; the toggle's own handlers hear it after.
            let handlers = made.made.events[toggled] ?? []
            made.made.events[toggled] = nil
            made.made.addHandler(toggled) {
                if let turned = EventBuffer.current.value()?.bool { write(turned.carried) }
            }
            made.made.events[toggled, default: []] += handlers
        } else if let written = toggle.properties[isOn] {
            made.made.properties[isOn] = written
        }
        made.leftOut = Array(Set(made.leftOut)).sorted()
        made.refusing = Array(Set(made.refusing)).sorted()
        return made
    }

    /// What is said of a toggle in a menu or on a bar written with what it does not show: `names`, left out.
    static func leftOutOfAMenuOrABar(_ names: [String]) -> String {
        "A Toggle in a menu or on a bar is its words and its value there: \(names.joined(separator: ", ")) written "
            + "on it \(names.count == 1 ? "was" : "were") left out"
    }

    /// What is said of a toggle in a menu or on a bar with no words either can show, which keeps it off.
    static let wordlessInAMenuOrOnABar = "A Toggle in a menu or on a bar is its words and its value: with no words - "
        + "or words from a state neither can read as it is described - it stands in no menu and on no bar"

    /// What is said of a toggle in a menu or on a bar written with what neither honors: `names`, which keep it off.
    static func refusedInAMenuOrOnABar(_ names: [String]) -> String {
        "A Toggle in a menu or on a bar is a setting chosen there: written with \(names.joined(separator: ", ")), "
            + "it stands in no menu and on no bar"
    }

    /// Where it stands on a bar, each part only where said: the pane of its sidebar view, the edge of the bar or its
    /// overflow, and its order among the others, lower earlier.
    public func placement(
        _ pane: SidebarViewPane? = nil, at position: ToolbarPosition? = nil, order: Int? = nil
    ) -> PlacedToggle {
        PlacedToggle(self).placement(pane, at: position, order: order)
    }

    /// Whether it hides on a bar with its sidebar view's sidebar rather than move to the start of the detail's part
    /// while the sidebar is not shown.
    public func hidesWithSidebar(_ value: Bool) -> PlacedToggle {
        PlacedToggle(self).hidesWithSidebar(value)
    }
}
