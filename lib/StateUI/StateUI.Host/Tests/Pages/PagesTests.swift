// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// What an arrangement of pages shows, the phases its pages hear, and the chrome and the way back a window offers,
/// the same on every host.
@MainActor
final class PagesTests: XCTestCase {
    private func node(
        _ id: String, _ type: NodeType, _ properties: [PropertyKey: MemberValue] = [:], events: [EventKey: Int32] = [:],
        children: [HostPatch] = []
    ) -> HostPatch {
        var patch = HostPatch(id: .named(id), type: type)
        patch.properties = properties
        patch.events = .replace(events)
        patch.children = .arranged(children)
        return patch
    }

    /// A window's pages are found in the tree's order, a stack's covered pages among them.
    func testAWindowsPagesAreFoundInTheTreesOrder() throws {
        let runtime = HostRuntime.still()
        let stack = node("stack", .navigationStack, children: [
            node("root", .page, children: [node("words", .text)]), node("pushed", .page),
        ])
        runtime.tree.apply(node("window", .window, children: [stack]), complete: true)

        XCTAssertEqual(try XCTUnwrap(runtime.tree.root).pages.map(\.id), [.named("root"), .named("pushed")])
    }

    /// A shortcut is the bar's item's: one hidden with the sidebar takes no key, and one the hidden sidebar's page hands to the
    /// detail's bar keeps its own.
    func testAShortcutFollowsTheBarGroupWhenTheSidebarHides() throws {
        let save = KeyboardShortcut("s")
        let open = KeyboardShortcut("o")
        let hidden = node("hidden", .toolbarButton, [
            .text: .string("Save"), .keyboardShortcut: save.memberValue,
        ])
        let moved = node("moved", .toolbarButton, [
            .text: .string("Open"), .keyboardShortcut: open.memberValue,
        ])
        let runtime = runtime(pageWindow(
            sidebar: [toolbarGroup("move", [moved])],
            split: [toolbarGroup("hide", [hidden], pane: .sidebar,
                                 hidesWithSidebar: true)],
            sidebarShown: false)) { _ in }
        let window = try XCTUnwrap(runtime.tree.root)

        XCTAssertNil(KeyboardShortcuts.target(of: save, under: window),
                     "the hidden sidebar action took its key")
        XCTAssertEqual(KeyboardShortcuts.target(of: open, under: window)?.id,
                       .named("moved"), "the action on the detail lost its key")
    }

    /// A sheet has no bar of its own: a stack on its visible path brings one, where its top page keeps it.
    func testASheetShowsABarOnlyWhereAStackBringsOne() throws {
        let runtime = HostRuntime.still()
        runtime.tree.apply(node("window", .window, children: [
            node("page", .page),
            node("stack", .navigationStack, children: [node("root", .page)]),
            node("bare", .navigationStack, children: [node("hidden", .page, [.showsNavigationBar: .bool(false)])]),
            node("split", .sidebarView, children: [
                node("sidebar", .page), node("detail", .navigationStack, children: [node("top", .page)]),
            ]),
        ]), complete: true)
        let root = try XCTUnwrap(runtime.tree.root)
        func brings(_ id: String) throws -> Bool { try XCTUnwrap(root.first(id: .named(id))).bringsABar }

        XCTAssertFalse(try brings("page"), "a page alone")
        XCTAssertTrue(try brings("stack"))
        XCTAssertFalse(try brings("bare"), "a stack whose top page hides its bar")
        XCTAssertTrue(try brings("split"), "a stack in the detail")
    }

    /// The bar a stack brings to a sheet offers a button closing it, but where the page it shows says it does not.
    func testASheetsStackOffersItsCloseButtonButWhereThePageSaysNot() throws {
        let runtime = HostRuntime.still()
        runtime.tree.apply(node("window", .window, children: [
            node("beneath", .navigationStack, children: [node("home", .page, children: [
                node("plain", .sheet, children: [node("page", .page)]),
                node("stacked", .sheet, children: [node("stack", .navigationStack, children: [node("root", .page)])]),
                node("finishing", .sheet, children: [
                    node("closed", .navigationStack, children: [node("finish", .page, [.showsCloseButton: .bool(false)])]),
                ]),
            ])]),
        ]), complete: true)
        let root = try XCTUnwrap(runtime.tree.root)
        func element(_ id: String) throws -> MountedElement { try XCTUnwrap(root.first(id: .named(id))) }

        XCTAssertFalse(try element("page").offersClose, "no bar, no button")
        XCTAssertTrue(try element("stack").offersClose)
        XCTAssertTrue(try element("root").offersItsSheetsClose, "on the bar over the stack's page")
        XCTAssertFalse(try element("closed").offersClose, "the page says it offers none")
        XCTAssertFalse(try element("home").offersItsSheetsClose, "a stack in no sheet")
    }

    /// A runtime holding `root`, whose phases are written down in the order told.
    private func runtime(_ root: HostPatch, told: @escaping (Int32) -> Void) -> HostRuntime {
        let runtime = HostRuntime.still()
        runtime.tree.apply(root, complete: true)
        runtime.tree.tellPhase = told
        return runtime
    }

    private func stackWindow(_ pages: [HostPatch]) -> HostPatch {
        node("window", .window, events: [.created: 1], children: [node("stack", .navigationStack, children: pages)])
    }

    private let first = [EventKey.appearing: Int32(2), .navigatedTo: 3]
    private let second = [EventKey.appearing: Int32(4), .navigatedTo: 5, .disappearing: 7, .navigatedFrom: 8]

    /// A window's visible page hears it is shown, navigated to as its stack's top, and then the window that it was
    /// made - before the host shows it.
    func testAWindowTellsItsPageThenThatItWasMade() throws {
        var told: [Int32] = []
        let runtime = runtime(stackWindow([node("a", .page, events: first), node("b", .page, events: second)])) {
            told.append($0)
        }

        _ = ShownWindow().show(try XCTUnwrap(runtime.tree.root), in: runtime.sessionPhases)

        XCTAssertEqual(told, [4, 5, 1])
    }

    /// A pop tells the page leaving everything it hears on a move before the page arriving hears anything.
    func testAPopTellsTheLeavingPageBeforeTheArrivingOne() throws {
        var told: [Int32] = []
        let runtime = runtime(stackWindow([node("a", .page, events: first), node("b", .page, events: second)])) {
            told.append($0)
        }
        _ = ShownWindow().show(try XCTUnwrap(runtime.tree.root), in: runtime.sessionPhases)
        told = []

        runtime.tree.apply(stackWindow([node("a", .page, events: first)]), complete: false)

        XCTAssertEqual(told, [7, 8, 2, 3])
    }

    /// A page made anew where one stood - another view in the stack's place - hears it is shown, as a page pushed
    /// there does.
    func testAPageMadeAnewInItsPlaceIsShown() throws {
        var told: [Int32] = []
        let runtime = runtime(stackWindow([node("a", .page, events: first)])) { told.append($0) }
        _ = ShownWindow().show(try XCTUnwrap(runtime.tree.root), in: runtime.sessionPhases)
        told = []

        var anew = node("a", .page, events: [.appearing: 9, .navigatedTo: 10])
        anew.replace = true
        runtime.tree.apply(stackWindow([anew]), complete: false)

        XCTAssertEqual(told, [9, 10])
    }

    /// A tabbed view's tabs stand in the window's row down its stacks and its sidebar view details - the page the
    /// window shows - and nowhere else: never in a sidebar, a tab of another or a sheet.
    func testTabsStandInTheWindowDownItsStacksAndDetails() throws {
        let tabs = { (id: String) in self.node(id, .tabView, children: [self.node("\(id).page", .page)]) }
        let runtime = runtime(node("window", .window, children: [
            node("split", .sidebarView, children: [
                tabs("sidebar"),
                node("stack", .navigationStack, children: [node("detail", .tabView, children: [
                    tabs("inner"), node("detail.page", .page, children: [presenting(tabs("sheet"))]),
                ])]),
            ]),
        ])) { _ in }
        let root = try XCTUnwrap(runtime.tree.root)
        let stands = { (id: String) in root.first(id: .named(id))?.tabsStandInWindow }

        XCTAssertEqual(stands("detail"), true, "down a sidebar view's detail and a stack")
        XCTAssertTrue(root.first(id: .named("split"))?.visibleTabView === root.first(id: .named("detail")))
        XCTAssertEqual(stands("sidebar"), false, "a sidebar keeps its own row")
        XCTAssertEqual(stands("inner"), false, "a tab of another keeps its own row")
        XCTAssertEqual(stands("sheet"), false, "a sheet keeps its own row")

        let bare = self.runtime(node("window", .window, children: [tabs("root")])) { _ in }
        XCTAssertEqual(bare.tree.root?.first(id: .named("root"))?.tabsStandInWindow, true, "the window's page")
    }

    /// Every tabbed view an arrangement of pages shows - through its pages and the arrangements in them - is what the
    /// chrome paints the bars' colors on again; none in a page's content, and a sheet's from its own page.
    func testTheTabbedViewsAnArrangementShowsAreFoundThroughItsPages() throws {
        let tabs = { (id: String) in self.node(id, .tabView, children: [self.node("\(id).page", .page)]) }
        let runtime = runtime(node("window", .window, children: [
            node("split", .sidebarView, children: [
                tabs("sidebar"),
                node("stack", .navigationStack, children: [node("detail", .tabView, children: [
                    tabs("inner"), node("detail.page", .page, children: [presenting(tabs("sheet"))]),
                ])]),
            ]),
        ])) { _ in }
        let split = try XCTUnwrap(runtime.tree.root?.first(id: .named("split")))

        XCTAssertEqual(split.tabViewsShown.map(\.id), [.named("sidebar"), .named("detail"), .named("inner")])
        XCTAssertEqual(try XCTUnwrap(split.first(id: .named("sheet"))).tabViewsShown.map(\.id), [.named("sheet")])
    }

    /// A page's bar says its title; a sidebar's page that says none - itself, or the root of a stack there - shows the
    /// application's name, as a sidebar stands under it; any other page says none.
    func testAnUntitledSidebarShowsTheApplicationsName() throws {
        let titled = [PageElementContract.title.token: MemberValue.string("Folders")]
        let runtime = runtime(node("window", .window, children: [
            node("split", .sidebarView, children: [
                node("menu", .navigationStack, children: [node("sidebar", .page)]),
                node("detail", .page),
            ]),
        ])) { _ in }
        let root = try XCTUnwrap(runtime.tree.root)
        let title = { (id: String) in root.first(id: .named(id))?.barTitle(applicationName: "Notes") }

        XCTAssertEqual(title("sidebar"), "Notes", "an untitled sidebar")
        XCTAssertEqual(title("detail"), "", "an untitled detail")

        let named = self.runtime(node("window", .window, children: [
            node("split", .sidebarView, children: [node("sidebar", .page, titled), node("detail", .page)]),
        ])) { _ in }
        XCTAssertEqual(named.tree.root?.first(id: .named("sidebar"))?.barTitle(applicationName: "Notes"), "Folders")
    }

    /// A stack shows its bar over a page that keeps one, and over tabs only where the selected tab stands in no stack
    /// of its own, whose bar is the one.
    func testAStacksBarShowsOnlyWhereNoStackBelowHasOne() throws {
        let hidden = [PropertyKey.showsNavigationBar: MemberValue.bool(false)]
        let runtime = runtime(node("window", .window, children: [node("stack", .navigationStack, children: [
            node("page", .page),
            node("bare", .page, hidden),
            node("pages", .tabView, children: [node("tab", .page)]),
            node("stacks", .tabView, children: [node("inner", .navigationStack, children: [node("top", .page)])]),
        ])])) { _ in }
        let root = try XCTUnwrap(runtime.tree.root)
        let shows = { (id: String) in root.first(id: .named(id))?.showsTheStacksBar }

        XCTAssertEqual(shows("page"), true)
        XCTAssertEqual(shows("bare"), false, "a page hiding its bar")
        XCTAssertEqual(shows("pages"), true, "tabs of pages wear the bar of the stack they stand on")
        XCTAssertEqual(shows("stacks"), false, "a tab that is a stack has a bar of its own")
    }

    /// Where a tabbed view's tabs stand is already right as it is applied, while the tree that holds it is made.
    func testTabsStandRightWhileTheirTreeIsMade() {
        var read: [String: Bool] = [:]
        let runtime = HostRuntime(
            clock: StillClock(), reducesMotion: { false },
            makeNative: { TabsReading($0) { read[$0] = $1 } }, log: { _ in })
        let tabs = { (id: String) in self.node(id, .tabView, children: [self.node("\(id).page", .page)]) }

        runtime.tree.apply(
            node("window", .window, children: [node("split", .sidebarView, children: [tabs("sidebar"), tabs("detail")])]),
            complete: true)

        XCTAssertEqual(read, ["sidebar": false, "detail": true])
    }

    /// A tab the tree asks for anew is selected; the user's selection stands where it is another tab there is.
    /// A tab the user selects on a tab view with no selection bound tells its pages at once: the phases the selection
    /// queues take a turn of their own, whatever else the choice carries.
    func testATabSelectedWithNothingBoundTellsItsPagesAtOnce() throws {
        let runtime = HostRuntime.still()
        runtime.tree.apply(node("window", .window, children: [node("tabs", .tabView, children: [
            node("a", .page, events: [.appearing: 2, .disappearing: 3]),
            node("b", .page, events: [.appearing: 4, .disappearing: 5]),
        ])]), complete: true)
        _ = ShownWindow().show(try XCTUnwrap(runtime.tree.root), in: runtime.sessionPhases)

        let tabs = try XCTUnwrap(runtime.tree.root?.first(id: .named("tabs")))
        runtime.tabSelected(tabs, from: 0, to: 1)

        XCTAssertFalse(runtime.pump.handlers.hasQueued, "the pages' phases wait for a turn nothing takes")
    }

    /// A tab the user selects shows another page in the window: the host shows its chrome again, as a render
    /// changing the chrome has it - the page's title, its bar - whatever the choice carries.
    func testATabSelectedShowsTheChromeAgain() throws {
        let runtime = HostRuntime.still()
        runtime.tree.apply(node("window", .window, children: [node("tabs", .tabView, children: [
            node("a", .page), node("b", .page),
        ])]), complete: true)
        _ = runtime.tree.takeChromeTouched()
        let presented = Presented()
        runtime.toolkit = presented

        runtime.tabSelected(try XCTUnwrap(runtime.tree.root?.first(id: .named("tabs"))), from: 0, to: 1)

        XCTAssertEqual(presented.chrome, [true])
    }

    /// The user took a stack's top pages away through the toolkit - its back button, a swipe - leaving `staying`
    /// pages: its path is told how long it is now, by the rule every host shares.
    func testAStackThePlatformPoppedShortensItsPath() throws {
        PoppedPathApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let stack = { runtime.tree.root?.first(type: .navigationStack) }
        XCTAssertEqual(stack()?.children.count, 3, "the root and two pages")

        runtime.stackPopped(try XCTUnwrap(stack()), staying: 2)
        runtime.pump.turn()

        XCTAssertEqual(stack()?.children.count, 2, "the root and the first page")
    }

    /// The user taking a stack's shown top page away - the event that took it carrying a depth - hears it disappear
    /// as it leaves, then that it is destroyed, as one the program takes away does.
    func testAPageTheUserPopsHearsItDisappears() throws {
        PhaseLog.said = []
        PhaseLogApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let stack = { runtime.tree.root?.first(type: .navigationStack) }
        try XCTUnwrap(stack()).setPagePresented(true, reason: .window)
        runtime.pump.turn()
        XCTAssertTrue(PhaseLog.said.contains("Pushed appearing"), "\(PhaseLog.said)")

        PhaseLog.said = []
        runtime.stackPopped(try XCTUnwrap(stack()), staying: 1)
        runtime.pump.turn()

        XCTAssertEqual(stack()?.children.count, 1)
        XCTAssertEqual(Array(PhaseLog.said.prefix(2)), ["Pushed disappearing", "Pushed destroying"], "\(PhaseLog.said)")
    }

    /// What the host was asked to show of the chrome, in turn.
    private final class Presented: RuntimeToolkit {
        var chrome: [Bool] = []
        func presentRendered(touchedChrome: Bool) { chrome.append(touchedChrome) }
        func presentFrame(movedChrome: Bool) {}
        func perform(_ call: HostActCall) {}
        func open(link address: String) {}
        func turn(_ toggle: MountedElement) {}
        func focus(_ element: MountedElement) {}
    }

    func testATabSelectionFollowsTheTreeAndTheUser() {
        var selection = TabSelection()
        XCTAssertEqual(selection.shown, 0)
        XCTAssertFalse(selection.request(nil))
        XCTAssertTrue(selection.request(2))
        XCTAssertFalse(selection.request(2), "asked again, nothing changes")
        XCTAssertEqual(selection.select(1, of: 3), 2, "the tab shown before")
        XCTAssertNil(selection.select(1, of: 3), "the tab shown already")
        XCTAssertNil(selection.select(5, of: 3), "no such tab")
        XCTAssertEqual(selection.shown, 1)

        // The tabs shrank under a selection: the tab shown before is the one there is, not the one that went.
        var shrunk = TabSelection()
        _ = shrunk.request(4)
        XCTAssertEqual(shrunk.select(0, of: 3), 2, "the last of the three shown, not the fifth that went")
        XCTAssertEqual(shrunk.select(2, of: 3), 0)
    }

    /// THE TREE NAMING NO TAB AMONG TABS IS TOLD THE ONE SHOWN, ONCE: where the selection named a tab that is not
    /// there, the tab shown - another at the same place, or the last there is - told once however often the tree says
    /// it again, and anew only after it named a tab; nothing told among no tabs, for a tab it names, or for a tree
    /// saying nothing.
    func testATreeNamingNoTabIsToldTheOneShownOnce() {
        var selection = TabSelection()
        XCTAssertEqual(selection.ask(-1, among: tabs(3)).tell, 0, "a first description naming none: the first shown")
        XCTAssertNil(selection.ask(-1, among: tabs(3)).tell, "said again, told once")
        let named = selection.ask(1, among: tabs(3))
        XCTAssertTrue(named.changed)
        XCTAssertNil(named.tell, "a tab it names")
        XCTAssertEqual(selection.ask(-1, among: tabs(2)).tell, 1, "the named tab gone: another at its place")
        XCTAssertNil(selection.ask(-1, among: tabs(2)).tell, "told once")
        XCTAssertNil(selection.ask(0, among: tabs(2)).tell, "a tab named anew in the same write")
        XCTAssertEqual(selection.ask(-1, among: tabs(2)).tell, 0, "named none again after naming one: told anew")

        var shrunk = TabSelection()
        _ = shrunk.ask(2, among: tabs(3))
        XCTAssertEqual(shrunk.ask(-1, among: tabs(2)).tell, 1, "the last there is")

        var emptied = TabSelection()
        _ = emptied.ask(1, among: tabs(2))
        XCTAssertNil(emptied.ask(-1, among: []).tell, "no tabs, nothing to tell")
        XCTAssertEqual(emptied.ask(-1, among: tabs(2)).tell, 1, "refilled, the tab shown told")

        var unsaid = TabSelection()
        XCTAssertNil(unsaid.ask(nil, among: tabs(3)).tell, "a tree saying nothing")
    }

    /// A TAB MOVED STAYS SHOWN: the tab the user sees - chosen, or the first while none is - is selected at its new
    /// place; where it went, its place stays shown; tabs standing as they stood change nothing; a tab the tree asks
    /// for anew is shown however the tabs moved.
    func testATabMovedStaysShown() {
        let (a, b, c) = (ElementID.named("a"), ElementID.named("b"), ElementID.named("c"))
        var chosen = TabSelection()
        _ = chosen.ask(nil, among: [a, b, c])
        XCTAssertEqual(chosen.select(1, of: 3), 0)
        XCTAssertTrue(chosen.ask(nil, among: [c, a, b]).changed, "the selection follows its tab")
        XCTAssertEqual(chosen.shown(among: 3), 2, "b at its new place")
        XCTAssertFalse(chosen.ask(nil, among: [c, a, b]).changed, "standing as they stood")

        var first = TabSelection()
        _ = first.ask(nil, among: [a, b, c])
        _ = first.ask(nil, among: [c, a, b])
        XCTAssertEqual(first.shown(among: 3), 1, "the first shown, none chosen: a at its new place")

        var gone = TabSelection()
        _ = gone.ask(nil, among: [a, b, c])
        _ = gone.select(1, of: 3)
        _ = gone.ask(nil, among: [a, c])
        XCTAssertEqual(gone.shown(among: 2), 1, "b gone: the tab at its place")

        var bound = TabSelection()
        _ = bound.ask(1, among: [a, b, c])
        XCTAssertTrue(bound.ask(2, among: [c, a, b]).changed)
        XCTAssertEqual(bound.shown(among: 3), 2, "the tree's own tab, where it moved")
        XCTAssertTrue(bound.ask(0, among: [b, c, a]).changed, "another tab asked for as they move")
        XCTAssertEqual(bound.shown(among: 3), 0)
    }

    /// Tabs `0..<count`, each an element of its own.
    private func tabs(_ count: Int) -> [ElementID] {
        (0..<count).map { ElementID.named("tab\($0)") }
    }

    /// The tab shown among the tabs there are: the selected one while it is there, else the last - one answer for the
    /// view and its row; none among no tabs.
    func testTheTabShownIsOneOfTheTabsThereAre() {
        var selection = TabSelection()
        XCTAssertEqual(selection.shown(among: 3), 0)
        _ = selection.request(2)
        XCTAssertEqual(selection.shown(among: 3), 2)
        XCTAssertEqual(selection.shown(among: 2), 1, "the selected tab gone, the last there is")
        XCTAssertNil(selection.shown(among: 0))
    }

    /// Only the first room wider than nothing decides: a room at least the breakpoint shows a hidden sidebar.
    func testASidebarShowsOnTheFirstWideRoomOnly() {
        var adaptation = SidebarAdaptation()
        XCTAssertFalse(adaptation.room(0, breakpoint: 700, shown: false), "no room yet")
        XCTAssertFalse(adaptation.decided, "a host still measures the room")
        XCTAssertTrue(adaptation.room(900, breakpoint: 700, shown: false))
        XCTAssertTrue(adaptation.decided, "a host measures it no more")
        XCTAssertFalse(adaptation.room(900, breakpoint: 700, shown: false), "decided once")

        var narrow = SidebarAdaptation()
        XCTAssertFalse(narrow.room(500, breakpoint: 700, shown: false))
    }

    /// A sidebar stands beside the detail from the breakpoint and over it below; one shown beside the detail closes
    /// as the window narrows it over, and nothing opens it as the window widens.
    func testASidebarBesideTheDetailClosesAsTheWindowNarrowsItOver() {
        var adaptation = SidebarAdaptation()
        XCTAssertEqual(adaptation.place(900, breakpoint: 700, shown: true).beside, true)
        let narrowed = adaptation.place(600, breakpoint: 700, shown: true)
        XCTAssertFalse(narrowed.beside)
        XCTAssertTrue(narrowed.closes, "beside, then over")
        XCTAssertFalse(adaptation.place(500, breakpoint: 700, shown: true).closes, "over already: the user's to close")
        XCTAssertFalse(adaptation.place(900, breakpoint: 700, shown: false).closes)
        XCTAssertFalse(adaptation.place(600, breakpoint: 700, shown: false).closes, "a hidden one has nothing to close")

        var first = SidebarAdaptation()
        XCTAssertFalse(first.place(600, breakpoint: 700, shown: true).closes, "placed over from the start")
    }

    func testASingleWindowPageShowsItsBarOnlyForTopContent() throws {
        let action = node("keep", .toolbarButton, [.text: .string("Keep")])
        let top = node("top", .toolbarGroup, children: [action])
        let bottom = node("foot", .toolbarGroup, [.barEdge: ToolbarEdge.bottom.memberValue], children: [action])
        let search = toolbarGroup("tools", [node("query", .toolbarSearchField)])
        func shows(_ slots: [HostPatch], _ properties: [PropertyKey: MemberValue] = [:]) throws -> Bool {
            let host = runtime(node("page", .page, properties, children: slots)) { _ in }
            return try XCTUnwrap(host.tree.root).showsItsOwnBar
        }
        XCTAssertFalse(try shows([]))
        XCTAssertFalse(try shows([bottom]))
        XCTAssertTrue(try shows([top]))
        XCTAssertTrue(try shows([search]))
        XCTAssertFalse(try shows([top], [.showsNavigationBar: .bool(false)]))
    }

    /// A page stands alone in its window, its sheet and a tab of tabs alone there, however deep the tabs; in a stack or a column
    /// it does not. Alone it has a bar of its own for its actions, but in a sheet.
    func testAPageStandsAloneInItsWindowAndItsTabs() throws {
        let page = node("page", .page, children: [
            node("top", .toolbarGroup, children: [node("keep", .toolbarButton, [.text: .string("Keep")])])
        ])
        func alone(_ holders: NodeType...) throws -> Bool {
            let tree = holders.reversed().reduce(page) { held, type in node("\(type.name) around \(held.id)", type, children: [held]) }
            let host = runtime(tree) { _ in }
            let found = try XCTUnwrap(host.tree.root?.pages.first)
            XCTAssertEqual(found.showsItsOwnBar, found.standsAlone && !holders.contains(.sheet), "\(holders)")
            return found.standsAlone
        }
        XCTAssertTrue(try alone())
        XCTAssertTrue(try alone(.window))
        XCTAssertTrue(try alone(.window, .tabView))
        XCTAssertTrue(try alone(.window, .tabView, .tabView))
        XCTAssertFalse(try alone(.window, .navigationStack))
        XCTAssertFalse(try alone(.window, .tabView, .navigationStack))
        XCTAssertFalse(try alone(.window, .navigationStack, .tabView))
        XCTAssertFalse(try alone(.window, .sidebarView))
        XCTAssertTrue(try alone(.window, .sheet))
        XCTAssertTrue(try alone(.window, .sheet, .tabView))
        XCTAssertFalse(try alone(.window, .sheet, .navigationStack))
    }

    /// A page's actions in a sheet no stack stands in show nowhere, which is said; at its foot, or on a stack's bar, they show.
    func testASheetSaysThatItsPagesActionsStandNowhere() throws {
        let words = "the toolbar of a page in it stands nowhere"
        func shows(_ sheet: HostPatch) -> Bool {
            let runtime = runtime(node("window", .window, children: [
                node("under", .page, children: [node("presented", .sheet, children: [sheet])])
            ])) { _ in }
            let shown = ShownWindow()
            _ = shown.show(runtime.tree.root!, in: runtime.sessionPhases)
            XCTAssertEqual(shown.sheets.count, 1)
            return hasComplained(words)
        }
        let action = [node("keep", .toolbarButton, [.text: .string("Keep")])]
        let foot = node("foot", .toolbarGroup, [.barEdge: ToolbarEdge.bottom.memberValue], children: action)
        let top = node("top", .toolbarGroup, children: action)
        XCTAssertFalse(shows(node("page", .page, children: [foot])))
        XCTAssertFalse(shows(node("stack", .navigationStack, children: [node("page", .page, children: [top])])))
        XCTAssertTrue(shows(node("page", .page, children: [top])))
    }

    /// An action's words stand on the bar beside its picture only where it says so, and always where it has none.
    func testAnActionShowsItsWordsBesideItsPictureWhereItSaysSo() throws {
        let runtime = runtime(node("page", .page, children: [
            node("items", .toolbarGroup, children: [
                node("words", .toolbarButton, [.text: .string("Words")]),
                node("picture", .toolbarButton, [.text: .string("Picture"), .icon: .string("add")]),
                node("both", .toolbarButton, [
                    .text: .string("Both"), .icon: .string("add"), .shows: TextAndIconShown.textAndIcon.memberValue,
                ]),
                node("hidden", .toolbarButton, [
                    .text: .string("Hidden"), .shows: TextAndIconShown.iconOnly.memberValue,
                ]),
                node("words alone", .toolbarButton, [
                    .text: .string("Words"), .icon: .string("add"), .shows: TextAndIconShown.textOnly.memberValue,
                ]),
            ]),
        ])) { _ in }
        let page = try XCTUnwrap(runtime.tree.root)

        XCTAssertEqual(page.chromeActions.primary.map(\.showsActionWords), [true, false, true, true, true])
        XCTAssertEqual(page.chromeActions.primary.map(\.showsActionPicture), [false, true, true, false, false])
    }

    /// Choosing a setting's entry turns it in one transaction of the user's: its state and its own handler's write
    /// show in one render.
    func testChoosingACheckedEntryRendersOnce() throws {
        CheckedApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let entry = try XCTUnwrap(runtime.tree.root?.first(type: .menuToggle))
        let renders = runtime.core.tally.renders

        entry.chosen(in: runtime)

        XCTAssertEqual(runtime.core.tally.renders, renders + 1, "the turn and its handler render together")
        XCTAssertEqual(runtime.tree.root?.first(type: .text)?.value(.text), .string("turns 1, bold true"))
    }

    /// An open menu shows what it was opened with: a setting put out of reach since is not turned by the choice still coming.
    func testASettingPutOutOfReachRefusesAChoiceStillComing() throws {
        CheckedApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let entry = try XCTUnwrap(runtime.tree.root?.first(type: .menuToggle))
        var disabled = HostPatch(id: entry.id, type: entry.type)
        disabled.properties = [.isEnabled: .bool(false)]
        entry.apply(disabled)
        XCTAssertFalse(entry.isEffectivelyEnabled)

        entry.chosen(in: runtime)
        runtime.pump.turn()

        XCTAssertEqual(runtime.tree.root?.first(type: .text)?.value(.text), .string("turns 0, bold false"))
    }

    /// The back button's words, where the page below says none, are the library's own in the system's language.
    func testTheBackButtonSpeaksTheSystemsLanguage() throws {
        let runtime = runtime(node("window", .window, children: [
            node("stack", .navigationStack, children: [
                node("home", .page, [PageElementContract.title.token: .string("Home")]),
                node("detail", .page, [PageElementContract.title.token: .string("Detail")]),
            ]),
        ])) { _ in }
        let root = try XCTUnwrap(runtime.tree.root)
        let english = try XCTUnwrap(HostUserLocale(words: ["en-GB", "Europe/London", "1", "1", "1", "0"]))
        let polish = try XCTUnwrap(HostUserLocale(words: ["pl-PL", "Europe/Warsaw", "1", "1", "1", "0"]))
        defer { runtime.core.setUserLocale(english) }

        runtime.core.setUserLocale(polish)
        let chrome = WindowChrome(window: root, arrangement: root.first(id: .named("stack")))

        XCTAssertEqual(chrome.back?.1, "Wstecz")
    }

    /// A page saying it shows no title still names the window; the chrome shows no title for it.
    func testAPageShowingNoTitleStillNamesTheWindow() throws {
        let runtime = runtime(node("window", .window, children: [
            node("stack", .navigationStack, children: [
                node("home", .page, [PageElementContract.title.token: .string("Home"), .showsTitle: .bool(false)]),
            ]),
        ])) { _ in }
        let root = try XCTUnwrap(runtime.tree.root)

        let chrome = WindowChrome(window: root, arrangement: root.first(id: .named("stack")))
        XCTAssertEqual(chrome.title, "Home", "the window's name")
        XCTAssertFalse(chrome.showsTitle)
        XCTAssertTrue(WindowChrome.pageValues.contains(.showsTitle), "the chrome follows it")
    }

    /// The title stands where the page naming the window says - at the bar's start - else where the platform stands
    /// it, and the chrome follows the page's word as it changes.
    func testTheTitleStandsWhereThePageNamingTheWindowSays() throws {
        func position(_ said: MemberValue?) throws -> TitlePosition {
            let runtime = runtime(node("window", .window, children: [
                node("stack", .navigationStack, children: [
                    node("home", .page, [PageElementContract.title.token: .string("Home")]
                        .merging(said.map { [.titlePosition: $0] } ?? [:]) { $1 }),
                ]),
            ])) { _ in }
            let root = try XCTUnwrap(runtime.tree.root)
            return WindowChrome(window: root, arrangement: root.first(id: .named("stack"))).titlePosition
        }
        XCTAssertEqual(try position(.enumeration(TitlePosition.start.rawValue)), .start)
        XCTAssertEqual(try position(nil), .automatic, "unsaid: the platform's own")
        XCTAssertTrue(WindowChrome.follows(.page, changed: [.titlePosition]), "the chrome follows it")
    }

    /// The window is named by the shown page's title, else by its session's; an empty title names nothing, and
    /// where neither names it the host's own name stands.
    func testTheWindowIsNamedByItsPageElseItsSession() throws {
        func name(page: String?, session: String?) throws -> String? {
            let runtime = runtime(node("window", .window, session.map { [WindowContract.title.token: .string($0)] } ?? [:],
                children: [node("stack", .navigationStack, children: [
                    node("home", .page, page.map { [PageElementContract.title.token: .string($0)] } ?? [:]),
                ])])) { _ in }
            let root = try XCTUnwrap(runtime.tree.root)
            let stack = try XCTUnwrap(root.first(id: .named("stack")))
            XCTAssertEqual(WindowChrome.title(of: stack.titledPage, in: root), WindowChrome(window: root, arrangement: stack).title,
                           "one rule for every bar naming the window")
            return WindowChrome(window: root, arrangement: stack).title
        }
        XCTAssertEqual(try name(page: "Home", session: nil), "Home", "a titled page")
        XCTAssertEqual(try name(page: nil, session: "Notes"), "Notes", "a session alone")
        XCTAssertEqual(try name(page: "Home", session: "Notes"), "Home", "both: the page")
        XCTAssertEqual(try name(page: "", session: "Notes"), "Notes", "an empty page title is none")
        XCTAssertNil(try name(page: "", session: ""), "neither: the host's own")
        XCTAssertNil(try name(page: nil, session: nil))
    }

    /// The chrome takes the visible path's actions, the overflow apart, the way back's words from the page beneath,
    /// the page's search and the stack's color.
    func testTheChromeIsComposedFromWhatTheWindowShows() throws {
        let runtime = runtime(node("window", .window, children: [
            node("stack", .navigationStack, [.barBackground: .string("stack")], children: [
                node("home", .page, [.backButtonTitle: .string("Home")]),
                node("detail", .page, [PageElementContract.title.token: .string("Detail")], children: [
                    toolbarGroup("items", [toolbarAction("first"), toolbarAction("next")]),
                    toolbarGroup("tucked", [toolbarAction("more")], at: .overflow),
                    toolbarGroup("tools", [node("search", .toolbarSearchField)]),
                ]),
            ]),
        ])) { _ in }
        let root = try XCTUnwrap(runtime.tree.root)

        let chrome = WindowChrome(window: root, arrangement: root.first(id: .named("stack")))
        XCTAssertEqual(chrome.title, "Detail")
        XCTAssertEqual(chrome.back?.title, "Home")
        XCTAssertEqual(chrome.actions.primary.map(\.id), [.named("first"), .named("next")])
        XCTAssertEqual(chrome.actions.overflowSections.map { $0.map(\.id) }, [[.named("more")]])
        XCTAssertEqual(chrome.search?.id, .named("search"))
        XCTAssertEqual(chrome.background, .string("stack"))
        XCTAssertNil(chrome.sidebarView)
        XCTAssertFalse(chrome.showsSidebarToggle)
    }

    /// A sidebar view the window shows stands under the chrome, and the chrome offers its sidebar's toggle unless the
    /// sidebar view says it offers none.
    func testASidebarViewOffersItsToggleUnlessItSaysNot() throws {
        for (said, offered) in [(nil, true), (.bool(true), true), (.bool(false), false)] as [(MemberValue?, Bool)] {
            let runtime = runtime(node("window", .window, children: [
                node("split", .sidebarView, said.map { [.showsSidebarToggle: $0] } ?? [:], children: [
                    node("sidebar", .page), node("detail", .page),
                ]),
            ])) { _ in }
            let root = try XCTUnwrap(runtime.tree.root)

            let chrome = WindowChrome(window: root, arrangement: root.first(id: .named("split")))
            XCTAssertEqual(chrome.sidebarView?.id, .named("split"), "\(said as Any)")
            XCTAssertEqual(chrome.showsSidebarToggle, offered, "\(said as Any)")
            XCTAssertEqual(chrome.sidebarView?.offersSidebarToggle, offered, "a host drawing its own bars asks it alike")
        }
    }

    /// A toolbar group of `items`, at `side`, in `order`.
    private func toolbarGroup(
        _ id: String, _ items: [HostPatch], at position: ToolbarPosition = .end, order: Double = 0,
        pane: SidebarViewPane? = nil, hidesWithSidebar: Bool = false, bar: ToolbarEdge = .top
    ) -> HostPatch {
        var properties: [PropertyKey: MemberValue] = [.position: .enumeration(position.rawValue), ToolbarGroupContract.order.token: .number(order)]
        if let pane { properties[.pane] = .enumeration(pane.rawValue) }
        if bar != .top { properties[.barEdge] = .enumeration(bar.rawValue) }
        if hidesWithSidebar { properties[.hidesWithSidebar] = .bool(true) }
        return node(id, .toolbarGroup, properties, children: items)
    }

    /// An action captioned `text`, where one is said.
    private func toolbarAction(_ id: String, _ text: String? = nil) -> HostPatch {
        node(id, .toolbarButton, text.map { [.text: .string($0)] } ?? [:])
    }

    /// A window's sidebar view declaring `outer` around a stack whose top page's content declares `inner`.
    private func pathWindow(outer: [HostPatch], inner: [HostPatch]) -> HostPatch {
        node("window", .window, children: [
            node("split", .sidebarView, children: [
                node("menu", .page),
                node("stack", .navigationStack, children: [
                    node("home", .page),
                    node("detail", .page, children: [node("content", .stack, children: [node("words", .text)] + inner)]),
                ]),
            ] + outer),
        ])
    }

    /// A window's sidebar view whose detail is a stack, its top page's content declaring `outer` and a view deeper in
    /// it `inner`, its sidebar's page `sidebar`; `split` declared on the sidebar view, and `stacked` on the stack, as
    /// no core sends but a host bears; the sidebar shown or not.
    private func pageWindow(
        outer: [HostPatch] = [], inner: [HostPatch] = [], sidebar: [HostPatch] = [], split: [HostPatch] = [],
        stacked: [HostPatch] = [], sidebarShown: Bool = true
    ) -> HostPatch {
        node("window", .window, children: [
            node("split", .sidebarView, [.showsSidebar: .bool(sidebarShown)], children: [
                node("menu", .page, children: [node("menu.content", .stack, children: sidebar)]),
                node("stack", .navigationStack, children: [
                    node("home", .page),
                    node("detail", .page, children: [
                        node("content", .stack, children: [node("deeper", .stack, children: [node("words", .text)] + inner)]
                            + outer),
                    ]),
                ] + stacked),
            ] + split),
        ])
    }

    /// The ids of what the page `id` shows: each group at the start, "|", at the end, "|", the overflow's sections.
    private func bar(_ id: String, in runtime: HostRuntime) -> String {
        guard let actions = runtime.tree.root?.first(id: .named(id))?.chromeActions else { return "none" }
        return said(actions)
    }

    /// The ids of `actions`: each group at the start, "|", at the end, "|", the overflow's sections - room among them
    /// "~".
    private func said(_ actions: ChromeActions) -> String {
        let group = { (items: [MountedElement]) in "[" + items.map { Self.said($0.id) }.joined(separator: " ") + "]" }
        let parts = { (parts: [BarPart]) in
            parts.map { part -> String in
                switch part {
                case .group(let items): return group(items)
                case .space: return "~"
                case .search(let field): return "<\(Self.said(field.id))>"
                }
            }.joined(separator: " ")
        }
        return parts(actions.start) + "|" + parts(actions.end) + "|"
            + actions.overflowSections.map(group).joined(separator: " ")
    }

    /// An id as a test wrote it.
    private static func said(_ id: ElementID) -> String {
        if case .named(let words) = id { return words }
        return "?"
    }

    /// Each declaration is a group; the page's views further in stand nearer the title and those further out keep
    /// their place at the edge - last at the trailing edge, first at the leading - and a group's order moves it.
    func testAPagesActionsStandInGroups() throws {
        let runtime = runtime(pageWindow(
            outer: [
                toolbarGroup("shared", [toolbarAction("inspector"), toolbarAction("home")]),
                toolbarGroup("start", [toolbarAction("compose")], at: .start),
            ],
            inner: [
                toolbarGroup("page", [toolbarAction("save"), toolbarAction("add")]),
                toolbarGroup("later", [toolbarAction("share")], order: 1),
                toolbarGroup("near", [toolbarAction("filter")], at: .start),
            ])) { _ in }

        XCTAssertEqual(bar("detail", in: runtime), "[compose] [filter]|[save add] [inspector home] [share]|")
        let page = try XCTUnwrap(runtime.tree.root?.first(id: .named("detail")))
        XCTAssertEqual(page.chromeActions.primary.map(\.id), [
            .named("save"), .named("add"), .named("inspector"), .named("home"), .named("share"),
        ])
    }

    /// A group declared for the bar at the page's foot stands there, by the top bar's rules, and not on the top bar;
    /// its stack's stand further out there too.
    func testABottomToolbarsGroupsStandAtThePagesFoot() throws {
        let runtime = runtime(pageWindow(
            outer: [toolbarGroup("status", [toolbarAction("count")], bar: .bottom)],
            inner: [
                toolbarGroup("page", [toolbarAction("save")]),
                toolbarGroup("foot", [toolbarAction("clear")], at: .start, bar: .bottom),
            ],
            stacked: [toolbarGroup("stacked", [toolbarAction("refresh")], bar: .bottom)])) { _ in }
        let page = try XCTUnwrap(runtime.tree.root?.first(id: .named("detail")))

        XCTAssertEqual(bar("detail", in: runtime), "|[save]|", "the top bar keeps its own")
        XCTAssertEqual(said(page.chromeBottomActions), "[clear]|[count] [refresh]|", "the foot's, by the same rules")
    }

    /// What is written on a list that is a page's content stands on the page's bars, coming later too; what its rows hold
    /// belongs to no page.
    func testWhatIsWrittenOnAListStandsOnItsPagesBars() throws {
        let window = { (barred: Bool) in
            self.node("window", .window, children: [self.node("detail", .page, children: [
                self.node("rows", .itemsView, children: [
                    self.node("row", .stack, children: [self.toolbarGroup("in a row", [self.toolbarAction("lost")])]),
                ] + (barred ? [
                    self.toolbarGroup("own", [self.toolbarAction("add")]),
                    self.toolbarGroup("foot", [self.toolbarAction("clear")], bar: .bottom),
                    self.menuBar("menus", [self.menu("file", "File", [self.menuItem("new", "New")])]),
                ] : [])),
            ])])
        }
        let runtime = runtime(window(false)) { _ in }
        let page = try XCTUnwrap(runtime.tree.root?.first(id: .named("detail")))
        XCTAssertEqual(bar("detail", in: runtime), "||")
        runtime.tree.apply(window(true), complete: true)
        XCTAssertEqual(bar("detail", in: runtime), "|[add]|")
        XCTAssertEqual(said(page.chromeBottomActions), "|[clear]|")
        XCTAssertEqual(said(page.chromeMenus.menus), "File[New]")
    }

    /// Words stand on a bar among its actions, by the same rules; behind the overflow they are an entry nobody
    /// chooses.
    func testABarsWordsStandAmongItsActions() throws {
        let runtime = runtime(pageWindow(inner: [
            toolbarGroup("status", [node("count", .toolbarLabel, [.text: .string("3 items")]), toolbarAction("save")]),
            toolbarGroup("more", [node("saved", .toolbarLabel, [.text: .string("Saved")])], at: .overflow),
        ])) { _ in }
        let page = try XCTUnwrap(runtime.tree.root?.first(id: .named("detail")))

        XCTAssertEqual(bar("detail", in: runtime), "|[count save]|[saved]")
        let entry = MenuEntry.entry(of: try XCTUnwrap(page.chromeActions.overflowSections.first?.first))
        XCTAssertEqual(entry.title, "Saved")
        XCTAssertFalse(entry.isEnabled, "words are chosen by nobody")
    }

    /// A page's search stands on its bar apart from the bar's actions: the nearest declarer's, a second one declared
    /// for the same bar left out, which is said.
    func testAPagesSearchStandsApartFromItsActions() throws {
        let runtime = runtime(pageWindow(
            outer: [toolbarGroup("shared", [node("stacks", .toolbarSearchField)])],
            inner: [toolbarGroup("page", [toolbarAction("save")]), toolbarGroup("find", [node("search", .toolbarSearchField)])]
        )) { _ in }
        let page = try XCTUnwrap(runtime.tree.root?.first(id: .named("detail")))

        XCTAssertEqual(bar("detail", in: runtime), "|[save]|", "no action of the bar's")
        XCTAssertEqual(page.chromeActions.search?.id, .named("search"), "the page's own")
        XCTAssertTrue(hasComplained(ChromeActions.secondSearchWords), "the other said to be left out")
    }

    /// A search at a page's foot stands among the foot's parts where it was written: the bar is its host layer's to lay
    /// out. Behind the overflow, which holds no field, it stands at the bar's end; alone, it is a bar.
    func testAFootsSearchStandsAmongItsParts() throws {
        let foot = { (id: String, held: HostPatch, position: ToolbarPosition) in
            self.toolbarGroup(id, [held], at: position, bar: .bottom)
        }
        let search = node("search", .toolbarSearchField)
        let shown = { (groups: [HostPatch]) throws -> ChromeActions in
            let runtime = self.runtime(self.pageWindow(inner: groups)) { _ in }
            return try XCTUnwrap(runtime.tree.root?.first(id: .named("detail"))).chromeBottomActions
        }
        let among = try shown([
            foot("a", toolbarAction("add"), .end), foot("s", search, .end), foot("b", toolbarAction("sort"), .end),
        ])
        XCTAssertEqual(said(among), "|[add] <search> [sort]|")
        XCTAssertEqual(among.search?.id, .named("search"))
        XCTAssertEqual(among.groupsBeforeSearch, 1)

        XCTAssertEqual(said(try shown([foot("s", search, .overflow)])), "|<search>|", "no menu holds a field")
        XCTAssertTrue(try shown([foot("s", search, .start)]).isEmpty, "no action")
        XCTAssertFalse(try shown([foot("s", search, .start)]).holdsNothing, "but a bar")
    }

    /// A page holds one search on its bars: beside the top bar's the foot's is left out, which is said.
    func testAPageHoldsOneSearchOnItsBars() throws {
        let foot = toolbarGroup("foot", [node("below", .toolbarSearchField)], bar: .bottom)
        let runtime = runtime(pageWindow(inner: [toolbarGroup("top", [node("above", .toolbarSearchField)]), foot])) { _ in }
        let page = try XCTUnwrap(runtime.tree.root?.first(id: .named("detail")))

        XCTAssertEqual(page.chromeActions.search?.id, .named("above"))
        XCTAssertTrue(page.chromeBottomActions.holdsNothing)
        XCTAssertTrue(hasComplained(ChromeActions.bothBarsSearchWords))
    }

    /// Room written on a bar stands where it was written among the groups of its run, however many declarations the
    /// run is composed of, a group of its own.
    func testABarsRoomStandsWhereItWasWrittenInItsRun() throws {
        let room = { (id: String) in self.toolbarGroup(id, [self.node(id + ".room", .toolbarSpacer)]) }
        let composed = runtime(pageWindow(
            outer: [toolbarGroup("shared", [toolbarAction("home")])],
            inner: [toolbarGroup("page", [toolbarAction("save")]), room("room"), toolbarGroup("tail", [toolbarAction("share")])]
        )) { _ in }

        XCTAssertEqual(bar("detail", in: composed), "|[save] ~ [share] [home]|")
    }

    /// Where the bar keeps only its first groups, the room among them stands with them.
    func testRoomBetweenTheKeptGroupsStandsWithThem() throws {
        let runtime = runtime(pageWindow(inner: [
            toolbarGroup("first", [toolbarAction("save")]),
            toolbarGroup("room", [node("room.part", .toolbarSpacer)]),
            toolbarGroup("second", [toolbarAction("share")]),
        ])) { _ in }
        let page = try XCTUnwrap(runtime.tree.root?.first(id: .named("detail")))
        let parts = page.chromeActions.end

        XCTAssertEqual(BarPart.standing(parts, groups: 1).count, 1, "the first group: room after it stands nowhere")
        XCTAssertEqual(BarPart.standing(parts, groups: 2).count, 3, "both, the room between")
        XCTAssertEqual(BarPart.left(parts, groups: 1).map { $0.map(\.id) }, [[.named("share")]])
    }

    /// A bar keeping its first groups keeps the room among them; room never leaves for More, and room after the last
    /// group kept stands nowhere.
    func testRoomNeverLeavesForMore() {
        let parts = ["room", "a", "room", "b", "room", "c", "room"]
        let fit = { (count: Int) in BarPart.fitting(parts, groups: count) { $0 != "room" } }

        XCTAssertEqual(fit(3).kept, ["room", "a", "room", "b", "room", "c"])
        XCTAssertEqual(fit(3).left, [])
        XCTAssertEqual(fit(1).kept, ["room", "a"])
        XCTAssertEqual(fit(1).left, ["b", "c"], "the groups alone leave")
        XCTAssertEqual(fit(0).kept, [])
    }

    /// A bar's free room goes to each edge holding flexible room - alike where both do - and stands between the
    /// edges where neither does: fixed room takes none.
    func testTheFreeRoomGoesToAnEdgeHoldingFlexibleRoom() {
        let room = { (part: String) in part == "~" }
        XCTAssertEqual(BarFreeRoom(start: ["words"], end: ["clear", "~", "save"], isFlexibleRoom: room),
                       BarFreeRoom(start: false, end: true), "the end's room takes it: Clear stands by the words")
        XCTAssertEqual(BarFreeRoom(start: ["~", "a"], end: ["b", "~"], isFlexibleRoom: room), BarFreeRoom(start: true, end: true))
        XCTAssertTrue(BarFreeRoom(start: ["a"], end: ["~12", "b"], isFlexibleRoom: room).betweenEdges, "fixed room takes none")
        XCTAssertTrue(BarFreeRoom(start: [String](), end: ["b"], isFlexibleRoom: room).betweenEdges)
    }

    /// A STRIP'S TWO RUNS STAND BY THE READING: the start run at the reading's start, the end run at its end - read
    /// right to left the two change sides - each widened by the free room it takes, the start bounded by what the end
    /// leaves.
    func testAStripsRunsStandByTheReading() {
        let neither = BarFreeRoom(start: false, end: false)
        let left = neither.places(start: 60, end: 40, width: 400, inset: 8, direction: .leftToRight)
        XCTAssertEqual(left.start.x, 8)
        XCTAssertEqual(left.start.width, 60)
        XCTAssertEqual(left.end.x, 352)
        XCTAssertEqual(left.end.width, 40)

        let right = neither.places(start: 60, end: 40, width: 400, inset: 8, direction: .rightToLeft)
        XCTAssertEqual(right.start.x, 332, "the start run at the right")
        XCTAssertEqual(right.start.width, 60)
        XCTAssertEqual(right.end.x, 8, "the end run at the left")

        let both = BarFreeRoom(start: true, end: true).places(start: 60, end: 40, width: 400, inset: 8, direction: .rightToLeft)
        XCTAssertEqual(both.start.width, 60 + 138, "half of the free room: 400 - 24 - 40 - 60 = 276")
        XCTAssertEqual(both.end.width, 40 + 138)
        XCTAssertEqual(both.start.x, 400 - 8 - 198)
        XCTAssertEqual(both.end.x, 8)

        let short = neither.places(start: 500, end: 40, width: 400, inset: 8, direction: .leftToRight)
        XCTAssertEqual(short.start.width, 336, "bounded by the room the end run leaves")
    }

    /// A bar holding room alone holds nothing: no action stands on it, so neither does its room.
    func testABarOfRoomAloneHoldsNothing() throws {
        let runtime = runtime(pageWindow(inner: [toolbarGroup("room", [node("room.part", .toolbarSpacer)])])) { _ in }
        XCTAssertEqual(bar("detail", in: runtime), "||")
    }

    /// A bar keeping no room among its items says once that room written on it was left out, and stands its groups.
    func testABarKeepingNoRoomSaysItLeftRoomOut() throws {
        let runtime = runtime(pageWindow(inner: [
            toolbarGroup("first", [toolbarAction("save")]),
            toolbarGroup("room", [node("room.part", .toolbarSpacer)]),
            toolbarGroup("second", [toolbarAction("share")]),
        ])) { _ in }
        let page = try XCTUnwrap(runtime.tree.root?.first(id: .named("detail")))

        let groups = BarPart.groups(of: page.chromeActions.end, leavingRoomOn: "A test's bar")
        XCTAssertEqual(groups.map { $0.map(\.id) }, [[.named("save")], [.named("share")]])
        XCTAssertTrue(hasComplained(BarPart.roomLeftOutWords(on: "A test's bar")))
    }

    /// The groups behind the overflow are its sections, in reading order, the outer first.
    func testTheOverflowsGroupsAreItsSections() throws {
        let runtime = runtime(pageWindow(
            outer: [toolbarGroup("outer", [toolbarAction("export")], at: .overflow)],
            inner: [toolbarGroup("inner", [toolbarAction("clear"), toolbarAction("reset")], at: .overflow)])) { _ in }

        XCTAssertEqual(bar("detail", in: runtime), "||[export] [clear reset]")
    }

    /// A page's own actions stand nearest the title, its stack's for every page it shows further out, and a split
    /// view's in their pane - by default the detail's - at the edge.
    func testEachPageShowsItsOwnItsStacksAndItsSidebarViewsPane() throws {
        let runtime = runtime(pageWindow(
            outer: [toolbarGroup("page", [toolbarAction("more")])],
            sidebar: [toolbarGroup("menu.group", [toolbarAction("folder")])],
            split: [
                toolbarGroup("toSidebar", [toolbarAction("add")], pane: .sidebar),
                toolbarGroup("toDetail", [toolbarAction("inspector")]),
            ],
            stacked: [toolbarGroup("stacked", [toolbarAction("shared")])])) { _ in }

        XCTAssertEqual(bar("detail", in: runtime), "|[more] [shared] [inspector]|",
                       "the detail's own, its stack's, then its pane's")
        XCTAssertEqual(bar("menu", in: runtime), "|[folder] [add]|", "the sidebar's own, then its pane's")
        XCTAssertEqual(bar("home", in: runtime), "|[shared] [inspector]|", "a page under the top: its stack's and its pane's")
    }

    /// A page's group naming the other pane stands there, beside that pane's own.
    func testAPagesGroupNamingTheOtherPaneStandsThere() throws {
        let runtime = runtime(pageWindow(
            outer: [toolbarGroup("pinned", [toolbarAction("pin")], pane: .sidebar)],
            sidebar: [toolbarGroup("menu.group", [toolbarAction("folder")])])) { _ in }

        XCTAssertEqual(bar("menu", in: runtime), "|[folder] [pin]|")
        XCTAssertEqual(bar("detail", in: runtime), "||")
    }

    /// While the sidebar is not shown its pane's groups stand at the start of the detail's, the overflow's in its
    /// overflow, or hide with it where they say so.
    func testTheSidebarsGroupsMoveToTheDetailOrHideWithIt() throws {
        let window = { (shown: Bool) in
            self.pageWindow(
                outer: [self.toolbarGroup("page", [self.toolbarAction("more")])],
                split: [
                    self.toolbarGroup("toggle", [self.toolbarAction("add")], pane: .sidebar),
                    self.toolbarGroup("tucked", [self.toolbarAction("sort")], at: .overflow, pane: .sidebar),
                    self.toolbarGroup("hiding", [self.toolbarAction("filter")], pane: .sidebar, hidesWithSidebar: true),
                ],
                sidebarShown: shown)
        }
        let runtime = runtime(window(true)) { _ in }
        XCTAssertEqual(bar("detail", in: runtime), "|[more]|")
        XCTAssertEqual(bar("menu", in: runtime), "|[add] [filter]|[sort]")

        runtime.tree.apply(window(false), complete: false)
        XCTAssertEqual(bar("detail", in: runtime), "[add]|[more]|[sort]", "moved, the hiding one gone")
    }

    /// An action whose pane changes stands in the other pane, the same element.
    func testAnActionWhosePaneChangesStandsInTheOther() throws {
        let window = { (pane: SidebarViewPane) in
            self.pageWindow(split: [self.toolbarGroup("pin.group", [self.toolbarAction("pin")], pane: pane)])
        }
        let runtime = runtime(window(.sidebar)) { _ in }
        let pin = try XCTUnwrap(runtime.tree.root?.first(id: .named("pin")))
        XCTAssertEqual(bar("menu", in: runtime), "|[pin]|")
        XCTAssertEqual(bar("detail", in: runtime), "||")

        runtime.tree.apply(window(.detail), complete: false)
        XCTAssertEqual(bar("menu", in: runtime), "||")
        XCTAssertEqual(bar("detail", in: runtime), "|[pin]|")
        XCTAssertTrue(runtime.tree.root?.first(id: .named("pin")) === pin, "one element moving")
    }

    /// A window's one chrome shows both panes of its sidebar view's bar: the sidebar's from the sidebar's page while the
    /// sidebar shows, the detail's from the visible page - and, the sidebar hidden, the sidebar's pane in the detail's.
    func testAWindowsChromeShowsBothPanesOfItsSidebarViewsBar() throws {
        let window = { (shown: Bool) in
            self.pageWindow(
                outer: [self.toolbarGroup("page", [self.toolbarAction("more")])],
                sidebar: [self.toolbarGroup("menu.group", [self.toolbarAction("folder")])],
                split: [self.toolbarGroup("toggle", [self.toolbarAction("add")], pane: .sidebar)],
                sidebarShown: shown)
        }
        let runtime = runtime(window(true)) { _ in }
        let chrome = {
            WindowChrome(window: try XCTUnwrap(runtime.tree.root), arrangement: runtime.tree.root?.first(id: .named("split")))
        }
        XCTAssertEqual(said(try chrome().sidebarActions), "|[folder] [add]|")
        XCTAssertEqual(said(try chrome().actions), "|[more]|")

        runtime.tree.apply(window(false), complete: false)
        XCTAssertEqual(said(try chrome().sidebarActions), "||")
        XCTAssertEqual(said(try chrome().actions), "[add] [folder]|[more]|", "the outer at the start's edge")
    }

    /// A window's one bar holds one search: the detail's, else the sidebar's part's; the sidebar's beside the detail's is
    /// left out, which is said.
    func testAWindowsBarHoldsTheDetailsSearchElseTheSidebars() throws {
        let window = { (detail: Bool) in
            self.pageWindow(
                outer: detail ? [self.toolbarGroup("find", [self.node("detail.search", .toolbarSearchField)])] : [],
                sidebar: [self.toolbarGroup("menu.find", [self.node("sidebar.search", .toolbarSearchField)])],
                sidebarShown: true)
        }
        let runtime = runtime(window(false)) { _ in }
        let chrome = {
            WindowChrome(window: try XCTUnwrap(runtime.tree.root), arrangement: runtime.tree.root?.first(id: .named("split")))
        }
        XCTAssertEqual(try chrome().search?.id, .named("sidebar.search"), "the sidebar's, the detail holding none")

        runtime.tree.apply(window(true), complete: false)
        XCTAssertEqual(try chrome().search?.id, .named("detail.search"), "the detail's")
        XCTAssertTrue(hasComplained(ChromeActions.secondSearchWords), "the sidebar's left out, said")
    }

    /// A page hiding its bar shows no actions; the page of a stack in a sheet shows its own, and the page it stands over its
    /// own.
    func testAHiddenBarAndASheetShowTheirOwn() throws {
        let runtime = runtime(node("window", .window, children: [
            node("stack", .navigationStack, children: [
                node("home", .page, children: [
                    presenting(node("inner", .navigationStack, children: [
                        node("sheet", .page, children: [toolbarGroup("mine", [toolbarAction("done")])]),
                    ])),
                    toolbarGroup("home.group", [toolbarAction("inspector")]),
                ]),
            ]),
        ])) { _ in }

        XCTAssertEqual(bar("sheet", in: runtime), "|[done]|")
        XCTAssertEqual(bar("home", in: runtime), "|[inspector]|")

        let bare = self.runtime(node("page", .page, [.showsNavigationBar: .bool(false)], children: [
            toolbarGroup("mine", [toolbarAction("done")]),
        ])) { _ in }
        XCTAssertTrue(try XCTUnwrap(bare.tree.root).chromeActions.primary.isEmpty)
    }

    /// A stack over `pages`, each page's content declaring its own group.
    private func stackWindow(pages: [(id: String, group: [HostPatch])]) -> HostPatch {
        node("window", .window, children: [
            node("stack", .navigationStack, children: pages.map { page in
                node(page.id, .page, children: [
                    node("\(page.id).content", .stack, children: page.group.isEmpty ? [] : [
                        toolbarGroup("\(page.id).group", page.group),
                    ]),
                ])
            }),
        ])
    }

    /// A page pushed onto a stack shows its own actions and none of the page under it; taken away, it takes them
    /// with it, and the page under it shows its own again.
    func testAPushedPagesActionsComeAndGoWithIt() throws {
        let runtime = runtime(stackWindow(pages: [("first", [toolbarAction("add")])])) { _ in }
        let root = try XCTUnwrap(runtime.tree.root)
        let top = { WindowChrome(window: root, arrangement: root.first(id: .named("stack"))).actions.primary.map(\.id) }
        XCTAssertEqual(top(), [.named("add")])

        runtime.tree.apply(stackWindow(pages: [
            ("first", [toolbarAction("add")]), ("second", [toolbarAction("share")]),
        ]), complete: false)
        XCTAssertEqual(top(), [.named("share")], "the pushed page's own alone")

        runtime.tree.apply(stackWindow(pages: [("first", [toolbarAction("add")])]), complete: false)
        XCTAssertEqual(top(), [.named("add")], "as it was before the push")
        XCTAssertNil(root.first(id: .named("share")), "the popped page's action left the tree")
    }

    /// An action changed, added or removed and a group taken away are composed again from what stands.
    func testAChangedAddedOrRemovedActionIsComposedAgain() throws {
        let runtime = runtime(stackWindow(pages: [("page", [toolbarAction("add", "Add")])])) { _ in }
        let page = try XCTUnwrap(runtime.tree.root?.first(id: .named("page")))
        let words = { page.chromeActions.primary.map { $0.value(.text)?.string ?? "" } }
        XCTAssertEqual(words(), ["Add"])

        runtime.tree.apply(stackWindow(pages: [
            ("page", [toolbarAction("add", "Plus"), toolbarAction("share", "Share")]),
        ]), complete: false)
        XCTAssertEqual(words(), ["Plus", "Share"], "one added, one renamed")

        runtime.tree.apply(stackWindow(pages: [("page", [toolbarAction("share", "Share")])]), complete: false)
        XCTAssertEqual(words(), ["Share"], "one removed")

        runtime.tree.apply(stackWindow(pages: [("page", [])]), complete: false)
        XCTAssertEqual(words(), [], "the group taken away")
    }

    /// A sparse patch naming an arrangement's slot reaches it where it stands, apart from the pages.
    func testASparsePatchReachesAnArrangementsSlot() throws {
        let runtime = runtime(node("window", .window, children: [
            node("stack", .navigationStack, children: [
                node("page", .page),
                toolbarGroup("tools", [toolbarAction("action", "Home")]),
            ]),
        ])) { _ in }
        let root = try XCTUnwrap(runtime.tree.root)

        var window = HostPatch(id: .named("window"), type: .window)
        var stack = HostPatch(id: .named("stack"), type: .navigationStack)
        var group = HostPatch(id: .named("tools"), type: .toolbarGroup)
        var action = HostPatch(id: .named("action"), type: .toolbarButton)
        action.properties = [.text: .string("Start")]
        group.children = .changed([action])
        stack.children = .changed([group])
        window.children = .changed([stack])
        runtime.tree.apply(window, complete: false)

        let page = try XCTUnwrap(root.first(id: .named("page")))
        XCTAssertEqual(page.chromeActions.primary.first?.value(.text)?.string, "Start")
        XCTAssertEqual(try XCTUnwrap(root.first(id: .named("stack"))).children.map(\.id), [.named("page")])
    }

    /// Tabs: the selected tab's page shows its own actions, and selecting another tab composes the chrome from it.
    func testTheSelectedTabsActionsAreItsOwn() throws {
        let tabs = { (selected: Double) in
            self.node("window", .window, children: [
                self.node("tabs", .tabView, [.selectedTab: .number(selected)], children: [
                    self.node("one", .page, children: [self.toolbarGroup("one.group", [self.toolbarAction("first")])]),
                    self.node("two", .page, children: [self.toolbarGroup("two.group", [self.toolbarAction("second")])]),
                ]),
            ])
        }
        let runtime = runtime(tabs(0)) { _ in }
        let root = try XCTUnwrap(runtime.tree.root)
        let shown = { WindowChrome(window: root, arrangement: root.first(id: .named("tabs"))).actions.primary.map(\.id) }
        XCTAssertEqual(shown(), [.named("first")])

        runtime.tree.apply(tabs(1), complete: false)
        XCTAssertEqual(shown(), [.named("second")])
    }

    /// A sidebar view's sidebar stands on its flyout's material over the detail and on its own beside it; one it does
    /// not say is empty - the platform's own.
    func testASidebarStandsOnTheMaterialOfItsPlace() throws {
        let flyout = Material.color(Color(hex: 0x512BD4)).memberValue
        let runtime = runtime(node("window", .window, children: [
            node("split", .sidebarView, [.sidebarOverlayBackground: flyout], children: [node("menu", .page), node("home", .page)]),
        ])) { _ in }
        let split = try XCTUnwrap(runtime.tree.root?.first(id: .named("split")))

        XCTAssertEqual(split.sidebarMaterial(over: true).paint, flyout)
        XCTAssertTrue(split.sidebarMaterial(over: false).isEmpty, "beside the detail, the platform's own")
    }

    /// A page that says no background stands on the nearest its arrangements declare for their pages - on past a
    /// sheet to the view presenting it - its own winning; a sidebar's page stands on its sidebar's material, and an
    /// arrangement draws none of its own.
    func testAPageStandsOnItsArrangementsBackground() throws {
        let runtime = runtime(node("window", .window, children: [
            node("split", .sidebarView, [.background: .string("split")], children: [
                node("menu", .page),
                node("stack", .navigationStack, [.background: .string("stack")], children: [
                    node("plain", .page, children: [presenting(node("sheet", .page))]),
                    node("own", .page, [.background: .string("own")]),
                ]),
            ]),
        ])) { _ in }
        let root = try XCTUnwrap(runtime.tree.root)
        let page = { (id: String) in try XCTUnwrap(root.first(id: .named(id))) }

        XCTAssertEqual(try page("plain").pageBackground, .string("stack"), "the nearest arrangement's")
        XCTAssertEqual(try page("own").pageBackground, .string("own"), "its own first")
        XCTAssertEqual(try page("sheet").pageBackground, .string("stack"), "past the sheet")
        XCTAssertNil(try page("menu").pageBackground, "a sidebar's page stands on its sidebar's material")
        XCTAssertNil(try page("stack").drawnBackground, "an arrangement's background is its pages'")
        XCTAssertEqual(try page("plain").drawnBackground, .string("stack"))
    }

    /// A surface laid over the page - a sheet, the sidebar over the detail - that the application says nothing of
    /// stands on its window's background, laid over the platform's own surface; a window saying none leaves that
    /// surface alone. Beside the detail the sidebar stays the platform's, and a flyout's own material wins.
    func testASurfaceOverThePageStandsOnTheWindowsBackground() throws {
        let violet = Material.color(Color(hex: 0x2A2154)).memberValue
        let flyout = Material.color(Color(hex: 0x251E4C)).memberValue
        func window(_ background: MemberValue?, flyout: MemberValue? = nil) -> HostPatch {
            node("window", .window, [.background: background ?? .nothing], children: [
                node("split", .sidebarView, [.sidebarOverlayBackground: flyout ?? .nothing], children: [
                    node("menu", .page),
                    node("home", .page, children: [node("presenting", .sheet, children: [node("sheet", .page)])]),
                ]),
            ])
        }
        let runtime = runtime(window(violet)) { _ in }
        func element(_ id: String) throws -> MountedElement {
            try XCTUnwrap(runtime.tree.root?.first(id: .named(id)))
        }

        XCTAssertEqual(try element("sheet").overlaidGround.paint, violet, "a sheet's page")
        XCTAssertEqual(try element("split").sidebarMaterial(over: true).paint, violet, "the sidebar over the detail")
        XCTAssertTrue(try element("split").sidebarMaterial(over: false).isEmpty, "beside it, the platform's own")
        XCTAssertFalse(try element("split").paintsSidebar, "still the platform's sidebar")

        runtime.tree.apply(window(violet, flyout: flyout), complete: false)
        XCTAssertEqual(try element("split").sidebarMaterial(over: true).paint, flyout, "its own material wins")

        runtime.tree.apply(window(nil), complete: false)
        XCTAssertTrue(try element("sheet").overlaidGround.isEmpty, "the platform's own sheet")
        XCTAssertTrue(try element("split").sidebarMaterial(over: true).isEmpty, "the platform's own drawer")
    }

    /// A sidebar view saying a material for its sidebar, in either place, gives the sidebar to the application to
    /// paint; one saying none leaves it the platform's.
    func testASidebarWithAMaterialOfItsOwnIsTheApplicationsToPaint() throws {
        let beside = Material.color(Color(hex: 0x251E4C)).memberValue
        let runtime = runtime(node("window", .window, children: [
            node("painted", .sidebarView, [.sidebarBackground: beside], children: [node("a", .page), node("b", .page)]),
            node("own", .sidebarView, children: [node("c", .page), node("d", .page)]),
        ])) { _ in }

        XCTAssertTrue(try XCTUnwrap(runtime.tree.root?.first(id: .named("painted"))).paintsSidebar)
        XCTAssertFalse(try XCTUnwrap(runtime.tree.root?.first(id: .named("own"))).paintsSidebar)
    }

    /// The bar's look a path declares is its nearest arrangement's, one value at a time: a stack further in paints
    /// its own bar. A sidebar wears its own sidebar view's bar and nothing from around it; a sheet wears the look of the
    /// bar over the view presenting it, and its own stack's over that.
    func testTheBarAPathDeclaresIsItsNearest() throws {
        let runtime = runtime(node("window", .window, children: [
            node("outer", .navigationStack, [
                .barBackground: .string("window"), .barItemLook: BarItemLook.rounded.memberValue,
                .bottomBarItemLook: BarItemLook.glass.memberValue, .bottomBarGroupSpacing: .number(14),
            ], children: [
                node("split", .sidebarView, [.barForegroundColor: .string("split")], children: [
                    node("menu", .page),
                    node("stack", .navigationStack, [.barBackground: .string("stack")], children: [
                        node("detail", .page, [PageElementContract.title.token: .string("Detail")], children: [
                            presenting(node("sheet", .page)),
                        ]),
                    ]),
                ]),
            ]),
        ])) { _ in }
        let root = try XCTUnwrap(runtime.tree.root)
        let chrome = WindowChrome(window: root, arrangement: root.first(id: .named("outer")))

        XCTAssertEqual(chrome.title, "Detail", "the page still names the window")
        XCTAssertEqual(chrome.background, .string("stack"))
        XCTAssertEqual(chrome.foreground, .string("split"))
        XCTAssertEqual(chrome.barItemLook, .rounded, "the buttons' look is the window's page's")

        let menu = try XCTUnwrap(root.first(id: .named("menu")))
        XCTAssertEqual(menu.barColors.foreground, .string("split"), "the sidebar wears its sidebar view's bar")
        XCTAssertNil(menu.barColors.background, "and nothing from around the sidebar view")
        XCTAssertEqual(menu.barItemLook, .automatic, "nor the buttons' look")

        let sheet = try XCTUnwrap(root.first(id: .named("sheet")))
        XCTAssertEqual(sheet.barColors.background, .string("stack"), "a sheet wears the presenting view's look")
        XCTAssertEqual(sheet.barColors.foreground, .string("split"))
        XCTAssertEqual(sheet.barItemLook, .rounded, "its buttons' look too")

        // The bar at a page's foot finds its own by the same path, apart from the top's.
        let detail = try XCTUnwrap(root.first(id: .named("detail")))
        XCTAssertEqual([detail.bottomBarItemLook, sheet.bottomBarItemLook, menu.bottomBarItemLook], [.glass, .glass, .automatic])
        XCTAssertEqual([detail.bottomBarGroupSpacing, detail.barGroupSpacing], [14, nil])
    }

    /// A page says what its bar says of it, and nothing climbs: the chrome names the application over a sidebar view's
    /// sidebar by the sidebar's page - its title, else the application's name, and its picture. A window showing no
    /// sidebar view names no application.
    func testAPageSaysItsTitleArea() throws {
        let runtime = runtime(node("window", .window, children: [
            node("split", .sidebarView, children: [
                node("menu", .page, [.icon: .string("mark.png")]),
                node("stack", .navigationStack, children: [
                    node("detail", .page, [PageElementContract.title.token: .string("Detail")]),
                ]),
            ]),
        ])) { _ in }
        let root = try XCTUnwrap(runtime.tree.root)
        let chrome = WindowChrome(window: root, arrangement: root.first(id: .named("split")))

        XCTAssertEqual(chrome.title, "Detail")
        XCTAssertEqual(chrome.titleArea?.icon, HostPicture(.string("mark.png")), "the sidebar's page names the application")
        let menu = try XCTUnwrap(root.first(id: .named("menu")))
        XCTAssertEqual(
            menu.titleArea(applicationName: "Notes"),
            WindowChrome.TitleArea(title: "Notes", icon: HostPicture(.string("mark.png"))),
            "a sidebar's page that says no title names the application")

        let bare = self.runtime(node("window", .window, children: [
            node("page", .page, [PageElementContract.title.token: .string("Page")]),
        ])) { _ in }
        let bareRoot = try XCTUnwrap(bare.tree.root)
        let alone = WindowChrome(window: bareRoot, arrangement: bareRoot.first(id: .named("page")))
        XCTAssertNil(alone.titleArea, "no sidebar view, no application named")
    }

    /// Tabs pushed onto a stack keep the title of the page beneath them; tabs with nothing beneath name the window by
    /// the selected tab, and a stack in a tab by its top page.
    func testTabsPushedOntoAStackKeepTheTitleBeneathThem() throws {
        let runtime = runtime(node("window", .window, [WindowContract.title.token: .string("Window")], children: [
            node("stack", .navigationStack, children: [
                node("group", .page, [PageElementContract.title.token: .string("Items and Cards")]),
                node("tabs", .tabView, [.selectedTab: .number(1)], children: [
                    node("one", .page, [PageElementContract.title.token: .string("Example 1")]),
                    node("two", .page, [PageElementContract.title.token: .string("Example 2")]),
                ]),
            ]),
            node("alone", .tabView, children: [node("tab", .page, [PageElementContract.title.token: .string("Tab")])]),
            node("stacked", .tabView, children: [
                node("inner", .navigationStack, children: [node("top", .page, [PageElementContract.title.token: .string("Top")])]),
            ]),
        ])) { _ in }
        let root = try XCTUnwrap(runtime.tree.root)
        let title = { (id: String) in WindowChrome(window: root, arrangement: root.first(id: .named(id))).title }

        XCTAssertEqual(title("stack"), "Items and Cards", "the page the tabs were pushed onto")
        XCTAssertEqual(title("alone"), "Tab", "the selected tab, where nothing lies beneath")
        XCTAssertEqual(title("stacked"), "Top", "a stack in a tab names the window by its top page")
    }

    /// Tabs pushed onto a stack are its last place: a title of their own names the window, never what the tabs show.
    /// A window's own tabs name it by the selected tab, and a stack in the selected tab by its top page, titled or not.
    func testTabsWithATitleNameTheWindowByItOnAStack() throws {
        let runtime = runtime(node("window", .window, [WindowContract.title.token: .string("Window")], children: [
            node("stack", .navigationStack, children: [
                node("group", .page, [PageElementContract.title.token: .string("Items and Cards")]),
                node("tabs", .tabView, [PageElementContract.title.token: .string("ItemsView")], children: [
                    node("one", .page, [PageElementContract.title.token: .string("Example 1")]),
                ]),
            ]),
            node("alone", .tabView, [PageElementContract.title.token: .string("Tabs")], children: [
                node("tab", .page, [PageElementContract.title.token: .string("Tab")]),
            ]),
            node("stacked", .tabView, [PageElementContract.title.token: .string("Tabs")], children: [
                node("inner", .navigationStack, children: [node("top", .page, [PageElementContract.title.token: .string("Top")])]),
            ]),
        ])) { _ in }
        let root = try XCTUnwrap(runtime.tree.root)
        let title = { (id: String) in WindowChrome(window: root, arrangement: root.first(id: .named(id))).title }

        XCTAssertEqual(title("stack"), "ItemsView", "the pushed tabs' own title")
        XCTAssertEqual(title("alone"), "Tab", "a window's own tabs: the selected tab")
        XCTAssertEqual(title("stacked"), "Top", "a stack in a tab names the window by its top page")
    }

    /// A menu walks its items, separators and submenus in order, each with its caption and whether it can be chosen;
    /// a bar holds only its menus.
    func testAMenuIsWalkedInOrder() throws {
        let runtime = runtime(node("page", .page, children: [node("bar", .menuBar, children: [
            node("file", .menu, [.text: .string("File")], children: [
                node("open", .menuItem, [.text: .string("Open"), .icon: .string("folder")]),
                node("line", .menuSeparator),
                node("erase", .menuItem, [
                    .text: .string("Erase"), ActionElementContract.role.token: ActionRole.destructive.memberValue, .icon: .string(""),
                ]),
                node("recent", .menu, [.text: .string("Recent")], children: [
                    node("one", .menuItem, [.text: .string("One"), .isEnabled: .bool(false)]),
                ]),
            ]),
            node("stray", .menuItem),
        ])])) { _ in }

        let menus = try XCTUnwrap(runtime.tree.root).chromeMenus.menus
        XCTAssertEqual(menus.map(\.title), ["File"], "the bar holds only its menus")
        let file = try XCTUnwrap(menus.first).entries
        XCTAssertEqual(file.map(\.kind), [.item, .separator, .item, .submenu])
        XCTAssertEqual(file.map(\.title), ["Open", "", "Erase", "Recent"])
        XCTAssertEqual(file.map(\.icon), [.file("folder"), nil, nil, nil], "an empty picture is none")
        XCTAssertEqual(file.map(\.isDestructive), [false, false, true, false])
        XCTAssertEqual(file.last?.entries.map(\.isEnabled), [false])
    }

    /// A menu bar the path declares, holding `menus`, in `order`.
    private func menuBar(_ id: String, _ menus: [HostPatch], order: Double = 0) -> HostPatch {
        node(id, .menuBar, [MenuBarContract.order.token: .number(order)], children: menus)
    }

    /// A menu captioned `text`.
    private func menu(_ id: String, _ text: String, _ entries: [HostPatch], key: HostMenuKey? = nil) -> HostPatch {
        var patch = node(id, .menu, [.text: .string(text)], children: entries)
        patch.menuKey = key ?? .name(id)
        return patch
    }

    /// An entry captioned `text`, one that can be chosen unless said otherwise.
    private func menuItem(_ id: String, _ text: String, enabled: Bool = true) -> HostPatch {
        var patch = node(id, .menuItem, [.text: .string(text), .isEnabled: .bool(enabled)])
        patch.menuKey = .name(id)
        return patch
    }

    /// How a composed menu bar reads: each menu's caption and its entries, "!" before one that cannot be chosen and
    /// "-" between sections.
    private func said(_ menus: [MenuEntry]) -> String {
        menus.map { menu in
            let entries = menu.entries.map { $0.kind == .separator ? "-" : ($0.isEnabled ? "" : "!") + $0.title }
            return "\(menu.title)[\(entries.joined(separator: ";"))]"
        }.joined(separator: " ")
    }

    /// An element as a menu's entry: a menu its submenu with its entries, anything else an item with its caption.
    func testAnElementIsAMenusEntryByWhatItIs() throws {
        let runtime = runtime(pathWindow(
            outer: [menuBar("window", [menu("file", "File", [menuItem("new", "New"), menuItem("close", "Close")])])],
            inner: [])) { _ in }
        let file = try XCTUnwrap(runtime.tree.root?.first(id: .named("file")))
        let new = try XCTUnwrap(runtime.tree.root?.first(id: .named("new")))

        let submenu = MenuEntry.entry(of: file)
        XCTAssertEqual(submenu.kind, .submenu)
        XCTAssertEqual(submenu.entries.map(\.title), ["New", "Close"])
        XCTAssertEqual(MenuEntry.entry(of: new).kind, .item)
        XCTAssertEqual(MenuEntry.entry(of: new).title, "New")
    }

    /// A menu of an id declared further in joins the one around it as a section after its entries; the others follow
    /// the menus declared around them.
    func testTheMenusOfAPathJoinByIdInSections() throws {
        let runtime = runtime(pathWindow(
            outer: [menuBar("window", [
                menu("file", "File", [menuItem("new", "New"), menuItem("close", "Close")]),
                menu("go", "Go", [menuItem("back", "Back")]),
            ])],
            inner: [menuBar("page", [
                menu("file", "Datei", [menuItem("export", "Export…")]),
                menu("format", "Format", [menuItem("bold", "Bold")]),
            ])])) { _ in }
        let page = try XCTUnwrap(runtime.tree.root?.first(id: .named("detail")))

        XCTAssertEqual(said(page.chromeMenus.menus), "File[New;Close;-;Export…] Go[Back] Format[Bold]")
        XCTAssertEqual(said(try XCTUnwrap(runtime.tree.root?.first(id: .named("home"))).chromeMenus.menus),
                       "File[New;Close] Go[Back]", "a page declaring none shows the window's alone")
    }

    /// An entry of an id declared further in stands in the place of the outer one - its words, whether it can be
    /// chosen, its element - and a section left with nothing is none.
    func testAnEntryOfAnIdStandsInThePlaceOfTheOuterOne() throws {
        let runtime = runtime(pathWindow(
            outer: [menuBar("window", [
                menu("file", "File", [menuItem("new", "New"), menuItem("save", "Save", enabled: false)]),
            ])],
            inner: [menuBar("page", [menu("file", "File", [menuItem("save", "Save this page")])])])) { _ in }
        let page = try XCTUnwrap(runtime.tree.root?.first(id: .named("detail")))

        let menus = page.chromeMenus.menus
        XCTAssertEqual(said(menus), "File[New;Save this page]")
        XCTAssertTrue(menus.first?.entries.last?.element === page.first(id: .named("save")), "the page's own entry")
    }

    /// A declaration's order moves its menus among the others and its section inside a menu it joins.
    func testADeclarationsOrderMovesItsMenusAndSections() throws {
        let runtime = runtime(pathWindow(
            outer: [menuBar("window", [menu("file", "File", [menuItem("new", "New")])])],
            inner: [menuBar("page", [
                menu("file", "File", [menuItem("open", "Open")]),
                menu("format", "Format", [menuItem("bold", "Bold")]),
            ], order: -1)])) { _ in }
        let page = try XCTUnwrap(runtime.tree.root?.first(id: .named("detail")))

        XCTAssertEqual(said(page.chromeMenus.menus), "Format[Bold] File[Open;-;New]",
                       "the page's menu before the window's, its section first in the menu it joins")
    }

    /// A menu whose `.id` is a standard menu joins the platform's by that identity, never by its caption.
    func testAStandardMenuIsKnownByItsIdentity() throws {
        let runtime = runtime(node("page", .page, children: [menuBar("bar", [
            menu(StandardMenu.file.description, "Plik", [menuItem("export", "Eksportuj")], key: .standard(.file)),
            menu("file", "File", [menuItem("other", "Other")]),
        ])])) { _ in }

        let menus = try XCTUnwrap(runtime.tree.root).chromeMenus.menus
        XCTAssertEqual(menus.map(\.standard), [.file, nil])
    }

    /// Where a host keeps the Edit menu's own entries, a menu joining `StandardMenu.edit` is headed by them - undoing,
    /// the clipboard and the selection, in the library's words with the field's own keys beside them - and the
    /// application's entries stand after them; another menu is as the path composes it.
    func testAnEditMenuIsHeadedByItsOwnEntriesWhereAHostKeepsThem() throws {
        let runtime = runtime(node("page", .page, children: [menuBar("bar", [
            menu(StandardMenu.edit.description, "Edit", [menuItem("find", "Find")], key: .standard(.edit)),
            menu("file", "File", [menuItem("open", "Open")]),
        ])])) { _ in }
        let words = EditWords(
            undo: "Undo", redo: "Redo", cut: "Cut", copy: "Copy", paste: "Paste", delete: "Delete", selectAll: "All")
        let redo = KeyboardShortcut("z", modifiers: [.primary, .shift])

        let menus = try XCTUnwrap(runtime.tree.root).chromeMenus.editing(words, redo: redo).menus

        XCTAssertEqual(said(menus), "Edit[Undo;Redo;-;Cut;Copy;Paste;Delete;-;All;-;Find] File[Open]")
        let own = menus[0].entries.compactMap(\.edit)
        XCTAssertEqual(own, [.undo, .redo, .cut, .copy, .paste, .delete, .selectAll])
        XCTAssertEqual(menus[0].entries.compactMap(\.keyboardShortcut)[0...1], [KeyboardShortcut("z"), redo])
        XCTAssertNil(menus[0].entries.last?.edit, "the application's entry")
        XCTAssertEqual(said(try XCTUnwrap(runtime.tree.root).chromeMenus.menus), "Edit[Find] File[Open]",
                       "a host keeping its own Edit menu composes it alone")
    }

    /// An arrangement's children are its pages: what it declares - its actions and menus - is
    /// never its top page, and a search still finds it.
    func testAnArrangementsDeclarationsAreNotItsPages() throws {
        let runtime = runtime(stackWindow([
            node("a", .page), node("b", .page),
            node("items", .toolbarGroup, children: [node("save", .toolbarButton)]),
        ])) { _ in }
        let root = try XCTUnwrap(runtime.tree.root)
        let stack = try XCTUnwrap(root.first(id: .named("stack")))

        XCTAssertEqual(stack.children.map(\.id), [.named("a"), .named("b")])
        XCTAssertEqual(stack.slots.map(\.id), [.named("items")])
        XCTAssertEqual(stack.visiblePage?.id, .named("b"))
        XCTAssertNotNil(root.first(id: .named("save")))
    }

    /// A declaration furnishes the chrome and stands in no room: a page, a stack or any element it is declared on
    /// places every child but it.
    func testNoElementPlacesWhatIsDeclaredOnIt() throws {
        for type in [NodeType.page, .stack] {
            let runtime = runtime(node("declarer", type, children: [
                node("items", .toolbarGroup),
                node("words", .text),
            ])) { _ in }
            let declarer = try XCTUnwrap(runtime.tree.root)

            XCTAssertEqual(declarer.arrangedChildren.map(\.id), [.named("words")], "\(type)")
        }
    }

    /// Back in a window takes the arrangement's stack where no sheet shows.
    func testTheWayBackTakesTheArrangementsStackWithNoSheet() throws {
        let runtime = runtime(node("window", .window, children: [
            node("main", .navigationStack, children: [node("main.a", .page), node("main.b", .page)]),
        ])) { _ in }
        let shownWindow = ShownWindow()
        _ = shownWindow.show(try XCTUnwrap(runtime.tree.root), in: runtime.sessionPhases)

        guard case .pop(let main) = shownWindow.backNavigation else { return XCTFail("the arrangement's stack") }
        XCTAssertEqual(main.id, .named("main"))
    }

    /// A button presenting `page` in its sheet.
    private func presenting(_ page: HostPatch, as id: String = "presenter") -> HostPatch {
        node(id, .button, children: [node("\(id).sheet", .sheet, [.isPresented: .bool(true)], children: [page])])
    }

    /// A SEARCH DECLARED AROUND PAGES STANDS ON THE ONE SHOWN: tabs' on the selected tab's page, a stack's on its top page -
    /// one field, one place - on either bar, while an action declared beside it stands on every page's.
    func testASearchDeclaredAroundPagesStandsOnTheOneShown() throws {
        for bar in [ToolbarEdge.top, .bottom] {
            let declared = [
                toolbarGroup("find", [node("search", .toolbarSearchField)], bar: bar),
                toolbarGroup("add", [toolbarAction("plus")], bar: bar),
            ]
            let tabs = { (selected: Double) in
                self.node("window", .window, children: [
                    self.node("tabs", .tabView, [.selectedTab: .number(selected)],
                              children: [self.node("one", .page), self.node("two", .page)] + declared),
                ])
            }
            let stack = { (pages: [String]) in
                self.node("window", .window, children: [
                    self.node("stack", .navigationStack, children: pages.map { self.node($0, .page) } + declared),
                ])
            }
            for (tree, shown, hidden) in [
                (tabs(0), "one", "two"), (tabs(1), "two", "one"), (stack(["one", "two"]), "two", "one"),
            ] {
                let runtime = runtime(tree) { _ in }
                let actions = { (id: String) throws -> ChromeActions in
                    let page = try XCTUnwrap(runtime.tree.root?.first(id: .named(id)))
                    return bar == .top ? page.chromeActions : page.chromeBottomActions
                }
                XCTAssertEqual(try actions(shown).search?.id, .named("search"), "\(shown) shown, its \(bar) bar")
                XCTAssertNil(try actions(hidden).search, "\(hidden) not shown, its \(bar) bar")
                XCTAssertEqual(try actions(hidden).primary.map(\.id), [.named("plus")], "its action all the same")
            }
        }
    }

    /// THE NEAREST SEARCH STANDS HOWEVER THE BAR IS MADE: the detail's own beside its sidebar and with it hidden, on either
    /// bar, and a page's own before its stack's, whichever edge each is placed at.
    func testTheNearestSearchStandsHoweverTheBarIsMade() throws {
        for (shown, bar) in [(true, ToolbarEdge.top), (false, .top), (false, .bottom)] {
            let runtime = runtime(pageWindow(
                outer: [toolbarGroup("find", [node("detail.search", .toolbarSearchField)], bar: bar)],
                sidebar: [toolbarGroup("menu.find", [node("sidebar.search", .toolbarSearchField)], bar: bar)],
                sidebarShown: shown)) { _ in }
            let page = try XCTUnwrap(runtime.tree.root?.first(id: .named("detail")))
            let actions = bar == .top ? page.chromeActions : page.chromeBottomActions
            XCTAssertEqual(actions.search?.id, .named("detail.search"), "the sidebar shown: \(shown), the \(bar) bar")
        }
        let runtime = runtime(pageWindow(
            outer: [toolbarGroup("find", [node("own", .toolbarSearchField)])],
            stacked: [toolbarGroup("shared", [node("stacks", .toolbarSearchField)], at: .start)])) { _ in }
        XCTAssertEqual(
            runtime.tree.root?.first(id: .named("detail"))?.chromeActions.search?.id, .named("own"), "before the stack's")
    }

    /// A sidebar shown or hidden on screen moves its part's items: the host shows its chrome again, whatever the change
    /// carries.
    func testASidebarShownOrHiddenShowsTheChromeAgain() throws {
        let runtime = HostRuntime.still()
        runtime.tree.apply(node("window", .window, children: [node("split", .sidebarView, children: [
            node("menu", .page), node("detail", .page),
        ])]), complete: true)
        _ = runtime.tree.takeChromeTouched()
        let presented = Presented()
        runtime.toolkit = presented

        runtime.sidebarShown(try XCTUnwrap(runtime.tree.root?.first(id: .named("split"))), true)

        XCTAssertEqual(presented.chrome, [true])
    }

    /// WHAT A STACK DECLARES FOR THE OTHER COLUMN STANDS THERE, and what it declares for its own moves with it as the sidebar goes.
    func testAStacksGroupsFollowTheirPaneAcrossColumns() throws {
        let shown = runtime(pageWindow(stacked: [
            toolbarGroup("pinned", [toolbarAction("pin")], pane: .sidebar),
        ])) { _ in }

        XCTAssertEqual(bar("menu", in: shown), "|[pin]|",
                       "the detail stack named the sidebar")
        XCTAssertEqual(bar("detail", in: shown), "||")

        let hidden = runtime(node("window", .window, children: [
            node("split", .sidebarView, [.showsSidebar: .bool(false)], children: [
                node("folders", .navigationStack, children: [
                    node("menu", .page),
                    toolbarGroup("add.group", [toolbarAction("add")]),
                    toolbarGroup("find.group", [
                        node("find", .toolbarSearchField),
                    ], bar: .bottom),
                ]),
                node("detail", .page),
            ]),
        ])) { _ in }

        let detail = try XCTUnwrap(hidden.tree.root?.first(id: .named("detail")))
        XCTAssertEqual(bar("detail", in: hidden), "[add]||",
                       "the sidebar stack's actions moved with its pane")
        XCTAssertEqual(detail.chromeBottomActions.search?.id, .named("find"),
                       "the sidebar stack's search moved too")
    }

    /// Back takes the page pushed in the tab shown before the tabs a stack pushed; that tab at its root, the tabs go.
    func testBackTakesTheSelectedTabsPushedPageFirst() throws {
        let inner = node("inner", .navigationStack, children: [
            node("inbox", .page), node("letter", .page),
        ])
        let tabs = node("tabs", .tabView, children: [
            inner, node("other", .page),
        ])
        let runtime = runtime(node("window", .window, children: [
            node("outer", .navigationStack, children: [
                node("home", .page), tabs,
            ]),
        ])) { _ in }
        let window = try XCTUnwrap(runtime.tree.root)
        let shown = ShownWindow()
        _ = shown.show(window, in: runtime.sessionPhases)

        XCTAssertEqual(shown.frontPage?.id, .named("letter"))
        guard case .pop(let stack) = shown.backNavigation else {
            return XCTFail("the selected tab has a page to pop")
        }
        XCTAssertEqual(stack.id, .named("inner"),
                       "Back removed the whole tabbed destination")
        XCTAssertEqual(
            WindowChrome(window: window, arrangement: shown.arrangement)
                .back?.stack.id,
            .named("inner"))
    }

    /// The tab shown at its stack's root, the way back is the outer stack's, unless something on the path to the page shown
    /// refuses it: the tabs or the page - and a hidden bar refuses the one on the bar alone, not a system's Back.
    func testBackFromATabsRootTakesTheTabsUnlessThePathRefuses() throws {
        for (tabsSay, pageSays, onTheBar, bySystem) in [
            ([:], [:], "outer", "outer"),
            ([.showsBackButton: .bool(false)], [:], nil, nil),
            ([:], [.showsBackButton: .bool(false)], nil, nil),
            ([.showsNavigationBar: .bool(false)], [:], nil, "outer"),
            ([:], [.showsNavigationBar: .bool(false)], nil, "outer"),
        ] as [([PropertyKey: MemberValue], [PropertyKey: MemberValue], String?, String?)] {
            let tabs = node("tabs", .tabView, tabsSay, children: [
                node("inner", .navigationStack, children: [node("inbox", .page, pageSays)]), node("other", .page),
            ])
            let runtime = runtime(node("window", .window, children: [
                node("outer", .navigationStack, children: [node("home", .page), tabs]),
            ])) { _ in }
            let outer = try XCTUnwrap(runtime.tree.root?.first(id: .named("outer")))
            XCTAssertEqual(outer.visibleBackStack?.id, onTheBar.map(ElementID.named), "\(tabsSay) \(pageSays)")
            XCTAssertEqual(outer.backStack(underABar: false)?.id, bySystem.map(ElementID.named), "\(tabsSay) \(pageSays)")
            let shown = ShownWindow()
            _ = shown.show(try XCTUnwrap(runtime.tree.root), in: runtime.sessionPhases)
            XCTAssertEqual(shown.holdsBack, bySystem == nil, "a refused way back holds Back: \(tabsSay) \(pageSays)")
            // The bar is the inner stack's, which its own page alone hides.
            XCTAssertEqual(outer.bringsABar, pageSays[.showsNavigationBar] == nil, "\(tabsSay) \(pageSays)")
        }
    }

    /// The tab shown as the selected one went stays the tab selected: a tab come later never takes the place that went.
    func testAnUnboundTabKeepsTheFallbackWhenTheTabsGrowAgain() {
        let a = ElementID.named("a")
        let b = ElementID.named("b")
        let c = ElementID.named("c")
        let d = ElementID.named("d")
        var selection = TabSelection()

        _ = selection.ask(nil, among: [a, b, c])
        XCTAssertEqual(selection.select(2, of: 3), 0)
        _ = selection.ask(nil, among: [a, b])
        XCTAssertEqual(selection.shown(among: 2), 1)

        _ = selection.ask(nil, among: [a, b, d])
        XCTAssertEqual(selection.shown(among: 3), 1,
                       "the new tab took the removed tab's selection")
    }

    /// A sheet's stack offers the sheet's close over tabs at its root, unless the page shown says not.
    func testASheetsStackOffersCloseOverItsTabs() throws {
        for offers in [true, false] {
            let tabs = node("tabs", .tabView, children: [
                node("first", .page, [.showsCloseButton: .bool(offers)]),
                node("second", .page),
            ])
            let stack = node("stack", .navigationStack, children: [tabs])
            let sheet = node("sheet", .sheet,
                             [.isPresented: .bool(true)], children: [stack])
            let runtime = runtime(node("window", .window, children: [
                node("under", .page, children: [sheet]),
            ])) { _ in }
            let root = try XCTUnwrap(runtime.tree.root)
            let mounted = try XCTUnwrap(root.first(id: .named("stack")))
            let page = try XCTUnwrap(mounted.visiblePage)

            XCTAssertTrue(mounted.bringsABar)
            XCTAssertEqual(page.offersItsSheetsClose, offers,
                           "the tabs lost the sheet's Close button")
            XCTAssertEqual(mounted.offersClose, offers)
        }
    }

    /// Of a sidebar view on a sheet's stack the detail's bar closes the sheet, never the sidebar's beside it.
    func testASheetsStackClosesFromTheDetailAlone() throws {
        let columns = node("columns", .sidebarView, children: [node("list", .page), node("detail", .page)])
        let sheet = node("sheet", .sheet, [.isPresented: .bool(true)], children: [
            node("stack", .navigationStack, children: [columns]),
        ])
        let runtime = runtime(node("window", .window, children: [node("under", .page, children: [sheet])])) { _ in }
        let root = try XCTUnwrap(runtime.tree.root)

        XCTAssertEqual(root.first(id: .named("detail"))?.offersItsSheetsClose, true)
        XCTAssertEqual(root.first(id: .named("list"))?.offersItsSheetsClose, false, "two buttons close one sheet")
    }

    /// Tabs with none to show keep the one bar nearest them: their own stack's, or their column's.
    func testEmptyTabsKeepOneBar() throws {
        let inner = node("inner", .navigationStack, children: [node("none", .tabView)])
        let outer = node("outer", .navigationStack, children: [node("home", .page), node("tabs", .tabView, children: [inner])])
        let stacked = runtime(node("window", .window, children: [outer])) { _ in }
        let root = try XCTUnwrap(stacked.tree.root)
        XCTAssertEqual(root.first(id: .named("none"))?.showsTheStacksBar, true)
        XCTAssertEqual(root.first(id: .named("tabs"))?.showsTheStacksBar, false, "the outer stack's bar over the inner one's")

        let columns = node("columns", .sidebarView, children: [node("list", .page), node("empty", .tabView)])
        let split = runtime(node("window", .window, children: [columns])) { _ in }
        XCTAssertEqual(split.tree.root?.first(id: .named("empty"))?.showsTheStacksBar, true, "the column lost its sidebar button")
    }

    /// The way back on a stack's bar: its own page, the outer stack's while the inner one stands at its root in the tab
    /// shown, none in a tab the user does not see - and a stack in a sidebar keeps its own whatever stands around it.
    func testAStacksBarPopsWhatTheUserSees() throws {
        func pops(_ id: String, inner: [String], selected: Double = 0, keepsBack: Bool = true) throws -> String? {
            let tabs = node("tabs", .tabView, [.selectedTab: .number(selected)], children: [
                node("inner", .navigationStack, children: inner.map {
                    node($0, .page, [.showsBackButton: .bool(keepsBack)])
                }),
                node("other", .navigationStack, children: [node("otherRoot", .page)]),
            ])
            let outer = node("outer", .navigationStack, children: [node("home", .page), tabs])
            let host = runtime(node("window", .window, children: [outer])) { _ in }
            let root = try XCTUnwrap(host.tree.root)
            let named = ["outer", "inner", "other"].map { ($0, root.first(id: .named($0))) }
            let popped = root.first(id: .named(id))?.stackItsBarPops
            return named.first { popped != nil && $0.1 === popped }?.0
        }

        XCTAssertEqual(try pops("inner", inner: ["root"]), "outer")
        XCTAssertEqual(try pops("inner", inner: ["root", "pushed"]), "inner")
        XCTAssertNil(try pops("inner", inner: ["root"], keepsBack: false), "the page shown refuses the way back")
        XCTAssertNil(try pops("other", inner: ["root"]), "a tab the user does not see pops nothing around it")
        XCTAssertNil(try pops("outer", inner: ["root"]), "the inner stack's bar is the one in sight")

        let list = node("list", .navigationStack, children: [node("folders", .page), node("folder", .page)])
        let columns = node("columns", .sidebarView, children: [list, node("detail", .page)])
        let host = runtime(node("window", .window, children: [
            node("around", .navigationStack, children: [node("start", .page), columns]),
        ])) { _ in }
        let sidebars = try XCTUnwrap(host.tree.root?.first(id: .named("list")))
        XCTAssertTrue(sidebars.stackItsBarPops === sidebars, "a sidebar's stack lost its own way back")
    }

    /// Tabs with none to show keep the bar of the stack they stand on: its way back, and the sheet's close.
    func testEmptyTabsKeepTheStacksWayOut() throws {
        let tabs = node("tabs", .tabView)
        let stack = node("stack", .navigationStack, children: [
            node("home", .page), tabs,
        ])
        let sheet = node("sheet", .sheet,
                         [.isPresented: .bool(true)], children: [stack])
        let host = runtime(node("window", .window, children: [
            node("under", .page, children: [sheet]),
        ])) { _ in }
        let root = try XCTUnwrap(host.tree.root)
        let mounted = try XCTUnwrap(root.first(id: .named("stack")))
        let empty = try XCTUnwrap(root.first(id: .named("tabs")))

        XCTAssertTrue(mounted.visibleBackStack === mounted)
        XCTAssertTrue(mounted.bringsABar)
        XCTAssertTrue(empty.showsTheStacksBar,
                      "the last tab took the stack's bar with it")
        XCTAssertTrue(mounted.offersClose,
                      "the empty tabs took the sheet's Close with them")
    }
}

/// A native half that says, as each tabbed view is applied, whether its tabs stand in the window.
@MainActor
private final class TabsReading: NativeElement {
    func measured(width: Double?, height: Double?) -> HostChildSize {
        HostChildSize(size: .zero, firstBaseline: nil)
    }
    unowned let element: MountedElement
    let read: (String, Bool) -> Void
    let presentsView = true

    init(_ element: MountedElement, read: @escaping (String, Bool) -> Void) {
        self.element = element
        self.read = read
    }

    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) {
        guard element.type == .tabView, case .named(let id) = element.id else { return }
        read(id, element.tabsStandInWindow)
    }

    func standingValue(_ property: PropertyKey) -> MemberValue? { nil }
    func animates(_ property: PropertyKey) -> Bool { false }
    func presentFrame(_ changed: Set<PropertyKey>) {}
    func arrangeChildren() {}
    func layOutAgain() {}
    func orderChildren() {}
    func invalidateMeasurements() {}
    func deactivate() {}
}

/// A page whose text's context menu holds a setting's entry that also counts its turns.
private struct CheckedApplication: Application {
    var body: some Scene { WindowGroup { CheckedPage() } }
}

private struct CheckedPage: View {
    @State private var bold = false
    @State private var turns = 0

    var body: some View {
        Text("turns \(turns), bold \(bold)").contextMenu {
            MenuToggle("Bold", isOn: $bold).onToggled { _ in turns += 1 }
        }
    }
}

/// An application whose stack shows two pages over its root.
private struct PoppedPathApplication: Application {
    var body: some Scene {
        WindowGroup { PoppedPathPage() }
    }
}

private struct PoppedPathPage: View {
    @State private var path = [1, 2]

    var body: some View {
        NavigationStack($path) { Text("Root") } destination: { number in Text("Page \(number)") }
    }

}

/// What the pages of `PhaseLogApplication` heard, in turn.
@MainActor
private enum PhaseLog {
    static var said: [String] = []
    static let path = State(wrappedValue: [1])
}

private struct PhaseLogApplication: Application {
    var body: some Scene {
        WindowGroup { PhaseLogPage() }
    }
}

private struct PhaseLogPage: View {
    var body: some View {
        NavigationStack(PhaseLog.path.projectedValue) {
            Text("Root").onAppearing { PhaseLog.said.append("Root appearing") }
        } destination: { _ in
            Text("Pushed")
                .onAppearing { PhaseLog.said.append("Pushed appearing") }
                .onDisappearing { PhaseLog.said.append("Pushed disappearing") }
                .onDestroying { PhaseLog.said.append("Pushed destroying") }
        }
    }
}
