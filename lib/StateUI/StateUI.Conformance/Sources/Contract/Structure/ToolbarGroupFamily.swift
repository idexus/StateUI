// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ToolbarGroupContract` on a host: a page's groups stand on its own bar while it is shown - a pushed page's
/// alone - a group's items together, by their order and at their position, out of reach with a disabled group, the
/// room between them its own, a lone item's own group told from one its author declared; a sidebar view's stand in the pane of its bar they name
/// over the page shown there, move to the other pane as their pane changes, and while the sidebar is not shown stand
/// at the detail's start or hide with it; those declared for the bar at a page's foot stand there, a group's items
/// together, as on the bar at its top - every button bare there, so a lone item's own is told apart at the top alone.
@_spi(Host) public enum ToolbarGroupFamily: ConformanceFamily {
    public static let name = "ToolbarGroup"

    public static var cases: [ConformanceCase] {
        (written + ToolbarSearchFieldFamily.written).proving(ToolbarGroupContract.self)
    }

    /// Every case written for the contract: its own members, and a tier's its family takes up.
    @MainActor static var written: [ConformanceCase] {
        [
            ConformanceCase("theVisiblePagesItemsStandOnItsBar", proves: [
                VerdictSubject(ToolbarGroupContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: "ToolbarButton")]) { s in
                let path = State(wrappedValue: [Int]())
                let heard = Received<String>()
                s.start {
                    NavigationStack(path.projectedValue) {
                        DeclaringPage { [ToolbarButton("Save").onClicked { heard.values.append("save") }.id("save")] }
                    } destination: { _ in
                        DeclaringPage { [ToolbarButton("Share").onClicked { heard.values.append("share") }.id("share")] }
                    }
                }

                try s.perform(.activate, on: s.element("save"))
                s.settle { heard.values == ["save"] }

                path.wrappedValue = [1]
                s.settle { (try? s.element("share")) != nil }
                try s.perform(.activate, on: s.element("share"))
                s.settle { heard.values.count == 2 }
                s.expect(heard.values, ["save", "share"], "each page's own, while it is the visible one")
            },
            ConformanceCase("aPushedPageShowsItsOwnAlone", proves: [VerdictSubject(ToolbarGroupContract.self)]) { s in
                let path = State(wrappedValue: [Int]())
                s.start {
                    NavigationStack(path.projectedValue) {
                        DeclaringPage { [ToolbarButton("Save").id("save")] }
                    } destination: { _ in
                        DeclaringPage { [ToolbarButton("Share").id("share")] }
                    }
                }
                let bar = { try s.bar(of: try shownPage(s)) }

                try s.settle { try bar() == "|[save]|" }
                s.expect(try bar(), "|[save]|")

                path.wrappedValue = [1]
                try s.settle { try bar() == "|[share]|" }
                s.expect(try bar(), "|[share]|", "the pushed page's own, none of the page under it")

                path.wrappedValue = []
                try s.settle { try bar() == "|[save]|" }
                s.expect(try bar(), "|[save]|", "back, as it stood")
            },
            ConformanceCase("aGroupsItemsStandTogether", proves: [VerdictSubject(ToolbarGroupContract.self)]) { s in
                s.start {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Page").toolbar {
                            ToolbarGroup {
                                ToolbarButton("Bold").id("bold")
                                ToolbarButton("Italic").id("italic")
                            }
                            ToolbarButton("Share").id("share")
                        }
                    } destination: { _ in Text("Pushed") }
                }
                let bar = { try s.bar(of: try shownPage(s)) }

                try s.settle { try bar() == "|[bold italic] [share]|" }
                s.expect(try bar(), "|[bold italic] [share]|", "one group, then an item standing alone")
            },
            ConformanceCase("aLoneItemsGroupStandsAlone", proves: [VerdictSubject(ToolbarGroupContract.standsAlone)]) { s in
                s.start {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Page").toolbar {
                            ToolbarGroup {
                                ToolbarButton("Bold").id("bold")
                            }
                            ToolbarButton("Share").id("share")
                        }
                    } destination: { _ in Text("Pushed") }
                }
                let alone = { (id: String) in
                    try s.element(id).parent.flatMap { try s.held(ToolbarGroupContract.standsAlone, on: $0) }
                }

                try s.settle { try alone("share") == true }
                s.expect(try alone("share"), true, "a lone item's own")
                s.expect(try alone("bold"), false, "one its author declared, of one too")
            },
            ConformanceCase("anItemAStateShowsComesAndGoesWithIt", proves: [VerdictSubject(ToolbarGroupContract.self)]) { s in
                let shown = State(wrappedValue: true)
                s.start {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Page").toolbar {
                            ToolbarGroup {
                                Button("Bold") {}.id("bold")
                                Button("Italic") {}.isVisible(shown.projectedValue).id("italic")
                            }
                            Button("Share") {}.isVisible(shown.projectedValue).id("share")
                        }
                    } destination: { _ in Text("Pushed") }
                }
                let bar = { try s.bar(of: try shownPage(s)) }
                try s.settle { try bar() == "|[bold italic] [share]|" }
                s.expect(try bar(), "|[bold italic] [share]|")

                shown.wrappedValue = false
                try s.settle { try bar() == "|[bold]|" }
                s.expect(try bar(), "|[bold]|", "an item the state hides left out, one alone with its group")

                shown.wrappedValue = true
                try s.settle { try bar() == "|[bold italic] [share]|" }
                s.expect(try bar(), "|[bold italic] [share]|", "and shown again")
            },
            MemberCases.holds(ToolbarGroupContract.spacing, on: "ToolbarGroup", 4, then: 12),
            ConformanceCase("groupsStandByTheirOrder", proves: [VerdictSubject(ToolbarGroupContract.order)]) { s in
                s.start {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        DeclaringPage {
                            [
                                ToolbarButton("Save").id("save"),
                                ToolbarButton("Later").id("later").placement(order: 1),
                                ToolbarButton("Home").id("home"),
                            ]
                        }
                    } destination: { _ in Text("Pushed") }
                }
                let bar = { try s.bar(of: try shownPage(s)) }

                try s.settle { try bar() == "|[save] [home] [later]|" }
                s.expect(try bar(), "|[save] [home] [later]|", "the group of order 1 after those of 0")
            },
            ConformanceCase("aGroupStandsAtItsPosition", proves: [VerdictSubject(ToolbarGroupContract.position)]) { s in
                let away = State(wrappedValue: false)
                s.start {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        DeclaringPage(beside: [Button("Away") { away.wrappedValue = true }.id("change")],
                                      key: "\(away.wrappedValue)") {
                            [
                                ToolbarButton("Filter").id("filter").placement(at: .start),
                                ToolbarButton("Home").id("home"),
                                ToolbarButton("Save").id("save").placement(at: away.wrappedValue ? .overflow : .end),
                            ]
                        }
                    } destination: { _ in Text("Pushed") }
                }
                let bar = { reading(try s.bar(of: try shownPage(s))) }

                try s.settle { try bar() == "[filter] [home] [save]|" }
                s.expect(try bar(), "[filter] [home] [save]|", "the start's first in reading order, then the end's")

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try bar() == "[filter] [home]|save" }
                s.expect(try bar(), "[filter] [home]|save", "behind the overflow")
            },
            ConformanceCase("aStacksItemsStandOnEveryPageItShows", proves: [
                VerdictSubject(ToolbarGroupContract.self),
            ]) { s in
                let path = State(wrappedValue: [Int]())
                s.start {
                    NavigationStack(path.projectedValue) {
                        DeclaringPage { [ToolbarButton("Save").id("save")] }
                    } destination: { _ in DeclaringPage { [ToolbarButton("Share").id("share")] } }
                    .toolbar { ToolbarButton("Home").id("home") }
                }
                let items = { everyItem(try s.bar(of: try shownPage(s))) }

                try s.settle { try items() == "save home" }
                s.expect(try items(), "save home", "the page's own nearer the title, its stack's at the edge")

                path.wrappedValue = [1]
                try s.settle { try items() == "share home" }
                s.expect(try items(), "share home", "a pushed page's own, and its stack's still")
            },
            ConformanceCase("whatIsWrittenOnAListStandsOnItsPagesBars", proves: [
                VerdictSubject(ToolbarGroupContract.self), VerdictSubject(ToolbarGroupContract.barEdge),
            ], needs: [VerdictSubject(ItemsViewContract.self)]) { s in
                let chosen = State(wrappedValue: false)
                s.start(reducesMotion: true) {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        ItemsView(0..<60) { Text("Row \($0)").padding(12) }
                            .toolbar { ToolbarButton("Add").id("add") }
                            .toolbar(.bottom) { if chosen.wrappedValue { ToolbarButton("Clear").id("clear") } }
                    } destination: { _ in Text("Pushed") }
                }
                let read = { (edge: ToolbarEdge) in reading(try s.bar(of: try shownPage(s), at: edge)) }
                try s.settle { try read(.top) == "[add]|" }
                s.expect(try read(.top), "[add]|", "on the bar at its top")

                chosen.wrappedValue = true
                try s.settle { try read(.bottom) == "[clear]|" }
                s.expect(try read(.bottom), "[clear]|", "and at its foot, as it comes")
            },
            ConformanceCase("aBottomToolbarsItemsStandAtThePagesFoot", proves: [
                VerdictSubject(ToolbarGroupContract.barEdge),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: "ToolbarButton")]) { s in
                let path = State(wrappedValue: [Int]())
                let heard = Received<String>()
                s.start {
                    NavigationStack(path.projectedValue) {
                        VStack { Text("Page") }
                            .toolbar { ToolbarButton("Save").id("save") }
                            .toolbar(.bottom) {
                                ToolbarButton("Clear").onClicked { heard.values.append("clear") }.id("clear")
                                ToolbarButton("Archive").placement(at: .start).id("archive")
                            }
                    } destination: { _ in
                        VStack { Text("Pushed") }.toolbar(.bottom) { ToolbarButton("Share").id("share") }
                    }
                }
                // Read as its reader meets it: where an item stands is `position`'s to prove.
                let foot = { reading(try s.bar(of: try shownPage(s), at: .bottom)) }

                try s.settle { try foot() == "[archive] [clear]|" }
                s.expect(try foot(), "[archive] [clear]|", "at the page's foot")
                s.expect(reading(try s.bar(of: try shownPage(s))), "[save]|", "and none on the bar at its top")
                try s.perform(.activate, on: s.element("clear"))
                s.settle { heard.values == ["clear"] }
                s.expect(heard.values, ["clear"], "chosen there")

                path.wrappedValue = [1]
                try s.settle { try foot() == "[share]|" }
                s.expect(try foot(), "[share]|", "a pushed page's own alone")
            },
            ConformanceCase("groupsAtThePagesFootStandAsDeclared", proves: [
                VerdictSubject(ToolbarGroupContract.barEdge),
            ]) { s in
                let path = State(wrappedValue: [Int]())
                s.start { FootGroupsPages(path: path.projectedValue) }
                let foot = { reading(try s.bar(of: try shownPage(s), at: .bottom)) }

                try s.settle { try foot() == "[bold italic] [share]|" }
                s.expect(try foot(), "[bold italic] [share]|", "a group of several, then an item standing alone")
                s.expect(reading(try s.bar(of: try shownPage(s))), "|", "and none on the bar at its top")

                path.wrappedValue = [1]
                try s.settle { try foot() == "[underline] [print]|" }
                s.expect(try foot(), "[underline] [print]|", "a group of one, then an item standing alone")
            },
            ConformanceCase("aColumnsPageShowsItsFootsItems", proves: [
                VerdictSubject(ToolbarGroupContract.barEdge),
            ]) { s in
                // Each page alone in its column, in no stack.
                s.start {
                    SidebarView {
                        VStack { Text("Folders") }.toolbar(.bottom) { ToolbarButton("New").id("new") }
                    } detail: {
                        VStack { Text("Notes") }.toolbar(.bottom) { ToolbarButton("Reply").id("reply") }
                    }
                    .showsSidebar(State(wrappedValue: true).projectedValue)
                }
                let sidebar = { everyItem(try s.bar(of: try sidebarPage(s), at: .bottom)) }
                let detail = { everyItem(try s.bar(of: try detailPage(s), at: .bottom)) }

                try s.settle { try sidebar() == "new" && detail() == "reply" }
                s.expect(try sidebar(), "new", "at the sidebar's foot")
                s.expect(try detail(), "reply", "at the detail's")
            },
            ConformanceCase("aPageInNoStackShowsItsItems", proves: [
                VerdictSubject(ToolbarGroupContract.barEdge),
            ]) { s in
                // A window's page, then the pages of a window's tabs, of tabs in a tab, and of tabs beside a sidebar, each in
                // no stack.
                for (depth, place) in ["in the window", "in a tab", "in a tab of a tab", "in a tab beside a sidebar"].enumerated() {
                    let inTabs = depth > 0
                    let tab = State(wrappedValue: 0)
                    s.start(reducesMotion: true) {
                        if inTabs {
                            let tabs = TabView([0, 1]) { LonePage(number: $0) }.selection(tab.projectedValue)
                            switch depth {
                            case 1: tabs
                            case 2: TabView([0]) { _ in tabs }
                            default: SidebarView { Text("Sections") } detail: { tabs }
                            }
                        } else {
                            LonePage(number: 0)
                        }
                    }
                    for number in inTabs ? [0, 1, 0] : [0] {
                        tab.wrappedValue = number
                        let shown = { () throws -> MountedElement in
                            let page = inTabs ? try s.element(ofType: .tabView).visiblePage : try s.element(ofType: .page)
                            guard let page else { throw NoShownPage() }
                            return page
                        }
                        let bars = { try (everyItem(s.bar(of: shown(), at: .top)), everyItem(s.bar(of: shown(), at: .bottom))) }
                        try s.settle { try bars() == ("edit\(number)", "share\(number)") }
                        s.expect(try bars().0, "edit\(number)", "\(place), page \(number): at its top")
                        s.expect(try bars().1, "share\(number)", "\(place), page \(number): at its foot")
                    }
                }
            },
            ConformanceCase("aSheetsPageInNoStackShowsItsFootAlone", proves: [
                VerdictSubject(ToolbarGroupContract.barEdge),
            ]) { s in
                let shown = State(wrappedValue: false)
                s.start(reducesMotion: true) {
                    VStack { Text("Under") }.sheet(isPresented: shown.projectedValue) { LonePage(number: 1).id("sheet") }
                }
                shown.wrappedValue = true
                s.turn()
                let page = { () throws -> MountedElement in
                    guard let page = try s.element(ofType: .sheet).first(type: .page) else { throw NoShownPage() }
                    return page
                }
                try s.settle { try everyItem(s.bar(of: page(), at: .bottom)) == "share1" }
                s.expect(try everyItem(s.bar(of: page(), at: .bottom)), "share1", "at its foot")
                s.expect(try everyItem(s.bar(of: page(), at: .top)), "", "a stack alone brings a sheet its top bar")
            },
            ConformanceCase("aSidebarViewsDetailItemsStandBesideTheDetailsOwn", proves: [
                VerdictSubject(ToolbarGroupContract.pane),
            ]) { s in
                s.start {
                    SidebarView {
                        DeclaringPage { [ToolbarButton("Folder").id("folder")] }
                    } detail: {
                        NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                            DeclaringPage { [ToolbarButton("Save").id("save")] }
                        } destination: { _ in Text("Pushed") }
                    }
                    .showsSidebar(State(wrappedValue: true).projectedValue)
                    .toolbar {
                        ToolbarButton("Add").id("add").placement(.sidebar)
                        ToolbarButton("Home").id("home")
                    }
                }
                let pane = { everyItem(try s.bar(of: try shownPage(s))) }

                try s.settle { try pane() == "save home" }
                s.expect(try pane(), "save home", "the detail's own nearer the title, its pane's at the edge")
            },
            ConformanceCase("aSidebarViewsSidebarItemsStandBesideTheSidebarsOwn", proves: [
                VerdictSubject(ToolbarGroupContract.pane),
            ]) { s in
                s.start {
                    SidebarView {
                        DeclaringPage { [ToolbarButton("Folder").id("folder")] }
                    } detail: {
                        DeclaringPage { [ToolbarButton("Save").id("save")] }
                    }
                    .showsSidebar(State(wrappedValue: true).projectedValue)
                    .toolbar {
                        ToolbarButton("Add").id("add").placement(.sidebar)
                        ToolbarButton("Home").id("home")
                    }
                }
                let pane = { everyItem(try s.bar(of: try sidebarPage(s))) }

                try s.settle { try pane() == "folder add" }
                s.expect(try pane(), "folder add", "the sidebar's own nearer the title, its pane's at the edge")
            },
            ConformanceCase("anItemWhosePaneChangesMovesToTheOther", proves: [
                VerdictSubject(ToolbarGroupContract.pane),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let inDetail = State(wrappedValue: false)
                s.start {
                    SidebarView {
                        DeclaringPage()
                    } detail: {
                        DeclaringPage(beside: [Button("Move") { inDetail.wrappedValue = true }.id("change")]) {
                            [ToolbarButton("Save").id("save")]
                        }
                    }
                    .showsSidebar(State(wrappedValue: true).projectedValue)
                    .toolbar { ToolbarButton("Pin").id("pin").placement(inDetail.wrappedValue ? .detail : .sidebar) }
                }
                let detail = { try s.bar(of: try detailPage(s)) }

                try s.settle { try detail() == "|[save]|" }
                s.expect(try detail(), "|[save]|", "in the sidebar's pane")

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try detail() == "|[save] [pin]|" }
                s.expect(try detail(), "|[save] [pin]|", "moved to the detail's pane")
            },
            ConformanceCase("aHiddenSidebarsItemsStandAtTheDetailsStartOrHide", proves: [
                VerdictSubject(ToolbarGroupContract.hidesWithSidebar),
            ], needs: [VerdictSubject(SidebarViewContract.showsSidebar)]) { s in
                // Hidden once shown: a sidebar view first given a wide room shows its sidebar.
                let open = State(wrappedValue: true)
                s.start {
                    SidebarView {
                        DeclaringPage()
                    } detail: {
                        DeclaringPage { [ToolbarButton("Save").id("save")] }
                    }
                    .showsSidebar(open.projectedValue)
                    .toolbar {
                        ToolbarButton("Add").id("add").placement(.sidebar)
                        ToolbarButton("Filter").id("filter").placement(.sidebar).hidesWithSidebar(true)
                    }
                }
                let detail = { reading(try s.bar(of: try detailPage(s))) }
                let split = try s.element(ofType: SidebarViewContract.nodeType)
                try s.settle { try s.held(SidebarViewContract.showsSidebar, on: split) == true }

                open.wrappedValue = false
                try s.settle { try detail() == "[add] [save]|" }
                s.expect(try detail(), "[add] [save]|", "the sidebar's moved to the detail's start, the hiding one gone")
            },
        ]
    }
}

/// A stack whose pages declare groups for the bar at their foot, three items a page so that every bar has room for
/// them: its root a group of several and an item alone, a pushed page a group of one and an item alone.
private struct FootGroupsPages: View {
    let path: Binding<[Int]>

    var body: some View {
        NavigationStack(path) {
            VStack { Text("Page") }
                .toolbar(.bottom) {
                    ToolbarGroup {
                        ToolbarButton("Bold").id("bold")
                        ToolbarButton("Italic").id("italic")
                    }
                    ToolbarButton("Share").id("share")
                }
        } destination: { _ in
            VStack { Text("Pushed") }
                .toolbar(.bottom) {
                    ToolbarGroup { ToolbarButton("Underline").id("underline") }
                    ToolbarButton("Print").id("print")
                }
        }
    }
}

/// A bar as its reader meets it, in reading order: the groups on it - the start's, then the end's - "|", then what
/// stands behind its overflow. Whether the start stands at an edge of its own is a host's look, which its own tests
/// prove: a bar with no leading edge stands the start's first among its actions.
func reading(_ bar: String) -> String {
    let parts = bar.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
    guard parts.count == 3 else { return bar }
    let onBar = [parts[0], parts[1]].filter { !$0.isEmpty }.joined(separator: " ")
    return onBar + "|" + parts[2]
}

/// A pane of a sidebar view's bar as its reader meets it, whatever room the pane has: every item in reading order,
/// those behind its More last. Which fit a pane's room is a host's look, which its own tests prove.
func everyItem(_ bar: String) -> String {
    bar.split { "|[] ".contains($0) }.joined(separator: " ")
}

/// The page a case's sidebar view shows in its sidebar.
@MainActor func sidebarPage(_ s: CaseHarness) throws -> MountedElement {
    guard let page = try s.element(ofType: .sidebarView).arrangedChildren.first?.visiblePage else { throw NoShownPage() }
    return page
}

/// A page of `number` with an action on each of its bars, in no stack of its own.
private struct LonePage: View {
    let number: Int

    var body: some View {
        VStack { Text("Page \(number)") }
            .pageTitle("Page \(number)")
            .toolbar { ToolbarButton("Edit").id("edit\(number)") }
            .toolbar(.bottom) { ToolbarButton("Share").id("share\(number)") }
    }
}

/// The page a case's sidebar view shows in its detail.
@MainActor func detailPage(_ s: CaseHarness) throws -> MountedElement {
    guard let page = try s.element(ofType: .sidebarView).arrangedChildren.dropFirst().first?.visiblePage else {
        throw NoShownPage()
    }
    return page
}

/// The page the case's stack shows.
@MainActor func shownPage(_ s: CaseHarness) throws -> MountedElement {
    guard let page = try s.element(ofType: .navigationStack).visiblePage else { throw NoShownPage() }
    return page
}

/// What a case finds where its stack shows no page.
struct NoShownPage: Error {}
