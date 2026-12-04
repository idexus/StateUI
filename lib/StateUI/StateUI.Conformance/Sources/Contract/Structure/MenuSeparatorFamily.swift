// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `MenuSeparatorContract` on a host: a separator stands between the entries it parts, and goes where the tree takes
/// it away; in a view's menu, a button's and the page's, and in a submenu of each, the entries on both sides of it
/// act, each its own, and it stays where it stood as an entry comes before it.
@_spi(Host) public enum MenuSeparatorFamily: ConformanceFamily {
    public static let name = "MenuSeparator"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("aSeparatorPartsItsEntries", proves: [
                VerdictSubject(MenuSeparatorContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let parted = State(wrappedValue: true)
                s.start {
                    VStack {
                        Text("Row").contextMenu {
                            MenuItem("Cut")
                            if parted.wrappedValue { Separator() }
                            MenuItem("Delete")
                        }.id("row")
                        Button("Join").onClicked { parted.wrappedValue = false }.id("join")
                    }
                }
                let row = try s.element("row")
                s.expect(try s.menu(of: row), "Cut;-;Delete")

                try s.perform(.activate, on: s.element("join"))
                try s.settle { try s.menu(of: row) == "Cut;Delete" }
                s.expect(try s.menu(of: row), "Cut;Delete")
            },
            around("inAViewsMenu", needs: VerdictSubject(ContextMenuContract.self)) { entries in
                AnyView(Text("Row").contextMenu(entries).id("holder"))
            } menu: { s in
                try s.menu(of: s.element("holder"))
            },
            around("inAButtonsMenu", needs: VerdictSubject(ButtonMenuContract.self)) { entries in
                MenuButtons.standing(ButtonContract.nodeType.name, "Holder", entries: entries)
            } menu: { s in
                try s.buttonMenu(of: s.element("holder"))
            },
            around("inThePagesMenu", needs: VerdictSubject(MenuBarContract.self)) { entries in
                AnyView(NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    VStack { Text("Page") }.menuBar { Menu("File", items: entries) }
                } destination: { _ in Text("Note") })
            } menu: { s in
                let bar = try s.menu(of: s.element(ofType: WindowContract.nodeType))
                return bar.hasPrefix("File[") && bar.hasSuffix("]") ? String(bar.dropFirst(5).dropLast()) : bar
            },
        ]
    }

    /// The entries around a menu's line and around a submenu's each act, and both lines stay as an entry comes
    /// before them - in the menu `holding` hands its entries to, which `menu` reads.
    @MainActor
    static func around(
        _ place: String, needs holder: VerdictSubject,
        holding: @escaping @MainActor (@escaping @MainActor () -> MenuEntries) -> AnyView,
        menu: @escaping @MainActor (CaseHarness) throws -> String
    ) -> ConformanceCase {
        ConformanceCase("theEntriesAroundALineAct.\(place)", proves: [
            VerdictSubject(MenuSeparatorContract.self),
        ], needs: [holder, VerdictSubject(ClickElementContract.clicked, on: "MenuItem")]) { s in
            let (heard, grown) = (Received<String>(), State(wrappedValue: false))
            s.start { holding { return entries(heard, grown: grown.wrappedValue) } }
            let read = { try menu(s) }
            try s.settle { try read() == "Cut;-;Delete;More[Mail;-;Print]" }
            s.expect(try read(), "Cut;-;Delete;More[Mail;-;Print]", "a line in the menu and one in its submenu")

            let chosen = ["cut", "delete", "mail", "print"]
            for (before, entry) in chosen.enumerated() {
                try s.perform(.activate, on: s.element(entry))
                s.settle { heard.values.count == before + 1 }
            }
            s.expect(heard.values, chosen, "the entries on both sides of each line, each its own")

            grown.wrappedValue = true
            s.settle { (try? read()) == "Undo;Cut;-;Delete;More[Mail;-;Print]" }
            s.expect(try read(), "Undo;Cut;-;Delete;More[Mail;-;Print]", "both lines where they stood")
            try s.perform(.activate, on: s.element("delete"))
            s.settle { heard.values.count == chosen.count + 1 }
            s.expect(heard.values.last, "delete", "and the entry after the line still its own")
        }
    }

    /// A line between two entries that act, and a submenu after them holding another - Undo before them once `grown`.
    @MainActor @MenuBuilder
    static func entries(_ heard: Received<String>, grown: Bool) -> MenuEntries {
        if grown { MenuItem("Undo").id("undo") }
        MenuItem("Cut").onClicked { heard.values.append("cut") }.id("cut")
        Separator().id("line")
        MenuItem("Delete").onClicked { heard.values.append("delete") }.id("delete")
        Menu("More") {
            MenuItem("Mail").onClicked { heard.values.append("mail") }.id("mail")
            Separator()
            MenuItem("Print").onClicked { heard.values.append("print") }.id("print")
        }.id("more")
    }
}
