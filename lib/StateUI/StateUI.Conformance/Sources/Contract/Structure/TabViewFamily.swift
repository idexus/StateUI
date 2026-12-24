// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `TabViewContract` on a host: the tab the binding names shows; the user's choice lands on the binding and tells
/// the pages they appear and disappear, the program's is shown.
@_spi(Host) public enum TabViewFamily: ConformanceFamily {
    public static let name = "TabView"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("standsAloneShowingItsFirstTab", proves: [
                VerdictSubject(TabViewContract.self),
            ], needs: [VerdictSubject(ViewContract.layoutFrame, on: "Text")]) { s in
                let frames = Received<[Double]>()
                s.start {
                    TabView([0, 1]) { tab in
                        tab == 0 ? Text("Tab 0").hearsLayoutFrame { frames.values.append($0) } : Text("Tab 1")
                    }
                }
                s.settle { MemberCases.laidOut(frames) }
                s.expect(MemberCases.laidOut(frames), true, "its first tab's page laid out in the window")
            },
            ConformanceCase("theTabTheBindingNamesShows", proves: [
                VerdictSubject(TabViewContract.selectedTab),
            ]) { s in
                s.start {
                    TabView([0, 1]) { tab in
                        Text("Tab \(tab)").id("tab\(tab)")
                    }
                    .selection(State(wrappedValue: 1).projectedValue)
                }
                let tabs = try s.element(ofType: TabViewContract.nodeType)

                try s.settle { try s.held(TabViewContract.selectedTab, on: tabs) == 1 }
                s.expect(try s.held(TabViewContract.selectedTab, on: tabs), 1)
                s.expect(try s.held(VisualElementContract.isVisible, on: s.element("tab1")), true, "its page shown")
            },
            ConformanceCase("theUsersChoiceLandsOnTheBinding", proves: [
                VerdictSubject(TabViewContract.selectedTab), VerdictSubject(TabViewContract.selectedTabChanged),
            ]) { s in
                let tab = State(wrappedValue: 0)
                s.start { TabView([0, 1]) { tab in Text("Tab \(tab)") }.selection(tab.projectedValue) }
                let tabs = try s.element(ofType: TabViewContract.nodeType)

                try s.perform(.choose(1), on: tabs)
                s.settle { tab.wrappedValue == 1 }
                s.expect(tab.wrappedValue, 1)
                s.expect(try s.held(TabViewContract.selectedTab, on: tabs), 1)
            },
            ConformanceCase("aChoiceItsStateCannotTakeGoesBack", proves: [
                VerdictSubject(TabViewContract.selectedTab), VerdictSubject(TabViewContract.selectedTabChanged),
            ]) { s in
                let tab = State(wrappedValue: 0)
                let heard = Received<Int>()
                s.start {
                    TabView([0, 1]) { tab in Text("Tab \(tab)") }
                        // One way: the tabs show the state, which no tab chosen reaches.
                        .selection(tab.projectedValue.convert { $0 })
                        .onSelectionChanged { heard.values.append(tab.wrappedValue) }
                }
                let tabs = try s.element(ofType: TabViewContract.nodeType)

                try s.perform(.choose(1), on: tabs)
                s.turn()
                try s.settle { try s.held(TabViewContract.selectedTab, on: tabs) == 0 }
                s.expect(try s.held(TabViewContract.selectedTab, on: tabs), 0, "the tab the state holds")
                s.expect(heard.values, [], "and nobody hears of another")
            },
            ConformanceCase("theProgramsChoiceIsShown", proves: [
                VerdictSubject(TabViewContract.selectedTab),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let tab = State(wrappedValue: 0)
                s.start {
                    TabView([0, 1]) { number in
                        VStack { Button("Next") { tab.wrappedValue = 1 }.id("next\(number)") }
                    }
                    .selection(tab.projectedValue)
                }
                let tabs = try s.element(ofType: TabViewContract.nodeType)

                try s.perform(.activate, on: s.element("next0"))
                try s.settle { try s.held(TabViewContract.selectedTab, on: tabs) == 1 }
                s.expect(try s.held(TabViewContract.selectedTab, on: tabs), 1)
            },
            ConformanceCase("aTabViewInATabIsSelectedOnItsOwn", proves: [
                VerdictSubject(TabViewContract.selectedTab), VerdictSubject(TabViewContract.selectedTabChanged),
            ]) { s in
                let (outer, inner) = (State(wrappedValue: 0), State(wrappedValue: 0))
                s.start {
                    TabView([0, 1]) { tab in
                        tab == 0
                            ? AnyView(TabView([0, 1]) { Text("Inner \($0)") }.selection(inner.projectedValue))
                            : AnyView(Text("Outer 1"))
                    }
                    .selection(outer.projectedValue)
                }
                s.settle { s.elements(ofType: TabViewContract.nodeType).count == 2 }
                let tabViews = s.elements(ofType: TabViewContract.nodeType)
                guard tabViews.count == 2 else { return s.fail("no tab view in a tab") }
                let (outerTabs, innerTabs) = (tabViews[0], tabViews[1])

                try s.perform(.choose(1), on: innerTabs)
                s.settle { inner.wrappedValue == 1 }
                s.expect(inner.wrappedValue, 1, "the inner tab view's choice")
                s.expect(outer.wrappedValue, 0, "the outer one's unmoved")
                s.expect(try s.held(TabViewContract.selectedTab, on: innerTabs), 1)
                s.expect(try s.held(TabViewContract.selectedTab, on: outerTabs), 0)
            },
            ConformanceCase("aHeadedTabViewIsSelectedOnItsOwn", proves: [
                VerdictSubject(TabViewContract.selectedTab), VerdictSubject(TabViewContract.selectedTabChanged),
            ], needs: [VerdictSubject(SidebarViewContract.self)]) { s in
                let tab = State(wrappedValue: 0)
                s.start {
                    SidebarView { Text("Sidebar") } detail: {
                        TabView([0, 1]) { Text("Tab \($0)") }.selection(tab.projectedValue).pageTitle("Library")
                    }
                }
                let tabs = try s.element(ofType: TabViewContract.nodeType)

                try s.perform(.choose(1), on: tabs)
                s.settle { tab.wrappedValue == 1 }
                s.expect(tab.wrappedValue, 1)
                s.expect(try s.held(TabViewContract.selectedTab, on: tabs), 1)
            },
            ConformanceCase("aTabTheUserChoosesTellsItsPagesTheyAppearAndDisappear", proves: [
                VerdictSubject(TabViewContract.self),
            ], needs: [
                VerdictSubject(TabViewContract.selectedTabChanged), VerdictSubject(PageContract.appearing),
                VerdictSubject(PageContract.disappearing),
            ]) { s in
                let log = Received<String>()
                s.start { TabView([0, 1]) { tab in Text("Tab \(tab)").loggingPhases(log, as: "tab\(tab)") } }
                let tabs = try s.element(ofType: TabViewContract.nodeType)
                s.settle { log.values.contains("tab0 appearing") }
                log.values = []

                try s.perform(.choose(1), on: tabs)
                s.settle { log.values.contains("tab1 appearing") && log.values.contains("tab0 disappearing") }
                s.expect(log.values.sorted(), ["tab0 disappearing", "tab1 appearing"], "no navigation phase for a tab")
            },
            ConformanceCase("theTabShownInsteadOfOneThatWentLandsOnTheBinding", proves: [
                VerdictSubject(TabViewContract.tabShownInstead),
            ], needs: [
                VerdictSubject(TabViewContract.selectedTab), VerdictSubject(TabViewContract.selectedTabChanged),
            ]) { s in
                let offered = State(wrappedValue: [0, 1])
                let tab = State(wrappedValue: 1)
                let heard = Received<Int>()
                s.start {
                    TabView(offered.wrappedValue) { Text("Tab \($0)") }
                        .selection(tab.projectedValue)
                        .onSelectionChanged { heard.values.append(tab.wrappedValue) }
                }
                let tabs = try s.element(ofType: TabViewContract.nodeType)
                try s.settle { try s.held(TabViewContract.selectedTab, on: tabs) == 1 }

                offered.wrappedValue = [0]
                s.settle { tab.wrappedValue == 0 }
                s.expect(tab.wrappedValue, 0, "the binding follows the tab shown instead")
                s.expect(try s.held(TabViewContract.selectedTab, on: tabs), 0, "the tab shown")

                offered.wrappedValue = []
                for _ in 0..<5 { s.turn() }
                s.expect(tab.wrappedValue, 0, "no tabs: the binding keeps its own")

                offered.wrappedValue = [0, 1]
                s.settle { tabs.children.count == 2 }
                try s.settle { try s.held(TabViewContract.selectedTab, on: tabs) == 0 }
                s.expect(tab.wrappedValue, 0, "refilled, the tab it holds shown")
                s.turn()
                s.expect(heard.values, [], "none of it the user's choice")

                try s.perform(.choose(1), on: tabs)
                s.settle { tab.wrappedValue == 1 }
                s.turn()
                s.expect(heard.values, [1], "a choice of the user's heard once")
            },
            ConformanceCase("aTabMovedStaysShown", proves: [
                VerdictSubject(TabViewContract.self),
            ], needs: [VerdictSubject(TabViewContract.selectedTabChanged)]) { s in
                let offered = State(wrappedValue: [0, 1, 2])
                s.start(reducesMotion: true) {
                    TabView(offered.wrappedValue) { tab in VStack { Text("Tab \(tab)") }.id("tab\(tab)") }
                }
                let tabs = try s.element(ofType: TabViewContract.nodeType)
                try s.perform(.choose(1), on: tabs)
                try s.settle { try s.held(TabViewContract.selectedTab, on: tabs) == 1 }

                offered.wrappedValue = [2, 0, 1]
                for _ in 0..<5 { s.turn() }
                s.expect(try s.held(TabViewContract.selectedTab, on: tabs), 2, "the tab the user chose, at its new place")
                s.expect(try s.held(VisualElementContract.isVisible, on: s.element("tab1")), true, "its page shown")

                offered.wrappedValue = [2, 0]
                s.settle { tabs.children.count == 2 }
                for _ in 0..<5 { s.turn() }
                s.expect(try s.held(TabViewContract.selectedTab, on: tabs), 1,
                    "the tab shown gone: the tab at its place, else the last")
            },
        ]
    }
}
