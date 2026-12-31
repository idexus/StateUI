// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ButtonMenuContract` on a host: a button holding a menu - a button among views, a bar's button - offers its
/// entries - an entry chosen runs - and follows the states they read; one with a click of its own splits, its click
/// its action and its menu apart. Each case made for every element wearing `ButtonMenuElement`, and a bar's button on
/// the bar at the page's foot too; behind a bar's overflow its menu is a submenu, its own action first.
@_spi(Host) public enum ButtonMenuFamily: ConformanceFamily {
    public static let name = "ButtonMenu"

    public static var cases: [ConformanceCase] {
        let bar = ToolbarButtonContract.nodeType.name
        return Specimens.wearing(ButtonMenuElementContract.self).flatMap { element in
            [offers(element), splits(element), follows(element)]
        } + [offers(bar, at: .foot), splits(bar, at: .foot), offers(bar, at: .toolbar), splits(bar, at: .toolbar),
             submenu(at: .topOverflow), submenu(at: .footOverflow),
             holdingNothing(at: .topOverflow), holdingNothing(at: .footOverflow)]
    }

    /// A button's menu offers its entries, and an entry chosen runs.
    @MainActor
    static func offers(_ element: String, at place: MenuButtons.BarPlace = .top) -> ConformanceCase {
        ConformanceCase("\(element)\(place.named).aButtonsMenuOffersItsEntries", proves: [
            VerdictSubject(ButtonMenuContract.self),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: "MenuItem")]) { s in
            let heard = Received<String>()
            s.start {
                MenuButtons.standing(element, "Share", at: place) {
                    Button("Mail") { heard.values.append("mail") }.id("mail")
                    Separator()
                    Button("Link").isEnabled(false).id("link")
                }
            }
            s.expect(try s.buttonMenu(of: s.element("share")), "Mail;-;!Link")

            try s.perform(.activate, on: s.element("mail"))
            s.settle { heard.values == ["mail"] }
            s.expect(heard.values, ["mail"], "the entry chosen runs")
        }
    }

    /// A button with a click of its own splits: its click its action, its menu apart.
    @MainActor
    static func splits(_ element: String, at place: MenuButtons.BarPlace = .top) -> ConformanceCase {
        ConformanceCase("\(element)\(place.named).aButtonWithAClickOfItsOwnSplits", proves: [
            VerdictSubject(ButtonMenuContract.self),
        ], needs: [ButtonMenuElementFamily.clicking(element), VerdictSubject(ClickElementContract.clicked, on: "MenuItem")]) { s in
            let heard = Received<String>()
            s.start {
                MenuButtons.standing(
                    element, "Save", clicked: { heard.values.append("save") }, at: place,
                    entries: { Button("Save as") { heard.values.append("save as") }.id("saveAs") })
            }
            let save = try s.element("save")
            try s.perform(.activate, on: save)
            s.settle { heard.values == ["save"] }
            s.expect(heard.values, ["save"], "a click is the button's own action")
            s.expect(try s.buttonMenu(of: save), "Save as", "and its menu stands apart")

            try s.perform(.activate, on: s.element("saveAs"))
            s.settle { heard.values == ["save", "save as"] }
            s.expect(heard.values, ["save", "save as"], "an entry of its menu chosen")
        }
    }

    /// A bar's button behind its overflow, at the top or at the page's foot, is a submenu under its words: its own
    /// action first where its click is its own, a line, then its menu's entries - an entry chosen runs.
    @MainActor
    static func submenu(at place: MenuButtons.BarPlace) -> ConformanceCase {
        let element = ToolbarButtonContract.nodeType.name
        return ConformanceCase("\(element)\(place.named).aButtonsMenuIsASubmenuItsOwnActionFirst", proves: [
            VerdictSubject(ButtonMenuContract.self),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: "MenuItem")]) { s in
            let heard = Received<String>()
            s.start {
                MenuButtons.standing(
                    element, "Save", clicked: { heard.values.append("save") }, at: place,
                    entries: { Button("Save as") { heard.values.append("save as") }.id("saveAs") })
            }
            let save = try s.element("save")
            try s.settle { try s.buttonMenu(of: save) == "Save;-;Save as" }
            s.expect(try s.buttonMenu(of: save), "Save;-;Save as", "its own action, a line, its entries")

            try s.perform(.activate, on: s.element("saveAs"))
            s.settle { heard.values == ["save as"] }
            s.expect(heard.values, ["save as"], "an entry of the submenu chosen")
        }
    }

    /// A bar's button behind its overflow whose menu holds nothing stands there as its own action, at the top or at
    /// the page's foot: no submenu of nothing in its place.
    @MainActor
    static func holdingNothing(at place: MenuButtons.BarPlace) -> ConformanceCase {
        let element = ToolbarButtonContract.nodeType.name
        return ConformanceCase("\(element)\(place.named).aButtonsMenuHoldingNothingLeavesItsOwnAction", proves: [
            VerdictSubject(ButtonMenuContract.self),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: element)]) { s in
            let heard = Received<String>()
            s.start {
                MenuButtons.standing(element, "Save", clicked: { heard.values.append("save") }, at: place, entries: {})
            }
            try s.perform(.activate, on: s.element("save"))
            s.settle { heard.values == ["save"] }
            s.expect(heard.values, ["save"], "its own action, chosen where it stands")
        }
    }

    /// A button's menu follows the states its entries read.
    @MainActor
    static func follows(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aButtonsMenuFollowsTheStatesItsEntriesRead", proves: [
            VerdictSubject(ButtonMenuContract.self),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let shares = State(wrappedValue: ["Mail"])
            s.start {
                MenuButtons.standing(
                    element, "Share", entries: { shares.wrappedValue.map { Button($0).id($0) } },
                    beside: [Button("More") { shares.wrappedValue.append("Chat") }.id("more")])
            }
            let share = try s.element("share")
            s.expect(try s.buttonMenu(of: share), "Mail")

            try s.perform(.activate, on: s.element("more"))
            try s.settle { try s.buttonMenu(of: share) == "Mail;Chat" }
            s.expect(try s.buttonMenu(of: share), "Mail;Chat", "an entry added")
        }
    }
}
