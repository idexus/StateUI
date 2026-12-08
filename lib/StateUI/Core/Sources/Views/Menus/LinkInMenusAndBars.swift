// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Link {
    /// What a link's node is as a menu's command or a bar's action, made on `fresh` - a `MenuItemContract` or a
    /// `ToolbarButtonContract` node: its words and being enabled - written, or their states' read as the entry is
    /// described - who it is, what the made node wears, and the opening of its address when chosen - the address
    /// written, or its state's as it stands then - before its own handlers run; the rest left out by name, said by
    /// its caller. An address from a state neither can read keeps it out.
    /// Design: docs/design/views/builders.md#a-link-in-a-menu-or-on-a-bar
    @MainActor
    static func entry(of link: Node, on fresh: Node) -> Projection {
        let words = TextElementContract.text.token
        let address = LinkContract.address.token
        let clicked = ClickElementContract.clicked.token
        var made = link.projected(onto: fresh, by: ProjectionRules(
            own: [words, address], carried: ProjectionRules.worn(by: fresh.contract ?? MenuItemContract.self),
            readStates: [EnabledElementContract.isEnabled.token], carriedEvents: [clicked]))
        made.wordless = made.carry(words, of: link) != .carried
        // The address as it stands when chosen: the host is handed no state an entry cannot follow.
        let opened: (() -> String)?
        if let tie = link.driven[address] {
            opened = tie.current.map { current in { String(carried: current()) ?? "" } }
        } else {
            opened = link.properties[address]?.string.map { written in { written } }
        }
        if let opened {
            // The address opens first, as a link's in content does; the link's own handlers hear the click after.
            let handlers = made.made.events[clicked] ?? []
            made.made.events[clicked] = nil
            made.made.addHandler(clicked) { tellAct(ApplicationContract.launchAddress, opened()) }
            made.made.events[clicked, default: []] += handlers
        } else {
            made.refusing.append(Node.memberName(address.name))
        }
        made.leftOut = Array(Set(made.leftOut)).sorted()
        made.refusing = Array(Set(made.refusing)).sorted()
        return made
    }

    /// Whether a menu's or a bar's command can open the address `link` holds: written, or from a state read as it
    /// stands.
    static func opens(_ link: Node) -> Bool {
        let address = LinkContract.address.token
        return link.driven[address].map { $0.current != nil } ?? (link.properties[address] != nil)
    }

    /// What `link`, written in a menu, is there - said where something written on it was left out or keeps it out.
    @MainActor
    static func menuEntry(_ link: Link) -> Projection {
        said(entry(of: link.node, on: Node(contract: MenuItemContract.self)))
    }

    /// What `link`, written on a bar, is there - said where something written on it was left out or keeps it off.
    @MainActor
    static func barItem(_ link: Link) -> Projection {
        said(entry(of: link.node, on: Node(contract: ToolbarButtonContract.self)))
    }

    /// `made`, said once by name where something written on the link was left out or keeps it out.
    private static func said(_ made: Projection) -> Projection {
        if made.wordless {
            complain(wordlessInAMenuOrOnABar)
        } else if !made.refusing.isEmpty {
            complain(refusedInAMenuOrOnABar(made.refusing))
        } else if !made.leftOut.isEmpty {
            complain(leftOutOfAMenuOrABar(made.leftOut))
        }
        return made
    }

    /// What is said of a link in a menu or on a bar written with what it does not show: `names`, left out.
    static func leftOutOfAMenuOrABar(_ names: [String]) -> String {
        "A Link in a menu or on a bar is its words and the address it opens: \(names.joined(separator: ", ")) "
            + "written on it \(names.count == 1 ? "was" : "were") left out"
    }

    /// What is said of a link in a menu or on a bar with no words either can show, which keeps it out.
    static let wordlessInAMenuOrOnABar = "A Link in a menu or on a bar is its words: with none - or words from a "
        + "state neither can read as it is described - it stands in no menu and on no bar"

    /// What is said of a link in a menu or on a bar written with what neither honors: `names`, which keep it out.
    static func refusedInAMenuOrOnABar(_ names: [String]) -> String {
        "A Link in a menu or on a bar opens its address there: written with \(names.joined(separator: ", ")), it "
            + "stands in no menu and on no bar"
    }
}

extension ToolbarButton {
    /// The action a `Link` written on a bar is: its words, who it is, the look a bar's item wears and the opening of
    /// its address.
    @MainActor
    init(projecting link: Link) {
        let item = Link.barItem(link)
        self.init()
        node = item.made
        refused = item.refused
    }
}
