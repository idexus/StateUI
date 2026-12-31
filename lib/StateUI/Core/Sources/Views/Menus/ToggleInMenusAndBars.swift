// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Toggle {
    /// What the toggle is as a menu's entry or a bar's item, made on `fresh` - a `MenuToggleContract` or a
    /// `ToolbarToggleContract` node - as `entry(of:on:)` makes it, said once by name where something written on it
    /// was left out or keeps it off.
    /// Design: docs/design/views/builders.md#a-toggle-in-a-menu-or-on-a-bar
    @MainActor
    func entry(on fresh: Node) -> Projection {
        let made = Self.entry(of: node, on: fresh)
        if made.wordless {
            complain(Self.wordlessInAMenuOrOnABar)
        } else if !made.refusing.isEmpty {
            complain(Self.refusedInAMenuOrOnABar(made.refusing))
        } else if !made.leftOut.isEmpty {
            complain(Self.leftOutOfAMenuOrABar(made.leftOut))
        }
        return made
    }

    /// What a toggle's node is as a menu's entry or a bar's item, made on `fresh`: its words, its value - written, or
    /// the state its tie carries read as the entry is described, a choice writing it through the tie before the
    /// toggle's handlers run - being enabled, who it is and what the made node wears; the rest left out by name, said
    /// by its caller. A state the entry can neither read nor write keeps it off.
    /// Design: docs/design/views/builders.md#a-toggle-in-a-menu-or-on-a-bar
    @MainActor
    static func entry(of toggle: Node, on fresh: Node) -> Projection {
        let words = TextElementContract.text.token
        let isOn = ToggleElementContract.isOn.token
        let toggled = ToggleElementContract.toggled.token
        let onABar = fresh.type == ToolbarToggleContract.nodeType
        var made = toggle.projected(onto: fresh, by: ProjectionRules(
            own: [words, isOn], carried: ProjectionRules.worn(by: fresh.contract ?? MenuToggleContract.self),
            readStates: [EnabledElementContract.isEnabled.token], carriedEvents: [toggled],
            carriedControlStates: onABar ? BarRole.settingStates : [], carriesStyle: onABar))
        if onABar { made.made.barStanding = BarStanding(author: ToggleContract.nodeType) }
        made.wordless = made.carry(words, of: toggle) != .carried
        if let tie = toggle.driven[isOn] {
            guard let current = tie.current, let write = tie.write else {
                made.refusing.append(Node.memberName(isOn.name))
                return made
            }
            made.made.write(ToggleElementContract.isOn, false)
            made.made.readsWhenDescribed(writing: isOn, reportedBy: toggled) {
                $0.admitsChoices(toggled, of: tie.driving)
                $0.write(ToggleElementContract.isOn, Bool(carried: current()) ?? false)
            }
            // The choice lands on the state first; the toggle's own handlers hear it after, where the state took it.
            let handlers = made.made.events[toggled] ?? []
            made.made.events[toggled] = nil
            made.made.addAdmission(toggled) { $0?.first?.bool.map { write($0.carried) } ?? false }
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


}

extension Toggle: ToolbarItem, BarWritten {
    var barItem: BarItem { BarItem(entry(on: Node(contract: ToolbarToggleContract.self))) }
}
