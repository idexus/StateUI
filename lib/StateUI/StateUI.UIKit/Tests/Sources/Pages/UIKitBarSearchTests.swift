// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIUIKit
import UIKit
import XCTest

/// A search on each of an iPhone's and an iPad's bars stands on the bar it is written on: the top bar's never moves to
/// a phone's foot, a phone's foot's is the system's own among the toolbar's items, and on another toolbar - an iPad's
/// foot, one in content - it is a field in the free room, else a magnifier opening it across the toolbar.
@MainActor
final class UIKitBarSearchTests: XCTestCase {
    private let query = State(wrappedValue: "")
    private let wide = State(wrappedValue: 340.0)

    func testEscapeEndsAToolbarsSearchWithOrWithoutASoftwareKeyboard() throws {
        let query = self.query
        let host = UIKitRuntime.running(reducesMotion: true) {
            Toolbar { SearchField(query.projectedValue).collapses(.always).id("search") }.width(340)
        }
        defer { host.finish() }
        host.settle { self.search(in: host)?.holder?.standing == .folded }
        let bar = try XCTUnwrap(search(in: host))
        let button = try XCTUnwrap(bar.holder?.subviews.compactMap { $0 as? UIButton }.first)
        button.sendActions(for: .primaryActionTriggered)
        host.settle { bar.searchTextField.isFirstResponder }
        bar.searchTextField.insertText("A")
        host.settle { query.wrappedValue == "A" }
        XCTAssertEqual(query.wrappedValue, "A")
        let element = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("search")))
        XCTAssertTrue(KeyPresses.press(.escape, modifiers: [], focused: element, page: nil, in: host.runtime))
        host.settle { bar.holder?.standing == .folded }
        XCTAssertFalse(bar.searchTextField.isFirstResponder)
        XCTAssertEqual(query.wrappedValue, "")
        XCTAssertEqual(bar.holder?.standing, .folded)
    }

    func testAnOpenedSearchHasAWayOutAfterTheKeyboardGoes() throws {
        let query = State(wrappedValue: "rain")
        let host = UIKitRuntime.running(reducesMotion: true) {
            Toolbar { SearchField(query.projectedValue).collapses(.always).id("search") }.width(340)
        }
        defer { host.finish() }
        host.settle { self.search(in: host)?.holder?.standing == .opened }
        let bar = try XCTUnwrap(search(in: host))
        let window = try XCTUnwrap(bar.window)
        let count = window.gestureRecognizers?.count ?? 0
        XCTAssertTrue(bar.searchTextField.becomeFirstResponder())
        XCTAssertGreaterThan(window.gestureRecognizers?.count ?? 0, count)
        bar.searchTextField.resignFirstResponder()
        XCTAssertEqual(window.gestureRecognizers?.count ?? 0, count)
        XCTAssertEqual(query.wrappedValue, "rain")
        XCTAssertEqual(bar.holder?.standing, .opened)
        let close = try XCTUnwrap(bar.holder?.subviews.compactMap { $0 as? UIButton }.first { !$0.isHidden })
        XCTAssertEqual(close.accessibilityLabel, CoreLink().chromeWords.close)
        close.sendActions(for: .primaryActionTriggered)
        host.settle { bar.holder?.standing == .folded }
        XCTAssertEqual(query.wrappedValue, "")
        XCTAssertEqual(bar.holder?.standing, .folded)
    }

    func testAddingAndRemovingASearchMovesTheContentWithTheBar() throws {
        guard isPhone else { return }
        for reduced in [false, true] {
            let shown = State(wrappedValue: true)
            let query = self.query
            let host = UIKitRuntime.running(reducesMotion: reduced) {
                SidebarView {
                    Text("Trips").pageTitle("Pack")
                } detail: {
                    ScrollView { Text("Equipment").height(1200) }
                        .id("list").pageTitle("Trip")
                }
                .toolbar {
                    if shown.wrappedValue {
                        SearchField(query.projectedValue).id("search")
                        Button("Add") {}
                    } else {
                        Button("Done") {}
                    }
                }
            }
            defer { host.finish() }
            host.settle { self.search(in: host)?.window != nil }
            let list = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("list"))?.native as? UIKitElement)?.view)
            let window = try XCTUnwrap(list.window)
            func presentedTop() -> CGFloat? {
                guard let layer = list.layer.presentation(), let parent = window.layer.presentation() else { return nil }
                return layer.convert(layer.bounds, to: parent).minY
            }
            host.settle { presentedTop() != nil && (self.search(in: host)?.bounds.height ?? 0) > 20 }
            for visible in [false, true] {
                let from = list.convert(list.bounds, to: window).minY
                shown.wrappedValue = visible
                host.runtime.pump.turn()
                host.layOut()
                var steps: [CGFloat] = []
                host.settle {
                    guard let frame = presentedTop() else { return false }
                    steps.append(frame)
                    return abs(frame - from) > 20 && abs(frame - list.convert(list.bounds, to: window).minY) < 0.1
                }
                let end = list.convert(list.bounds, to: window).minY
                XCTAssertGreaterThan((visible ? 1 : -1) * (end - from), 20, "\(from) -> \(end)")
                let last = try XCTUnwrap(steps.last)
                XCTAssertEqual(last, end, accuracy: 0.1)
                let intermediate = steps.contains { $0 > min(from, end) + 1 && $0 < max(from, end) - 1 }
                XCTAssertEqual(intermediate, !reduced, "search=\(visible), reduced=\(reduced), \(from) -> \(end) in \(steps.prefix(20))")
            }
        }
    }

    /// A page whose bar at `edge` holds a search between two actions.
    private func page(_ edge: ToolbarEdge, _ collapse: SearchCollapse = .automatic) -> UIKitRuntime {
        let query = query
        return UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                ScrollView { Text("Notes").height(3000) }.toolbar(edge) {
                    Button("Add") {}.id("add")
                    SearchField(query.projectedValue).collapses(collapse).id("search")
                    Button("Sort") {}.id("sort")
                }
            } destination: { _ in Text("Pushed") }
        }
    }

    /// A search folded to its magnifier stands on the ground its toolbar's look gives the buttons beside it, each look in turn.
    func testTheFoldedSearchWearsItsInlineBarsLook() throws {
        let query = self.query
        let look = State(wrappedValue: BarItemLook.glass)
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    Button("Clear") {}
                    SearchField(query.projectedValue)
                        .collapses(.always).id("search")
                }
                .barItemLook(look.projectedValue)
                .width(340)
            }
        }
        defer { host.finish() }

        host.settle { self.search(in: host)?.holder?.standing == .folded }
        let holder = try XCTUnwrap(search(in: host)?.holder)
        let item = try XCTUnwrap(holder.item)
        XCTAssertEqual(holder.standing, .folded)
        XCTAssertFalse(item.hidesSharedBackground)

        for next in [BarItemLook.plain, .glass, .plain] {
            look.wrappedValue = next
            host.settle { item.hidesSharedBackground == (next == .plain) }
            XCTAssertEqual(item.hidesSharedBackground, next == .plain,
                           "the folded search on \(next)")
        }
    }

    private func search(in host: UIKitRuntime) -> UIKitBarSearchView? {
        (host.runtime.tree.root?.first(id: .named("search"))?.native as? UIKitElement)?.view as? UIKitBarSearchView
    }

    private func controller(in host: UIKitRuntime) -> UIViewController? {
        (host.runtime.tree.root?.first(type: .page)?.native as? UIKitElement)?.controller
    }

    private var isPhone: Bool { UIDevice.current.userInterfaceIdiom == .phone }

    /// WRITTEN AT THE TOP IT STANDS AT THE TOP: the system is told not to move it among a phone's toolbar's items, and
    /// one that always collapses is the bar's magnifier.
    func testTheTopBarsSearchStaysOnTheTopBar() throws {
        for collapse in [SearchCollapse.automatic, .always] {
            let host = page(.top, collapse)
            defer { host.finish() }
            host.settle { self.controller(in: host)?.navigationItem.searchController != nil }
            let item = try XCTUnwrap(controller(in: host)?.navigationItem)
            XCTAssertTrue(item.searchController === search(in: host)?.controller)
            XCTAssertFalse(item.searchBarPlacementAllowsToolbarIntegration)
            XCTAssertEqual(item.preferredSearchBarPlacement, collapse == .always ? .integratedButton : .automatic)
            XCTAssertTrue(controller(in: host)?.toolbarItems?.isEmpty ?? true)
            guard collapse == .automatic, let search = search(in: host) else { continue }
            // In sight as the page comes, with nothing pulled down.
            host.settle { search.window != nil && search.convert(search.bounds, to: nil).height > 20 }
            let shown = search.window.map { search.convert(search.bounds, to: $0) } ?? .zero
            XCTAssertGreaterThan(shown.height, 20, "\(shown)")
            XCTAssertGreaterThan(shown.width, 100)
        }
    }

    /// WRITTEN AT THE FOOT IT STANDS AMONG THE FOOT'S ITEMS, where it was written: a phone's the system's own, an iPad's
    /// a view of the toolbar's.
    func testTheFootsSearchStandsAmongTheFootsItems() throws {
        let host = page(.bottom)
        defer { host.finish() }
        host.settle { self.controller(in: host)?.toolbarItems?.isEmpty == false }
        let page = try XCTUnwrap(controller(in: host)), search = try XCTUnwrap(search(in: host))
        let items = try XCTUnwrap(page.toolbarItems)
        let place = items.firstIndex {
            isPhone ? $0 === page.navigationItem.searchBarPlacementBarButtonItem : $0.customView === search.holder
        }
        let titled = { (title: String) in items.firstIndex { $0.title == title || $0.primaryAction?.title == title } }
        XCTAssertLessThan(try XCTUnwrap(titled("Add")), try XCTUnwrap(place))
        XCTAssertLessThan(try XCTUnwrap(place), try XCTUnwrap(titled("Sort")))
        XCTAssertEqual(page.navigationItem.searchController != nil, isPhone)
        if isPhone { XCTAssertTrue(page.navigationItem.searchController === search.controller) }
        XCTAssertEqual(page.navigationItem.searchBarPlacementAllowsToolbarIntegration, isPhone)
    }

    /// ON A TOOLBAR IN CONTENT it takes the free room, folds into its magnifier where there is none, and opens across
    /// the toolbar until it lets the keyboard go holding no words.
    func testOnAToolbarInContentItFoldsAndOpens() throws {
        let (query, wide) = (query, wide)
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    Button("Add") {}.id("add")
                    SearchField(query.projectedValue).id("search")
                    Button("Sort") {}.id("sort")
                }
                .width(wide.wrappedValue)
            }
        }
        defer { host.finish() }
        host.settle { (self.search(in: host)?.holder?.bounds.width ?? 0) > 0 }
        let holder = try XCTUnwrap(search(in: host)?.holder)
        XCTAssertEqual(holder.standing, .field)
        XCTAssertGreaterThanOrEqual(holder.bounds.width, UIKitBarSearchHolder.least)

        wide.wrappedValue = 200
        host.settle { holder.standing == .folded }
        XCTAssertEqual(holder.standing, .folded, "\(holder.bounds)")
        XCTAssertLessThan(holder.bounds.width, 60)

        let button = try XCTUnwrap(holder.subviews.lazy.compactMap { $0 as? UIButton }.first)
        XCTAssertEqual(button.accessibilityLabel, CoreLink().chromeWords.search)
        button.sendActions(for: .primaryActionTriggered)
        host.settle { holder.bounds.width > 150 }
        XCTAssertEqual(holder.standing, .opened)
        XCTAssertGreaterThan(holder.bounds.width, 150, "across the toolbar, the other items off it")

        holder.letKeyboardGo()
        host.settle { holder.standing == .folded }
        XCTAssertEqual(holder.standing, .folded)

        wide.wrappedValue = 340
        host.settle { holder.standing == .field }
        XCTAssertEqual(holder.standing, .field, "room again")
    }

    /// TYPING IN A TOOLBAR'S SEARCH KEEPS THE KEYBOARD, whatever the words change beside it on the bar: a button enabled,
    /// one come and gone - on a toolbar in content and on an iPad's foot alike.
    func testTypingInAToolbarsSearchKeepsTheKeyboard() throws {
        for (comes, atTheFoot, second) in [
            (false, false, false), (true, false, false), (false, false, true), (false, true, false), (true, true, false),
        ] where !(atTheFoot && isPhone) {
            query.wrappedValue = ""
            let query = query
            let host = UIKitRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    SearchedPage(query: query.projectedValue, comes: comes, atTheFoot: atTheFoot, second: second)
                } destination: { _ in Text("Pushed") }
            }
            defer { host.finish() }
            let holder = { self.search(in: host)?.holder }
            host.settle { holder()?.standing == .field && (holder()?.bounds.width ?? 0) > UIKitBarSearchHolder.least }
            XCTAssertEqual(holder()?.standing, .field, "in sight, at the foot \(atTheFoot): \(String(describing: holder()))")
            let field = try XCTUnwrap(search(in: host)?.searchTextField)
            let items = {
                (host.runtime.tree.root?.first(type: .toolbar)?.native as? UIKitElement)
                    .flatMap { ($0.view as? UIToolbar)?.items } ?? self.controller(in: host)?.toolbarItems ?? []
            }
            let clears = { items().first { $0.title == "Clear" || $0.primaryAction?.title == "Clear" }?.isEnabled == true }
            host.settle { field.becomeFirstResponder() }
            XCTAssertTrue(field.isFirstResponder)
            for words in ["A", "Al"] {
                field.insertText(String(words.last!))
                host.settle { query.wrappedValue == words && clears() && field.isFirstResponder }
                XCTAssertEqual(query.wrappedValue, words)
                XCTAssertTrue(clears(), "the button beside it enabled")
                XCTAssertTrue(field.isFirstResponder, "typed on, \(words), comes \(comes), at the foot \(atTheFoot), another \(second)")
            }
            query.wrappedValue = ""
            host.settle { !clears() && field.isFirstResponder }
            XCTAssertFalse(clears())
            XCTAssertTrue(field.isFirstResponder, "the words cleared, comes \(comes), at the foot \(atTheFoot), another \(second)")
        }
    }

    /// A SEARCH MOVED UP FROM A PAGE'S FOOT STANDS ON THE TOP BAR, its field or its magnifier, as one written there does.
    func testASearchMovedUpStandsOnTheTopBar() throws {
        for collapse in [SearchCollapse.automatic, .always] {
            let (query, edge) = (query, State(wrappedValue: ToolbarEdge.bottom))
            let host = UIKitRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    ScrollView { Text("Notes").height(3000) }.pageTitle("Notes").toolbar(edge.wrappedValue) {
                        SearchField(query.projectedValue).collapses(collapse)
                    }
                } destination: { _ in Text("Pushed") }
            }
            defer { host.finish() }
            host.settle { self.controller(in: host)?.toolbarItems?.isEmpty == false }
            let bar = try XCTUnwrap(controller(in: host)?.navigationController?.navigationBar)
            func controls(_ view: UIView) -> [UIControl] {
                guard !view.isHidden, view.alpha > 0.01 else { return [] }
                return ((view as? UIControl).map { [$0] } ?? []) + view.subviews.flatMap(controls)
            }
            let field = { controls(bar).contains { $0 is UISearchTextField && $0.bounds.width > 100 } }
            let magnifier = { controls(bar).contains { $0.accessibilityLabel == CoreLink().chromeWords.search } }
            XCTAssertFalse(field() || magnifier(), "at the foot")
            for _ in 0..<2 {
                edge.wrappedValue = .top
                host.settle { collapse == .always ? magnifier() : field() }
                XCTAssertTrue(collapse == .always ? magnifier() : field(), "moved up, \(collapse)")
                edge.wrappedValue = .bottom
                host.settle { !field() && !magnifier() }
                XCTAssertFalse(field() || magnifier(), "and down again, \(collapse)")
            }
        }
    }

    /// A SEARCH ON THE BAR OF A PAGE IN SIGHT FOLDS AS IT IS TOLD TO ALWAYS, and stands as its field again as it is not.
    func testASearchInSightTakesItsNewCollapsePolicy() throws {
        let (query, always) = (query, State(wrappedValue: false))
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Notes").toolbar(.top) {
                    SearchField(query.projectedValue).collapses(always.wrappedValue ? .always : .automatic)
                }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        host.settle { self.controller(in: host)?.navigationItem.searchController != nil }
        let bar = try XCTUnwrap(controller(in: host)?.navigationController?.navigationBar)
        func controls(_ view: UIView) -> [UIControl] {
            guard !view.isHidden, view.alpha > 0.01 else { return [] }
            return ((view as? UIControl).map { [$0] } ?? []) + view.subviews.flatMap(controls)
        }
        let field = { controls(bar).contains { $0 is UISearchTextField && $0.bounds.width > 100 } }
        host.settle { field() }
        XCTAssertTrue(field(), "a field where the bar has room")
        for _ in 0..<2 {
            always.wrappedValue = true
            host.settle { !field() }
            XCTAssertFalse(field(), "folded into its magnifier")
            always.wrappedValue = false
            host.settle { field() }
            XCTAssertTrue(field(), "and a field again")
        }
    }

    /// A SEARCH HOLDING WORDS STANDS OPEN on the top bar though it always folds - a query kept from the last visit, one
    /// the program writes - and folds as they go: a page is narrowed by no word unseen.
    func testASearchHoldingWordsStandsOpenOnTheTopBar() throws {
        let query = State(wrappedValue: "Al")
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text(query.wrappedValue).toolbar(.top) { SearchField(query.projectedValue).collapses(.always) }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        host.settle { self.controller(in: host)?.navigationItem.searchController != nil }
        let bar = try XCTUnwrap(controller(in: host)?.navigationController?.navigationBar)
        func fields(_ view: UIView) -> [UISearchTextField] {
            guard !view.isHidden, view.alpha > 0.01 else { return [] }
            return ((view as? UISearchTextField).map { [$0] } ?? []) + view.subviews.flatMap(fields)
        }
        let open = { fields(bar).contains { $0.bounds.width > 100 } }
        for words in ["Al", "", "Be"] {
            query.wrappedValue = words
            host.settle { open() == !words.isEmpty }
            XCTAssertEqual(open(), !words.isEmpty, "holding \"\(words)\"")
        }
    }

    /// A SEARCH ENABLED ONCE ITS TOOLBAR STANDS IS OPENED BY ITS MAGNIFIER.
    func testTheMagnifierTakesInputAsItsSearchDoesNow() throws {
        let (query, enabled) = (query, State(wrappedValue: false))
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    Button("Add") {}
                    SearchField(query.projectedValue).collapses(.always).isEnabled(enabled.wrappedValue).id("search")
                }
                .width(340)
            }
        }
        defer { host.finish() }
        let button = { self.search(in: host)?.superview?.subviews.lazy.compactMap { $0 as? UIButton }.first }
        host.settle { button()?.window != nil }
        XCTAssertEqual(button()?.isEnabled, false)
        enabled.wrappedValue = true
        host.settle { button()?.isEnabled == true }
        XCTAssertEqual(button()?.isEnabled, true, "enabled since")
    }

    /// A SEARCH MOVED BETWEEN AN IPAD'S BARS STANDS IN SIGHT ON EACH, whichever it comes from: a view of the foot's
    /// toolbar, the system's own on the top bar.
    func testASearchMovedBetweenTheBarsStandsInSightOnEach() throws {
        try XCTSkipIf(isPhone, "a phone's foot stands the system's own")
        for collapse in [SearchCollapse.automatic, .always] {
            let (query, edge) = (query, State(wrappedValue: ToolbarEdge.top))
            let host = UIKitRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Notes").toolbar(edge.wrappedValue) { SearchField(query.projectedValue).collapses(collapse) }
                } destination: { _ in Text("Pushed") }
            }
            defer { host.finish() }
            let field = {
                (host.runtime.tree.root?.first(type: .toolbarSearchField)?.native as? UIKitElement)?.view as? UIKitBarSearchView
            }
            let onTop = {
                guard let field = field(), let item = self.controller(in: host)?.navigationItem else { return false }
                return item.searchController?.searchBar === field && !field.isHidden && !(field.superview is UIKitBarSearchHolder)
            }
            let atTheFoot = {
                guard let field = field(), let page = self.controller(in: host), let holder = field.holder else { return false }
                return page.navigationItem.searchController == nil && field.superview === holder && holder.window != nil
                    && holder.bounds.width > 0 && field.isHidden == (collapse == .always)
                    && page.toolbarItems?.contains { $0.customView === holder } == true
            }
            host.settle { onTop() }
            XCTAssertTrue(onTop(), "\(collapse)")
            for _ in 0..<2 {
                edge.wrappedValue = .bottom
                host.settle { atTheFoot() }
                XCTAssertTrue(atTheFoot(), "moved to the foot, \(collapse)")
                // The keyboard finds it there: the top bar's search controller, where it kept the field, took it away.
                if collapse == .automatic {
                    let page = try XCTUnwrap(controller(in: host))
                    XCTAssertEqual(field()?.searchTextField.becomeFirstResponder(), true)
                    host.settle { !atTheFoot() }
                    XCTAssertTrue(atTheFoot(), "typed into where it stands: \(String(describing: field()?.superview))")
                    XCTAssertEqual(page.navigationController?.isNavigationBarHidden, false, "the page's own bar in sight")
                    XCTAssertNil(field()?.searchTextField.backgroundColor, "the field's own look")
                    field()?.searchTextField.resignFirstResponder()
                }
                edge.wrappedValue = .top
                host.settle { onTop() }
                XCTAssertTrue(onTop(), "and back, \(collapse)")
            }
        }
    }

    func testUnfocusDuringSearchPresentationHonorsTheLastRequest() throws {
        for focusAgain in [false, true] {
            let host = page(.top)
            defer { host.finish() }
            let element = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("search")))
            let bar = try XCTUnwrap(search(in: host))
            let controller = try XCTUnwrap(bar.controller)
            host.settle { bar.window != nil }
            XCTAssertEqual(host.actToolkit.focus(element), true)
            XCTAssertTrue(UIKitElement.holdsFocus(bar))
            XCTAssertTrue(host.actToolkit.unfocus(element))
            if focusAgain { XCTAssertEqual(host.actToolkit.focus(element), true) }

            host.settle {
                !controller.isBeingPresented && controller.transitionCoordinator == nil
                    && UIKitElement.holdsFocus(bar) == focusAgain
            }
            XCTAssertFalse(controller.isBeingPresented)
            XCTAssertNil(controller.transitionCoordinator)
            XCTAssertEqual(UIKitElement.holdsFocus(bar), focusAgain)
        }
    }

    /// A SEARCH AT A SIDEBAR'S FOOT COMES BACK WITH ITS SIDEBAR: hidden, the sidebar hands it to the detail's foot; shown
    /// again it takes it back, in sight there and an item of no other bar.
    func testASidebarsSearchComesBackWithItsSidebar() throws {
        try XCTSkipIf(isPhone, "a phone's foot stands the system's own")
        let (query, shows) = (query, State(wrappedValue: true))
        let host = UIKitRuntime.running(reducesMotion: true) {
            SidebarView {
                Text("Folders").pageTitle("Folders").toolbar(.bottom) { SearchField(query.projectedValue).id("search") }
            } detail: {
                Text("Notes").pageTitle("Notes")
            }
            .showsSidebar(shows.projectedValue)
        }
        defer { host.finish() }
        let sidebar = try XCTUnwrap(host.runtime.tree.root?.first(type: .sidebarView)?.native as? UIKitElement)
        let split = try XCTUnwrap(sidebar.controller as? UISplitViewController)
        let bar = try XCTUnwrap(search(in: host))
        let holder = try XCTUnwrap(bar.holder)
        func bars(_ controller: UIViewController) -> Int {
            let own = (controller.toolbarItems ?? []).filter { $0.customView === holder }
            return own.count + controller.children.reduce(0) { $0 + bars($1) }
        }
        var previous: UIBarButtonItem?
        func check(_ column: UISplitViewController.Column, line: UInt = #line) throws {
            let owner = try XCTUnwrap(split.viewController(for: column))
            func ready() -> Bool {
                split.transitionCoordinator == nil && (split.displayMode == .secondaryOnly) == (column == .secondary)
                    && holder.window != nil && holder.isDescendant(of: owner.view)
                    && holder.bounds.width > 0 && holder.bounds.width <= owner.view.bounds.width
            }
            host.settle { ready() }
            XCTAssertTrue(ready(), "search at the foot of \(column), width \(holder.bounds.width)", line: line)
            XCTAssertEqual(bars(owner), 1, "the destination owns the item", line: line)
            XCTAssertEqual(bars(split), 1, "only one bar owns the item", line: line)
            XCTAssertTrue(bar.isDescendant(of: holder), line: line)
            XCTAssertLessThanOrEqual(holder.bounds.width, owner.view.bounds.width, line: line)
            if let previous {
                XCTAssertNil(previous.customView, "an old toolbar item cannot take the field back", line: line)
            }
            previous = try XCTUnwrap(holder.item)
            XCTAssertTrue(previous?.customView === holder, line: line)
        }
        try check(.primary)
        query.wrappedValue = "Notes"
        host.settle { bar.text == "Notes" }
        for _ in 0..<2 {
            shows.wrappedValue = false
            try check(.secondary)
            XCTAssertEqual(bar.text, "Notes")
            shows.wrappedValue = true
            try check(.primary)
            XCTAssertEqual(bar.text, "Notes")
        }
    }

    /// WORDS BESIDE A TOOLBAR'S SEARCH THAT TURN INTO A BUTTON ARE A BUTTON, and words again: an item turned in place
    /// shows what it stands for now, never what it showed before.
    func testWordsBesideASearchTurnIntoAButton() throws {
        let (query, saved) = (query, State(wrappedValue: true))
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    if saved.wrappedValue { Text("Saved") } else { Button("Save") {} }
                    SearchField(query.projectedValue).id("search")
                }
                .width(340)
            }
        }
        defer { host.finish() }
        let items = {
            ((host.runtime.tree.root?.first(type: .toolbar)?.native as? UIKitElement)?.view as? UIToolbar)?.items ?? []
        }
        let words = { items().lazy.compactMap { $0.customView as? UIKitBarLabel }.first }
        let button = { items().first { $0.title == "Save" || $0.primaryAction?.title == "Save" } }
        host.settle { words() != nil }
        XCTAssertNotNil(words(), "the words")
        for _ in 0..<2 {
            saved.wrappedValue = false
            host.settle { button() != nil }
            XCTAssertNotNil(button(), "the button")
            XCTAssertNil(words(), "the button alone, not the words before it")
            saved.wrappedValue = true
            host.settle { words() != nil && button() == nil }
            XCTAssertNotNil(words(), "the words again")
            XCTAssertNil(button(), "and no button under them")
        }
    }

    /// ROOM BESIDE A TOOLBAR'S SEARCH THAT TURNS FROM FREE INTO FIXED IS FIXED, and free again.
    func testRoomBesideASearchTurnsItsKind() throws {
        let (query, fixed) = (query, State(wrappedValue: false))
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    Button("Add") {}
                    if fixed.wrappedValue { Spacer().width(20) } else { Spacer() }
                    SearchField(query.projectedValue).id("search")
                }
                .width(340)
            }
        }
        defer { host.finish() }
        let widths = {
            (((host.runtime.tree.root?.first(type: .toolbar)?.native as? UIKitElement)?.view as? UIToolbar)?.items ?? [])
                .filter { $0.customView == nil && ($0.title ?? "").isEmpty && $0.primaryAction == nil }.map(\.width)
        }
        host.settle { !widths().isEmpty }
        XCTAssertFalse(widths().contains(20), "free: \(widths())")
        for _ in 0..<2 {
            fixed.wrappedValue = true
            host.settle { widths().contains(20) }
            XCTAssertTrue(widths().contains(20), "fixed: \(widths())")
            fixed.wrappedValue = false
            host.settle { !widths().contains(20) }
            XCTAssertFalse(widths().contains(20), "free again: \(widths())")
        }
    }

    /// A SEARCH OPENED ACROSS ITS TOOLBAR TAKES A NEW POLICY AT ONCE: folding always no more, it stands a field again and the
    /// other items beside it.
    func testAnOpenedSearchTakesItsNewCollapsePolicy() throws {
        let query = State(wrappedValue: "")
        let always = State(wrappedValue: true)
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    Button("Add") {}
                    SearchField(query.projectedValue)
                        .collapses(always.wrappedValue ? .always : .automatic)
                        .id("search")
                }
                .width(500)
            }
        }
        defer { host.finish() }
        host.settle { self.search(in: host)?.holder?.standing == .folded }
        let holder = try XCTUnwrap(search(in: host)?.holder)
        let button = try XCTUnwrap(holder.subviews.compactMap { $0 as? UIButton }.first)
        button.sendActions(for: .primaryActionTriggered)
        host.settle { holder.standing == .opened }
        XCTAssertEqual(holder.standing, .opened)

        always.wrappedValue = false
        host.settle { holder.standing == .field }
        XCTAssertFalse(holder.collapses, "the open field took its new policy")
        XCTAssertEqual(holder.standing, .field, "the other items have their room again")
    }

    /// A FOOT'S SEARCH THAT ALWAYS FOLDS, HOLDING WORDS AS IT IS MADE, STANDS OPENED from the first, alone on its bar: it is
    /// composed once, never from inside its own composing.
    func testAFootSearchCanStartOpenedWithWords() throws {
        try XCTSkipIf(isPhone, "the phone uses its system search")
        query.wrappedValue = "rain"
        let host = page(.bottom, .always)
        defer { host.finish() }
        host.settle { self.search(in: host)?.holder?.standing == .opened }
        let items = try XCTUnwrap(controller(in: host)?.toolbarItems)
        XCTAssertEqual(items.count, 1, "the opened field alone")
        XCTAssertTrue(items.first?.customView === search(in: host)?.holder)
    }

    /// A BUTTON COMING BESIDE A TOOLBAR'S SEARCH LEAVES IT IN ITS ONE ITEM, the keyboard with it - and the toolbar composed
    /// anew takes the keyboard from no other field.
    func testAToolbarComposedAnewKeepsItsSearchsItem() throws {
        let query = query
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    if !query.wrappedValue.isEmpty { Button("Clear") {} }
                    SearchField(query.projectedValue).id("search")
                }
                .width(340)
            }
        }
        defer { host.finish() }
        host.settle { self.search(in: host)?.window != nil }
        let bar = try XCTUnwrap(search(in: host))
        let holder = try XCTUnwrap(bar.holder)
        let toolbar = try XCTUnwrap(
            (host.runtime.tree.root?.first(type: .toolbar)?.native as? UIKitElement)?.view as? UIToolbar)
        let searchItem = { toolbar.items?.first { $0.customView === holder } }
        let clears = { toolbar.items?.contains { $0.primaryAction?.title == "Clear" || $0.title == "Clear" } == true }
        let before = try XCTUnwrap(searchItem())
        let next = UITextField(frame: CGRect(x: 20, y: 150, width: 240, height: 44))
        try XCTUnwrap(bar.window).addSubview(next)
        defer { next.removeFromSuperview() }

        XCTAssertTrue(bar.searchTextField.becomeFirstResponder())
        bar.searchTextField.insertText("A")
        host.settle { clears() }
        XCTAssertTrue(clears(), "a button came beside it")
        XCTAssertTrue(searchItem() === before, "the search in the item it stood in")
        XCTAssertTrue(bar.searchTextField.isFirstResponder, "the keyboard its own")

        XCTAssertTrue(next.becomeFirstResponder())
        query.wrappedValue = ""
        host.settle { !clears() }
        host.settle { !next.isFirstResponder }
        XCTAssertFalse(clears())
        XCTAssertTrue(next.isFirstResponder, "the later field owns the keyboard")
        XCTAssertTrue(searchItem() === before)
    }

    /// The room a toolbar's search is given is what its other items leave in the look the toolbar wears now.
    func testTheSearchMeasuresTheLookOfItsToolbar() throws {
        let query = self.query
        let look = State(wrappedValue: BarItemLook.glass)
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    Button("Clear") {}
                    SearchField(query.projectedValue).id("search")
                }
                .barItemLook(look.projectedValue)
                .width(400)
            }
        }
        defer { host.finish() }

        host.settle { self.search(in: host)?.holder?.standing == .field }
        let holder = try XCTUnwrap(search(in: host)?.holder)

        for next in [BarItemLook.glass, .plain, .glass] {
            look.wrappedValue = next
            host.settle { holder.standsPlain == (next == .plain) }

            let clear = try XCTUnwrap(
                holder.measuring.first { $0.title == "Clear" })
            let field = try XCTUnwrap(
                holder.measuring.first { $0.customView != nil })

            XCTAssertEqual(clear.hidesSharedBackground, next == .plain,
                           "Clear was measured in another look")
            XCTAssertTrue(field.hidesSharedBackground,
                          "the field was measured on shared glass")
        }
    }
}

/// A page whose search stands on a toolbar beside a button for the words it holds: enabled by them, or come with them.
private struct SearchedPage: View {
    @Binding var query: String
    let comes: Bool
    let atTheFoot: Bool
    /// Whether the page's own bar searches by the same words.
    let second: Bool

    var body: some View {
        if atTheFoot {
            Text("Rows").toolbar(.bottom) {
                if !comes || !query.isEmpty { Button("Clear") {}.isEnabled(!query.isEmpty) }
                SearchField($query).id("search")
            }
        } else {
            VStack {
                Toolbar {
                    if !comes || !query.isEmpty { Button("Clear") {}.isEnabled(!query.isEmpty) }
                    SearchField($query).id("search")
                }
                .width(340)
            }
            .toolbar(.searchEdge) { if second { SearchField($query).id("second") } }
        }
    }
}
