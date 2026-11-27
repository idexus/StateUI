// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ContextMenuContract` on a host: a view offers its menu - items, separators and submenus as the tree says them -
/// the menu follows the states its entries read, one with no entries is none, and one open goes with its view.
@_spi(Host) public enum ContextMenuFamily: ConformanceFamily {
    public static let name = "ContextMenu"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("aViewOffersItsMenuAsTheTreeSaysIt", proves: [
                VerdictSubject(ContextMenuContract.self),
            ], needs: [
                VerdictSubject(TextElementContract.text, on: MenuContract.self),
                VerdictSubject(MenuSeparatorContract.self),
                VerdictSubject(TextElementContract.text, on: "MenuItem"),
                VerdictSubject(EnabledElementContract.isEnabled, on: "MenuItem"),
            ]) { s in
                s.start { MenuPage(heard: Received()) }

                s.expect(try s.menu(of: s.element("row")), "Copy;-;!Paste;Share[Mail]")
            },
            ConformanceCase("theMenuFollowsTheStatesItsEntriesRead", proves: [
                VerdictSubject(ContextMenuContract.self),
            ], needs: [
                VerdictSubject(EnabledElementContract.isEnabled, on: "MenuItem"),
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            ]) { s in
                s.start { MenuPage(heard: Received()) }
                let row = try s.element("row")

                try s.perform(.activate, on: s.element("allow"))
                try s.settle { try s.menu(of: row) == "Copy;-;Paste;Share[Mail]" }
                s.expect(try s.menu(of: row), "Copy;-;Paste;Share[Mail]", "an item that can now be chosen")

                try s.perform(.activate, on: s.element("more"))
                try s.settle { try s.menu(of: row) == "Copy;-;Paste;Share[Mail;Chat]" }
                s.expect(try s.menu(of: row), "Copy;-;Paste;Share[Mail;Chat]", "an entry added to the submenu")
            },
            ConformanceCase("aMenuWithNoEntriesIsNone", proves: [
                VerdictSubject(ContextMenuContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let entries = State(wrappedValue: ["Open"])
                s.start {
                    VStack {
                        Text("Row").contextMenu {
                            entries.wrappedValue.map { MenuItem($0).id($0) }
                        }.id("row")
                        Button("Empty").onClicked { entries.wrappedValue = [] }.id("empty")
                    }
                }
                let row = try s.element("row")
                s.expect(try s.menu(of: row), "Open")

                try s.perform(.activate, on: s.element("empty"))
                try s.settle { try s.menu(of: row) == "" }
                s.expect(try s.menu(of: row), "", "no menu offered")
            },
            ConformanceCase("anOpenMenuGoesWithItsView", proves: [
                VerdictSubject(ContextMenuContract.self),
            ], needs: [VerdictSubject(TextElementContract.text, on: "MenuItem")]) { s in
                let shows = State(wrappedValue: true)
                s.start {
                    VStack {
                        if shows.wrappedValue {
                            Text("Row").contextMenu { MenuItem("Copy").id("copy") }.id("row")
                        }
                        Text("Beside").id("beside")
                    }
                }
                try s.perform(.openMenu, on: s.element("row"))
                try s.settle { try s.shownMenu() == "Copy" }
                s.expect(try s.shownMenu(), "Copy", "the menu the user asked for, open")

                shows.wrappedValue = false
                try s.settle { try s.shownMenu() == nil }
                s.expect(try s.shownMenu(), nil, "gone with its view")
            },
        ]
    }
}

/// A row with a context menu whose entries follow the page's states, saying what the user chose.
struct MenuPage: View {
    let heard: Received<String>

    @State private var canPaste = false
    @State private var shares = ["Mail"]

    var body: some View {
        let (heard, canPaste, shares) = (self.heard, $canPaste, $shares)
        return VStack {
            Text("Row").contextMenu {
                MenuItem("Copy").onClicked { heard.values.append("copy") }.id("copy")
                MenuSeparator().id("separator")
                MenuItem("Paste").isEnabled(canPaste.wrappedValue).onClicked { heard.values.append("paste") }.id("paste")
                Menu("Share") {
                    shares.wrappedValue.map { share in
                        MenuItem(share).onClicked { heard.values.append("share \(share)") }.id("share \(share)")
                    }
                }.id("share")
            }.id("row")
            Button("Allow paste").onClicked { canPaste.wrappedValue = true }.id("allow")
            Button("More shares").onClicked { shares.wrappedValue.append("Chat") }.id("more")
        }
    }
}
