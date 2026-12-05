// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Button {
    /// What a button is as a menu's command, made on `fresh` - a `MenuItemContract` node - from `button`, a button's
    /// node: its words - written, or its state's read as the command is described - who it is, what a command wears,
    /// its role where a menu has one, being enabled by a state as the host carries it, and its handlers with their
    /// gates; the rest is left out, and what a menu cannot honor - a window's role, a menu of its own, a handle - keeps
    /// it out; each by name, which its caller says.
    /// Design: docs/design/views/builders.md#a-button-in-a-menu
    static func entry(of button: Node, on fresh: Node) -> Projection {
        let role = ButtonContract.role.token
        var made = button.projected(onto: fresh, by: ProjectionRules(
            own: [TextElementContract.text.token, role],
            carried: ProjectionRules.worn(by: fresh.contract ?? MenuItemContract.self),
            carriedStates: [EnabledElementContract.isEnabled.token],
            carriedEvents: [ClickElementContract.clicked.token],
            passedChildren: [ButtonMenuContract.nodeType]))
        _ = made.carryWords(of: button)

        // A role by its case, never its number: a menu's command is destructive or not; a window's role is no menu's.
        switch button.properties[role].flatMap(ButtonRole.init(memberValue:)) {
        case nil: break
        case .normal?: made.made.write(ActionElementContract.role, .normal)
        case .destructive?: made.made.write(ActionElementContract.role, .destructive)
        case .primary?, .cancel?: made.refusing.append("role")
        }
        if button.children.contains(where: { $0.type == ButtonMenuContract.nodeType }) { made.refusing.append("menu") }

        made.leftOut = Array(Set(made.leftOut)).sorted()
        made.refusing = Array(Set(made.refusing)).sorted()
        return made
    }

    /// What `button`, written in a menu, is there - said where something written on it was left out or keeps it out.
    static func menuEntry(_ button: Button) -> Projection {
        let made = entry(of: button.node, on: Node(contract: MenuItemContract.self))
        if !made.refusing.isEmpty {
            complain(refusedInAMenu(made.refusing))
        } else if !made.leftOut.isEmpty {
            complain(leftOutOfAMenu(made.leftOut))
        }
        return made
    }

    /// What is said of a button in a menu written with what a menu does not show: `names`, left out.
    static func leftOutOfAMenu(_ names: [String]) -> String {
        "A Button in a menu is its words, its picture and what it does: \(names.joined(separator: ", ")) written on "
            + "it \(names.count == 1 ? "was" : "were") left out"
    }

    /// What is said of a button in a menu written with what no menu honors: `names`, which keep it out.
    static func refusedInAMenu(_ names: [String]) -> String {
        "A Button in a menu is a command chosen there: written with \(names.joined(separator: ", ")), it stands in no "
            + "menu" + (names.contains("menu") ? " - a command opening entries of its own is a `Menu`" : "")
    }
}
