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
            ConformanceCase("aButtonsContextMenuStandsBesideItsClickAndItsMenu", proves: [
                VerdictSubject(ContextMenuContract.self),
            ], needs: [
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
                VerdictSubject(ButtonMenuContract.self),
            ]) { s in
                let heard = Received<String>()
                s.start {
                    VStack {
                        Button("Save") { heard.values.append("save") }
                            .menu { Button("Save as") { heard.values.append("save as") } }
                            .contextMenu { Button("Copy") { heard.values.append("copy") } }
                            .id("save")
                    }
                }
                let save = try s.element("save")
                try s.perform(.activate, on: save)
                s.settle { heard.values == ["save"] }
                s.expect(heard.values, ["save"], "its click its own")
                s.expect(try s.buttonMenu(of: save), "Save as", "its menu beside it")
                s.expect(try s.menu(of: save), "Copy", "and its context menu, the user's asking away")
            },
            ConformanceCase("aCommandOffersItsAdditionalActionsInOneSubmenu", proves: [
                VerdictSubject(ContextMenuContract.self),
            ], needs: [
                VerdictSubject(TextElementContract.text, on: MenuContract.self),
                VerdictSubject(MenuSeparatorContract.self),
                VerdictSubject(ClickElementContract.clicked, on: "MenuItem"),
            ]) { s in
                let heard = Received<String>()
                s.start {
                    VStack {
                        Text("Document").contextMenu {
                            Button("Share") { heard.values.append("share") }
                                .contextMenu { Button("Pin") { heard.values.append("pin") }.id("pin") }
                                .menu { Button("Mail") { heard.values.append("mail") }.id("mail") }
                        }.id("document")
                    }
                }
                s.expect(try s.menu(of: s.element("document")), "Share[Share;-;Mail;-;Pin]")
                try s.perform(.activate, on: s.element(ofType: "MenuItem"))
                s.settle { heard.values == ["share"] }
                try s.perform(.activate, on: s.element("mail"))
                s.settle { heard.values == ["share", "mail"] }
                try s.perform(.activate, on: s.element("pin"))
                s.settle { heard.values.count == 3 }
                s.expect(heard.values, ["share", "mail", "pin"])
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
            ConformanceCase("anEntryAStateShowsComesAndGoesWithIt", proves: [
                VerdictSubject(ContextMenuContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let shown = State(wrappedValue: true)
                s.start {
                    VStack {
                        Text("Row").contextMenu {
                            Button("Open").id("open")
                            Separator().isVisible(shown.projectedValue).id("line")
                            Button("Delete").isVisible(shown.projectedValue).id("delete")
                        }.id("row")
                        Button("Hide") { shown.wrappedValue.toggle() }.id("hide")
                    }
                }
                let row = try s.element("row")
                s.expect(try s.menu(of: row), "Open;-;Delete")

                try s.perform(.activate, on: s.element("hide"))
                try s.settle { try s.menu(of: row) == "Open" }
                s.expect(try s.menu(of: row), "Open", "the entry and its line the state hides left out")

                try s.perform(.activate, on: s.element("hide"))
                try s.settle { try s.menu(of: row) == "Open;-;Delete" }
                s.expect(try s.menu(of: row), "Open;-;Delete", "and shown again")
            },
            ConformanceCase("aMenuWithNoEntriesIsNone", proves: [
                VerdictSubject(ContextMenuContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let entries = State(wrappedValue: ["Open"])
                s.start {
                    VStack {
                        Text("Row").contextMenu {
                            entries.wrappedValue.map { Button($0).id($0) }
                        }.id("row")
                        Button("Empty") { entries.wrappedValue = [] }.id("empty")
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
                            Text("Row").contextMenu { Button("Copy").id("copy") }.id("row")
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
                Button("Copy") { heard.values.append("copy") }.id("copy")
                Separator().id("separator")
                Button("Paste") { heard.values.append("paste") }.isEnabled(canPaste.wrappedValue).id("paste")
                Menu("Share") {
                    shares.wrappedValue.map { share in
                        Button(share) { heard.values.append("share \(share)") }.id("share \(share)")
                    }
                }.id("share")
            }.id("row")
            Button("Allow paste") { canPaste.wrappedValue = true }.id("allow")
            Button("More shares") { shares.wrappedValue.append("Chat") }.id("more")
        }
    }
}
