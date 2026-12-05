// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Menu {
    /// What a menu is one level down in another menu or on the menu bar, made from `button`, the button opening it:
    /// a `MenuContract` node of its words and being enabled - written, or their states' read as it is described - its
    /// picture, who it is, and the entries its menu holds; the rest is left out, and what a menu cannot honor - a
    /// handler, a handle - keeps it out; each by name, which its caller says.
    /// Design: docs/design/views/builders.md#a-menu-in-another-menu-or-on-a-bar
    @MainActor
    static func entry(of button: Node) -> Projection {
        var made = button.projected(onto: Node(contract: MenuContract.self), by: ProjectionRules(
            own: [TextElementContract.text.token, ButtonMenuElementContract.menuOpening.token],
            carried: ProjectionRules.worn(by: MenuContract.self),
            readStates: [EnabledElementContract.isEnabled.token], passedChildren: [ButtonMenuContract.nodeType]))
        made.wordless = made.carry(TextElementContract.text.token, of: button) != .carried
        made.made.children = button.children.first { $0.type == ButtonMenuContract.nodeType }?.children ?? []
        made.leftOut = Array(Set(made.leftOut)).sorted()
        made.refusing = Array(Set(made.refusing)).sorted()
        return made
    }

    /// What `menu`, written in another menu or on the menu bar, is there - said where something written on it was left
    /// out or keeps it out.
    @MainActor
    static func submenu(_ menu: Menu) -> Projection {
        let made = entry(of: menu.node)
        if made.wordless {
            complain(wordlessInAMenu)
        } else if !made.refusing.isEmpty {
            complain(refusedInAMenu(made.refusing))
        } else if !made.leftOut.isEmpty {
            complain(leftOutOfAMenu(made.leftOut))
        }
        return made
    }

    /// What `menu`, written on the menu bar, is there: a menu of words alone - its picture left out, which no
    /// platform's menu bar shows - said where something written on it was left out or keeps it out.
    @MainActor
    static func menuBarMenu(_ menu: Menu) -> Projection {
        var made = entry(of: menu.node)
        if made.made.properties.removeValue(forKey: IconElementContract.icon.token) != nil || made.leftOut.contains("icon") {
            made.leftOut = Array(Set(made.leftOut + ["icon"])).sorted()
        }
        if made.wordless {
            complain(wordlessInAMenu)
        } else if !made.refusing.isEmpty {
            complain(refusedInAMenu(made.refusing))
        } else if !made.leftOut.isEmpty {
            complain(leftOutOfTheMenuBar(made.leftOut))
        }
        return made
    }

    /// What is said of a menu on the menu bar written with what the menu bar does not show: `names`, left out.
    static func leftOutOfTheMenuBar(_ names: [String]) -> String {
        "A Menu on the menu bar is its words and its entries: \(names.joined(separator: ", ")) written on it "
            + "\(names.count == 1 ? "was" : "were") left out"
    }

    /// What is said of a menu in another menu written with what a menu does not show: `names`, left out.
    static func leftOutOfAMenu(_ names: [String]) -> String {
        "A Menu inside a menu is its words, its picture and its entries: \(names.joined(separator: ", ")) written on "
            + "it \(names.count == 1 ? "was" : "were") left out"
    }

    /// What is said of a menu in another menu with no words a menu can show, which keeps it out.
    static let wordlessInAMenu = "A Menu inside a menu is its words: with none - or words from a state a menu cannot "
        + "read as it is described - it stands in no menu"

    /// What is said of a menu in another menu written with what no menu honors: `names`, which keep it out.
    static func refusedInAMenu(_ names: [String]) -> String {
        "A Menu inside a menu opens its entries there: written with \(names.joined(separator: ", ")), it stands in no "
            + "menu"
    }
}

extension Menu {
    /// Where it stands on a bar, each part only where said: the pane of its sidebar view, the edge of the bar or its
    /// overflow - where it is a submenu under its words - and its order among the others, lower earlier.
    public func placement(
        _ pane: SidebarViewPane? = nil, at position: ToolbarPosition? = nil, order: Int? = nil
    ) -> ToolbarButton {
        ToolbarButton(projecting: self).placement(pane, at: position, order: order)
    }

    /// Whether it hides on a bar with its sidebar view's sidebar rather than move to the start of the detail's part
    /// while the sidebar is not shown.
    public func hidesWithSidebar(_ value: Bool) -> ToolbarButton {
        ToolbarButton(projecting: self).hidesWithSidebar(value)
    }
}

extension Menu {
    /// What `menu`, written on a bar, is there - the bar's button opening it, made as a button's own is - said of the
    /// menu where something written on it was left out or keeps it off.
    @MainActor
    static func barItem(_ menu: Menu) -> Projection {
        let made = Button.entry(of: menu.node, on: Node(contract: ToolbarButtonContract.self))
        if made.wordless {
            complain(wordlessOnABar)
        } else if !made.refusing.isEmpty {
            complain(refusedOnABar(made.refusing))
        } else if !made.leftOut.isEmpty {
            complain(leftOutOfABar(made.leftOut))
        }
        return made
    }

    /// What is said of a menu on a bar written with what a bar does not show: `names`, left out.
    static func leftOutOfABar(_ names: [String]) -> String {
        "A Menu on a bar is its words, its picture, its look there and its entries: \(names.joined(separator: ", ")) "
            + "written on it \(names.count == 1 ? "was" : "were") left out"
    }

    /// What is said of a menu on a bar with neither words nor a picture, which keeps it off.
    static let wordlessOnABar = "A Menu on a bar is its words or its picture: with neither it stands on no bar"

    /// What is said of a menu on a bar written with what no bar honors: `names`, which keep it off.
    static func refusedOnABar(_ names: [String]) -> String {
        "A Menu on a bar opens its entries there: written with \(names.joined(separator: ", ")), it stands on no bar"
    }
}

extension ToolbarButton {
    /// The button a `Menu` written on a bar is: its words, its picture, who it is, the look a bar's item wears and its
    /// menu, which its click opens.
    @MainActor
    init(projecting menu: Menu) {
        let item = Menu.barItem(menu)
        self.init()
        node = item.made
        refused = item.refused
    }
}
