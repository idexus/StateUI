// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `MenuContract` on a host: a submenu stands under its caption, holds its entries, can be taken out of reach, and
/// says the caption and the reach the tree changes them to.
@_spi(Host) public enum MenuFamily: ConformanceFamily {
    public static let name = "Menu"

    public static var cases: [ConformanceCase] { written.proving(MenuContract.self) }

    /// Every case written for the contract: its own members, and a tier's its family takes up.
    @MainActor static var written: [ConformanceCase] {
        [
            ConformanceCase("aSubmenuStandsUnderItsCaptionHoldingItsEntries", proves: [
                VerdictSubject(MenuContract.self), VerdictSubject(TextElementContract.text, on: MenuContract.self),
            ]) { s in
                s.start { MenuPage(heard: Received()) }

                s.expect(try s.menu(of: s.element("row")).hasSuffix("Share[Mail]"), true)
            },
            ConformanceCase("aSubmenusCaptionAndReachFollowTheTree", proves: [
                VerdictSubject(TextElementContract.text, on: MenuContract.self),
                VerdictSubject(EnabledElementContract.isEnabled, on: MenuContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let changed = State(wrappedValue: false)
                s.start {
                    VStack {
                        Text("Row").contextMenu {
                            Menu(changed.wrappedValue ? "Send" : "Share") { Button("Mail") }.isEnabled(!changed.wrappedValue)
                        }.id("row")
                        Button("Change").onClicked { changed.wrappedValue = true }.id("change")
                    }
                }
                let row = try s.element("row")
                s.expect(try s.menu(of: row), "Share[Mail]")

                // The submenu's own caption and reach: what its entries show under a submenu out of reach is each
                // platform's own - one holds them out of reach with it - and no user reaches them there.
                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.menu(of: row).hasPrefix("!Send[") }
                s.expect(try s.menu(of: row).hasPrefix("!Send["), true, "renamed, and out of reach")
            },
            MemberCases.holds(IconElementContract.icon, on: "Menu", "test_dot.png", then: "test_wide.png"),
        ] + MenuPlace.allCases.map(outOfReachByItsState) + [outOfReachByItsStateOnTheMenuBar]
    }

    /// A submenu its own state takes out of reach after it is built, and brings back - in a view's menu, a button's
    /// menu and the page's menu.
    @MainActor
    static func outOfReachByItsState(_ place: MenuPlace) -> ConformanceCase {
        ConformanceCase("aSubmenuItsStateDisablesIsOutOfReach\(place.name)", proves: [
            VerdictSubject(EnabledElementContract.isEnabled, on: MenuContract.self),
        ], needs: [place.holder, VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let enabled = State(wrappedValue: true)
            s.start {
                place.holding({
                    MenuBuilder.buildExpression(Menu("Item") { Button("Inner") }.isEnabled(enabled.projectedValue).id("item"))
                }, beside: Button("Turn").onClicked { enabled.wrappedValue.toggle() }.id("change"))
            }
            try s.settle { try place.menu(s) == "Item[Inner]" }
            try s.perform(.activate, on: s.element("change"))
            // What its entries show under a submenu out of reach is each platform's own.
            try s.settle { try place.menu(s).hasPrefix("!Item[") }
            s.expect(try place.menu(s).hasPrefix("!Item["), true, "out of reach by its state")
            try s.perform(.activate, on: s.element("change"))
            try s.settle { try place.menu(s) == "Item[Inner]" }
            s.expect(try place.menu(s), "Item[Inner]", "in reach again")
        }
    }

    /// A menu on the menu bar its own state takes out of reach after it is built, and brings back.
    @MainActor
    static var outOfReachByItsStateOnTheMenuBar: ConformanceCase {
        ConformanceCase("aMenuOnTheMenuBarItsStateDisablesIsOutOfReach", proves: [
            VerdictSubject(EnabledElementContract.isEnabled, on: MenuContract.self),
        ], needs: [VerdictSubject(MenuBarContract.self), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let enabled = State(wrappedValue: true)
            s.start {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    VStack { Button("Turn").onClicked { enabled.wrappedValue.toggle() }.id("change") }
                        .menuBar { Menu("File") { Button("New") }.isEnabled(enabled.projectedValue) }
                } destination: { _ in Text("Note") }
            }
            let bar = { try s.menu(of: s.element(ofType: WindowContract.nodeType)) }
            try s.settle { try bar() == "File[New]" }
            try s.perform(.activate, on: s.element("change"))
            try s.settle { try bar().hasPrefix("!File[") }
            s.expect(try bar().hasPrefix("!File["), true, "out of reach by its state")
            try s.perform(.activate, on: s.element("change"))
            try s.settle { try bar() == "File[New]" }
            s.expect(try bar(), "File[New]", "in reach again")
        }
    }
}
