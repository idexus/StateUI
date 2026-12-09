// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Picker {
    /// What the picker is in a menu: one group of its options standing there, made on a `MenuPickerContract` node -
    /// its options, its selection read as the group is described, a choice landing on it before the picker's own
    /// handlers, who it is, what the made node wears and the version its values raise; its look, its placeholder and
    /// its form are left out by name, and what a menu cannot honor keeps it off.
    /// Design: docs/design/views/builders.md#a-picker-in-a-menu
    @MainActor
    func menuGroup(saying: Bool = true) -> Projection {
        Self.menuGroup(of: node, version: optionsValues, saying: saying)
    }

    /// The group a picker's `node` is in a menu - its version, where its values raise one, handed the hosts; said
    /// where `saying`.
    @MainActor
    static func menuGroup(of node: Node, version: RaisedNumber?, saying: Bool = true) -> Projection {
        let options = ChoiceElementContract.options.token
        var made = node.projected(onto: Node(contract: MenuPickerContract.self), by: ProjectionRules(
            own: [options], carried: ProjectionRules.worn(by: MenuPickerContract.self),
            readStates: [ChoiceElementContract.selectedIndex.token, EnabledElementContract.isEnabled.token],
            carriedEvents: [ChoiceElementContract.selectedIndexChanged.token]))
        made.made.properties[options] = node.properties[options]
        made.made.raises = version.map { [$0] } ?? []

        made.leftOut = Array(Set(made.leftOut)).sorted()
        made.refusing = Array(Set(made.refusing)).sorted()
        if !saying {
        } else if !made.refusing.isEmpty {
            complain(Self.refusedInAMenu(made.refusing))
        } else if !made.leftOut.isEmpty {
            complain(Self.leftOutOfAMenu(made.leftOut))
        }
        return made
    }

    /// What is said of a picker in a menu written with what a menu does not show: `names`, left out.
    static func leftOutOfAMenu(_ names: [String]) -> String {
        "A Picker in a menu is its options there, the selected one checked: \(names.joined(separator: ", ")) written "
            + "on it \(names.count == 1 ? "was" : "were") left out"
    }

    /// What is said of a picker in a menu written with what a menu cannot honor: `names`, which keep it off.
    static func refusedInAMenu(_ names: [String]) -> String {
        "A Picker in a menu is a choice made there: written with \(names.joined(separator: ", ")), it stands in no menu"
    }
}
