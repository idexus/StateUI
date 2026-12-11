// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Button {
    /// What a button is as a menu's command or a bar's action, made on `fresh` - a `MenuItemContract` or a
    /// `ToolbarButtonContract` node - from `button`, a button's node: its words and being enabled - written, or their
    /// states' read as the item is described - who it is, what the made node wears, its role where the context has
    /// one, and its click's handlers with their gates; on a bar its own menu and the states it is in too. The rest is
    /// left out - a window's role, a menu of its own in a menu, the command staying - and what would silently break -
    /// a handle, another event's handler, nothing to show - keeps it out; each by name, which its caller says.
    /// Design: docs/design/views/builders.md#a-button-in-a-menu
    @MainActor
    static func entry(of button: Node, on fresh: Node) -> Projection {
        let onABar = fresh.type == ToolbarButtonContract.nodeType
        let target = fresh.contract ?? MenuItemContract.self
        let role = ButtonContract.role.token
        var made = button.projected(onto: fresh, by: ProjectionRules(
            // Its form is a page's: a menu's entry and a bar's action stand in their context's own.
            own: [TextElementContract.text.token, role, ButtonContract.kind.token],
            carried: ProjectionRules.worn(by: target),
            readStates: [EnabledElementContract.isEnabled.token],
            carriedEvents: [ClickElementContract.clicked.token],
            passedChildren: onABar ? [ButtonMenuContract.nodeType, ContextMenuContract.nodeType] : [ButtonMenuContract.nodeType],
            carriedControlStates: onABar ? BarRole.actionStates : [], carriesStyle: onABar))
        if onABar { made.made.barStanding = BarStanding(author: ButtonContract.nodeType) }
        // A menu's entry is its words; a bar's action may be its picture alone.
        let spoken = made.carry(TextElementContract.text.token, of: button) == .carried
        made.wordless = !spoken && !(onABar && made.made.properties[IconElementContract.icon.token] != nil)

        // A role by its case, never its number: an action is destructive or not; a window's role is no menu's or bar's,
        // and the command stays without it.
        switch button.properties[role].flatMap(ButtonRole.init(memberValue:)) {
        case nil: break
        case .normal?: made.made.write(ActionElementContract.role, .normal)
        case .destructive?: made.made.write(ActionElementContract.role, .destructive)
        case .primary?, .cancel?: made.leftOut.append("role")
        }
        // A button's own menu opens from a bar's action as from a page's; a menu's entry opens none. On a bar its
        // context menu is the menu a held press opens - one menu a bar's button, the one beside its action first.
        let menus = button.children.filter { $0.type == ButtonMenuContract.nodeType }
        let held = button.children.first { $0.type == ContextMenuContract.nodeType }
        if onABar {
            made.made.children = menus
            if let held, menus.isEmpty {
                made.made.children = [Node(contract: ButtonMenuContract.self, children: held.children)]
                made.made.write(ButtonMenuElementContract.menuOpening, .longPress)
            } else if held != nil {
                made.leftOut.append("contextMenu")
            }
        } else if !menus.isEmpty {
            made.leftOut.append("menu")
        }

        made.leftOut = Array(Set(made.leftOut)).sorted()
        made.refusing = Array(Set(made.refusing)).sorted()
        return made
    }


    /// What `button`, written in a menu, is there - said where something written on it was left out or keeps it out.
    @MainActor
    static func menuEntry(_ button: Button) -> Projection {
        let made = entry(of: button.node, on: Node(contract: MenuItemContract.self))
        if made.wordless {
            complain(wordlessInAMenu)
        } else if !made.refusing.isEmpty {
            complain(refusedInAMenu(made.refusing))
        } else if !made.leftOut.isEmpty {
            complain(leftOutOfAMenu(made.leftOut))
        }
        return made
    }

    /// What `button`, written on a bar, is there - said where something written on it was left out or keeps it off.
    /// Design: docs/design/views/builders.md#a-button-on-a-bar
    @MainActor
    static func barItem(_ button: Button) -> Projection {
        let made = entry(of: button.node, on: Node(contract: ToolbarButtonContract.self))
        if made.wordless {
            complain(wordlessOnABar)
        } else if !made.refusing.isEmpty {
            complain(refusedOnABar(made.refusing))
        } else if !made.leftOut.isEmpty {
            complain(leftOutOfABar(made.leftOut))
        }
        return made
    }

    /// What is said of a button in a menu written with what a menu does not show: `names`, left out.
    static func leftOutOfAMenu(_ names: [String]) -> String {
        "A Button in a menu is its words, its picture and what it does: \(names.joined(separator: ", ")) written on "
            + "it \(names.count == 1 ? "was" : "were") left out"
            + (names.contains("menu") ? " - a command opening entries of its own is a `Menu`" : "")
    }

    /// What is said of a button in a menu with no words a menu can show, which keeps it out.
    static let wordlessInAMenu = "A Button in a menu is its words: with none - or words from a state a menu cannot read "
        + "as it is described - it stands in no menu"

    /// What is said of a button in a menu written with what no menu honors: `names`, which keep it out.
    static func refusedInAMenu(_ names: [String]) -> String {
        "A Button in a menu is a command chosen there: written with \(names.joined(separator: ", ")), it stands in no menu"
    }

    /// What is said of a button on a bar written with what a bar does not show: `names`, left out.
    static func leftOutOfABar(_ names: [String]) -> String {
        "A Button on a bar is its words, its picture, its look there and what it does: \(names.joined(separator: ", ")) "
            + "written on it \(names.count == 1 ? "was" : "were") left out"
    }

    /// What is said of a button on a bar with neither words nor a picture, which keeps it off.
    static let wordlessOnABar = "A Button on a bar is its words or its picture: with neither - or words from a state a "
        + "bar cannot read as it is described - it stands on no bar"

    /// What is said of a button on a bar written with what no bar honors: `names`, which keep it off.
    static func refusedOnABar(_ names: [String]) -> String {
        "A Button on a bar is an action chosen there: written with \(names.joined(separator: ", ")), it stands on no bar"
    }

    /// Where it stands on a bar, each part only where said: the pane of its sidebar view, the edge of the bar or its
    /// overflow, and its order among the others, lower earlier.
    public func placement(
        _ pane: SidebarViewPane? = nil, at position: ToolbarPosition? = nil, order: Int? = nil
    ) -> PlacedButton {
        PlacedButton(self).placement(pane, at: position, order: order)
    }

    /// Whether it hides on a bar with its sidebar view's sidebar rather than move to the start of the detail's part
    /// while the sidebar is not shown.
    public func hidesWithSidebar(_ value: Bool) -> PlacedButton {
        PlacedButton(self).hidesWithSidebar(value)
    }
}

extension ToolbarButton {
    /// The action a `Button` written on a bar is: its words, its picture, who it is, the look a bar's item wears, its
    /// own menu and what it does - made by a host or a conformance case as an application's bar makes it.
    @MainActor
    @_spi(Host) public init(projecting button: Button) {
        let item = Button.barItem(button)
        self.init()
        node = item.made
        refused = item.refused
    }
}
