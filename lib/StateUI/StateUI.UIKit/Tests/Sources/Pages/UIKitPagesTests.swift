// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
@_spi(Host) import StateUIConformance
import XCTest

/// What pages and their arrangements say on UIKit's bars and the window's scene.
@MainActor
final class UIKitPagesTests: XCTestCase {
    /// Tabs pushed onto a stack are its last place and name the window by their own title, on the bar and the
    /// scene alike - never by what they show: their pages name their tabs alone.
    @MainActor
    func testTabsOnAStackNameTheWindowByTheirOwnTitle() throws {
        let path = State(wrappedValue: [Int]())
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(path.projectedValue) {
                TitledPage(title: "Items and Cards")
            } destination: { _ in
                TabView([1, 2]) { number in TitledPage(title: "Example \(number)") }.pageTitle("ItemsView")
            }
        }
        defer { host.finish() }
        let window: UIWindow = try XCTUnwrap(host.roster.windows.first?.1.window)
        host.settle { window.windowScene?.title == "Items and Cards" }
        XCTAssertEqual(window.windowScene?.title, "Items and Cards")

        path.wrappedValue = [1]
        let pushed: () -> UIViewController? = {
            (host.runtime.tree.root.flatMap { Self.tabView(in: $0) }?.native as? UIKitElement)?.standingController
        }
        host.settle { pushed() != nil }
        host.runtime.pump.turn()
        let tabs: UIViewController = try XCTUnwrap(pushed())
        XCTAssertEqual(tabs.navigationItem.title, "ItemsView", "the bar's title")
        XCTAssertEqual(window.windowScene?.title, "ItemsView", "the scene's")
    }

    /// Pages joining on top move in as one push, however many join, and pages taken from the top move back as one
    /// pop, however many go; a page under the top replaced shows without a move.
    @MainActor
    func testSeveralPagesMoveAsOnePushOrOnePop() throws {
        let path = State(wrappedValue: [Int]())
        let host = UIKitRuntime.running {
            NavigationStack(path.projectedValue) {
                Text("Root")
            } destination: { level in
                Text("Level \(level)")
            }
        }
        defer { host.finish() }
        let stack = try XCTUnwrap(host.runtime.tree.root?.first(type: .navigationStack))
        let navigation = try XCTUnwrap((stack.native as? UIKitElement)?.controller as? UIKitNavigationController)
        host.settle { navigation.view.window != nil && navigation.transitionCoordinator == nil }

        path.wrappedValue = [1, 2]
        host.settle { navigation.viewControllers.count == 3 }
        XCTAssertNotNil(navigation.transitionCoordinator, "two pages pushed in one move")
        host.settle { navigation.transitionCoordinator == nil }

        path.wrappedValue = [3, 2]
        host.settle { navigation.viewControllers.count == 3 && navigation.topViewController != nil }
        host.runtime.pump.turn()
        XCTAssertNil(navigation.transitionCoordinator, "a page under the top replaced: no move")

        path.wrappedValue = []
        host.settle { navigation.viewControllers.count == 1 }
        XCTAssertNotNil(navigation.transitionCoordinator, "two pages popped in one move back")
        host.settle { navigation.transitionCoordinator == nil }
    }

    /// A page taken off a stack leaves nothing alive: its controller and the views it showed go once its move ends.
    @MainActor
    func testAPageTakenOffAStackLeavesNothingAlive() throws {
        let path = State(wrappedValue: [1])
        // Started in a pool of its own, as the application's run loop drains what a launch autoreleased.
        let host = autoreleasepool {
            UIKitRuntime.running {
                NavigationStack(path.projectedValue) {
                    Text("Root")
                } destination: { level in
                    TextField(State(wrappedValue: "Level \(level)").projectedValue)
                }
            }
        }
        defer { host.finish() }
        let stack = try XCTUnwrap(host.runtime.tree.root?.first(type: .navigationStack))
        let navigation = try XCTUnwrap((stack.native as? UIKitElement)?.controller as? UIKitNavigationController)
        let standing = { (count: Int) in navigation.viewControllers.count == count && navigation.transitionCoordinator == nil }
        host.settle { standing(2) }
        weak var page: UIViewController?
        weak var field: UIView?
        autoreleasepool {
            page = navigation.topViewController
            field = host.views(UIKitTextFieldView.self).first
        }
        XCTAssertNotNil(page)

        path.wrappedValue = []
        host.settle { standing(1) && page == nil }
        XCTAssertNil(page, "its controller")
        XCTAssertNil(field, "a view it showed")
    }

    /// The user's way back is not undone by a render while the page goes. The stack is told once the move ends, so a
    /// render meanwhile still describes the page going - and the stack shows it no more.
    @MainActor
    func testARenderWhileTheUserGoesBackLeavesThePageGone() throws {
        let path = State(wrappedValue: [1])
        let painted = State(wrappedValue: false)
        let host = UIKitRuntime.running {
            NavigationStack(path.projectedValue) {
                Text("Root")
            } destination: { level in
                Text("Level \(level)")
            }
            .barBackground(painted.wrappedValue ? .firebrick : .steelBlue)
        }
        defer { host.finish() }
        let stack = try XCTUnwrap(host.runtime.tree.root?.first(type: .navigationStack))
        let navigation = try XCTUnwrap((stack.native as? UIKitElement)?.controller as? UIKitNavigationController)
        host.settle { navigation.viewControllers.count == 2 && navigation.transitionCoordinator == nil }

        navigation.popViewController(animated: true)
        painted.wrappedValue = true
        host.runtime.pump.turn()
        XCTAssertEqual(navigation.viewControllers.count, 1, "the page the user took away stays away")

        host.settle { path.wrappedValue.isEmpty && navigation.transitionCoordinator == nil }
        XCTAssertEqual(path.wrappedValue, [], "the move ended: the path is shortened")
        XCTAssertEqual(navigation.viewControllers.count, 1)
    }

    /// A page with no bar over it stands clear of the window's own controls in its corner - an iPad's window - as
    /// well as of the screen's bars.
    @MainActor
    func testAPageWithNoBarStandsClearOfTheWindowsControls() throws {
        let host = UIKitRuntime.running { Text("Words at the top") }
        defer { host.finish() }
        let words = try XCTUnwrap(host.views(UIKitTextView.self).first)
        let page = try XCTUnwrap(
            (host.runtime.tree.root.flatMap { Self.first(.page, in: $0) }?.native as? UIKitElement)?.controller)
        // UIKit tells a page standing in a window already shown its corner's safe area a pass or two after its first
        // layout: the page is laid out again then, and that is what is read.
        func clearance(of view: UIView) -> CGFloat { view.edgeInsets(for: .safeArea(cornerAdaptation: .vertical)).top }
        host.settle {
            guard let window = words.window, words.bounds.width > 0 else { return false }
            return clearance(of: page.view) == clearance(of: window)
        }
        let window = try XCTUnwrap(words.window)
        let clear = window.edgeInsets(for: .safeArea(cornerAdaptation: .vertical))

        let corner = words.convert(CGPoint.zero, to: window)
        XCTAssertGreaterThanOrEqual(corner.y, clear.top, "below the window's controls")
    }

    /// The page's search on its bar is the search controller its navigation item holds, the element's view its search
    /// bar: what the user types lands on the state, the program's words stand in it, and it goes with the page.
    @MainActor
    func testTheBarsSearchIsThePagesSearchController() throws {
        let query = State(wrappedValue: "")
        let searching = State(wrappedValue: true)
        let enabled = State(wrappedValue: false)
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Found \(query.wrappedValue)").toolbar {
                    if searching.wrappedValue {
                        SearchField(query.projectedValue).placeholder("Search").isEnabled(enabled.wrappedValue).id("search")
                    }
                }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let bar = { (host.runtime.tree.root?.first(id: .named("search"))?.native as? UIKitElement)?.view as? UIKitBarSearchView }
        let item = { (host.runtime.tree.root.flatMap { Self.first(.page, in: $0) }?.native as? UIKitElement)?.controller?.navigationItem }
        host.settle { item()?.searchController != nil }
        let search = try XCTUnwrap(bar())
        XCTAssertTrue(item()?.searchController === search.controller, "the page's own search")
        XCTAssertTrue(search.controller?.searchBar === search, "its bar the element's view")
        XCTAssertEqual(search.placeholder, "Search")
        // A phone stands the search as a button in its toolbar, the bar out of sight until it is pressed.
        let takesInput = {
            search.window == nil
                ? item()?.searchBarPlacementBarButtonItem.isEnabled == true : search.searchTextField.isEnabled
        }
        XCTAssertFalse(takesInput(), "it takes no input while its element says so")
        enabled.wrappedValue = true
        host.settle { takesInput() }
        XCTAssertTrue(takesInput(), "and takes it again")

        search.text = "rain"
        search.delegate?.searchBar?(search, textDidChange: "rain")
        host.runtime.pump.turn()
        XCTAssertEqual(query.wrappedValue, "rain")

        query.wrappedValue = "snow"
        host.settle { search.text == "snow" }
        XCTAssertEqual(search.text, "snow", "the program's words")

        searching.wrappedValue = false
        host.settle { item()?.searchController == nil }
        XCTAssertNil(item()?.searchController, "gone with its declaration")
    }

    /// THE SYSTEM'S CANCEL EMPTIES THE STATE TOO: cancelling the search, UIKit empties its bar and tells the bar's
    /// delegate nothing of it - the search, ending, tells the state the words it holds.
    @MainActor
    func testCancellingTheBarsSearchEmptiesItsState() throws {
        let query = State(wrappedValue: "")
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Found \(query.wrappedValue)").toolbar { SearchField(query.projectedValue).id("search") }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let bar = { (host.runtime.tree.root?.first(id: .named("search"))?.native as? UIKitElement)?.view as? UIKitBarSearchView }
        host.settle { bar() != nil }
        let search = try XCTUnwrap(bar())
        search.text = "Ga"
        search.delegate?.searchBar?(search, textDidChange: "Ga")
        host.runtime.pump.turn()
        XCTAssertEqual(query.wrappedValue, "Ga")

        // What UIKit does as the user cancels: the bar emptied, then the controller dismissed.
        search.text = ""
        let controller = try XCTUnwrap(search.controller)
        controller.delegate?.didDismissSearchController?(controller)
        host.runtime.pump.turn()
        XCTAssertEqual(query.wrappedValue, "", "the state follows the emptied field")
    }

    /// The main menu is built again when an entry turns checked or is marked destructive, though its words stay:
    /// UIKit changes no built menu in place.
    @MainActor
    func testTheMenuBarIsBuiltAgainWhenAnEntryTurns() throws {
        let on = State(wrappedValue: false)
        let host = UIKitRuntime.running(reducesMotion: true) {
            Text("Document").menuBar { Menu("View") { MenuToggle("Grid", isOn: on.wrappedValue) }.id("view") }
        }
        defer { host.finish() }
        host.settle { !host.menuBar.isEmpty }
        let builds = host.menuBarBuildsForTesting

        on.wrappedValue = true
        host.settle { host.menuBarBuildsForTesting > builds }

        XCTAssertEqual(host.menuBarBuildsForTesting, builds + 1, "built again for the check")
    }

    /// The main menu is built again when an entry answers another element though it says the same: the page's Save
    /// standing in the place of the stack's carries the page's element in its identifier.
    @MainActor
    func testTheMenuBarIsBuiltAgainWhenAnEntryAnswersAnotherElement() throws {
        let saves = State(wrappedValue: false)
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Document").menuBar {
                    Menu("File") {
                        if saves.wrappedValue { Button("Save").id("save") }
                    }
                    .id("file")
                }
            } destination: { _ in Text("Pushed") }
            .menuBar { Menu("File") { Button("Save").id("save") }.id("file") }
        }
        defer { host.finish() }
        host.settle { !host.menuBar.isEmpty }
        let words = UIKitMenus.said(host.menuBar)
        let identified = UIKitMenus.said(host.menuBar, identified: true)

        saves.wrappedValue = true
        host.settle { UIKitMenus.said(host.menuBar, identified: true) != identified }
        XCTAssertEqual(UIKitMenus.said(host.menuBar), words, "the same words")
        XCTAssertNotEqual(UIKitMenus.said(host.menuBar, identified: true), identified, "another element's")
    }

    /// An entry stating a shortcut stands in the main menu as a key command, which UIKit shows the shortcut of and
    /// the window's root chooses the entry by, the root offering no command of its own for those keys; the main menu
    /// is built again when the shortcut changes.
    @MainActor
    func testAnEntrysShortcutStandsInTheMenuBarAsAKeyCommand() throws {
        let shifted = State(wrappedValue: false)
        let heard = Received<Int>()
        let host = UIKitRuntime.running(reducesMotion: true) {
            Text("Document").menuBar {
                Menu("File") {
                    Button("Save") { heard.values.append(1) }.keyboardShortcut("s", modifiers: shifted.wrappedValue ? [.primary, .shift] : .primary).id("save")
                }
                .id("file")
            }
        }
        defer { host.finish() }
        host.settle { !host.menuBar.isEmpty }
        func command() -> UIKeyCommand? { host.menuBar.first?.children.first as? UIKeyCommand }
        XCTAssertEqual(command().flatMap(UIKitShortcuts.shortcut(of:)), KeyboardShortcut("s"))
        let identified = UIKitMenus.said(host.menuBar, identified: true)

        shifted.wrappedValue = true
        host.settle { UIKitMenus.said(host.menuBar, identified: true) != identified }
        XCTAssertNotEqual(UIKitMenus.said(host.menuBar, identified: true), identified, "built again")
        XCTAssertEqual(command().flatMap(UIKitShortcuts.shortcut(of:)), KeyboardShortcut("s", modifiers: [.primary, .shift]))

        let root = try XCTUnwrap(host.userWindow?.rootViewController as? UIKitRootViewController)
        XCTAssertFalse(
            root.keyCommands?.contains { UIKitShortcuts.shortcut(of: $0) == KeyboardShortcut("s", modifiers: [.primary, .shift]) }
                ?? false,
            "the main menu's alone: UIKit shows no shortcut on a command another responder's overrides")
        root.chooseMenuEntry(try XCTUnwrap(command()))
        host.settle { !heard.values.isEmpty }
        XCTAssertEqual(heard.values, [1], "the entry chosen")
    }

    /// The groups a page declares stand on its navigation item as the host layer composes them: each a
    /// `UIBarButtonItemGroup` of its own - a background of its own - in reading order, a leading group beside the
    /// way back.
    @MainActor
    func testTheBarsGroupsStandAsThePageDeclaresThem() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root")
                    .toolbar {
                        ToolbarGroup {
                            Button("Save").accessibilityIdentifier("save")
                            Button("Add").accessibilityIdentifier("add")
                        }
                        Button("Filter").accessibilityIdentifier("filter").placement(at: .start)
                        Button("Home").accessibilityIdentifier("home")
                    }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let item = { (host.runtime.tree.root.flatMap { Self.first(.page, in: $0) }?.native as? UIKitElement)?.controller?.navigationItem }
        let said = { (groups: [UIBarButtonItemGroup]) in groups.map { $0.barButtonItems.map { $0.accessibilityIdentifier ?? "" } } }
        host.settle { item().map { !$0.trailingItemGroups.isEmpty } ?? false }

        let bar = try XCTUnwrap(item())
        XCTAssertEqual(said(bar.trailingItemGroups), [["save", "add"], ["home"]])
        XCTAssertEqual(said(bar.leadingItemGroups), [["filter"]])
        XCTAssertTrue(bar.leftItemsSupplementBackButton, "the leading group beside the way back")
    }

    /// An item showing its words alone stands on the bar as a button of words, no picture; behind the overflow, an
    /// entry of its menu, it keeps its picture as every entry there.
    func testAnItemShowingItsWordsAloneStandsWithoutItsPicture() throws {
        let host = UIKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root")
                    .toolbar {
                        Button {} label: { Label("Save", icon: .download) }.shows(.textOnly).accessibilityIdentifier("save")
                        Button {} label: { Label("Share", icon: .add) }.shows(.textOnly).placement(at: .overflow)
                    }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let item = { (host.runtime.tree.root.flatMap { Self.first(.page, in: $0) }?.native as? UIKitElement)?.controller?.navigationItem }
        host.settle { item().map { !$0.trailingItemGroups.isEmpty } ?? false }
        let items = try XCTUnwrap(item()).trailingItemGroups.flatMap(\.barButtonItems)
        let save = try XCTUnwrap(items.first { $0.accessibilityIdentifier == "save" })
        func actions(_ menu: UIMenu) -> [UIAction] {
            menu.children.flatMap { ($0 as? UIMenu).map(actions) ?? [$0 as? UIAction].compactMap { $0 } }
        }
        let entries = items.compactMap(\.menu).flatMap(actions)

        XCTAssertNil(save.image, "on the bar, no picture")
        XCTAssertEqual(save.title, "Save", "its words")
        XCTAssertNotNil(entries.first { $0.title == "Share" }?.image, "behind the overflow, its picture")
    }

    /// The overflow's button, a picture on the bar, is named More: UIKit's own menu of the items a narrow bar has no
    /// room for, and VoiceOver, say its title.
    @MainActor
    func testTheOverflowIsNamedMore() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").toolbar { Button("Clear").placement(at: .overflow) }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let item = { (host.runtime.tree.root.flatMap { Self.first(.page, in: $0) }?.native as? UIKitElement)?.controller?.navigationItem }
        host.settle { item().map { !$0.trailingItemGroups.isEmpty } ?? false }
        let more = try XCTUnwrap(item()?.trailingItemGroups.flatMap(\.barButtonItems).first { $0.menu != nil })

        XCTAssertEqual(more.title, CoreLink().chromeWords.more)
    }

    @MainActor
    func testToolbarSymbolsFollowTheMenuTintWhenUIKitMovesThemToMore() throws {
        for icon in [PlatformIcon.info, .home] {
            let action = UIKitToolbarAction(
                title: "Command", icon: .icon(icon), isEnabled: true, isDestructive: false,
                identifier: nil, perform: {}, element: nil)
            let item = action.barItem(tint: .white)
            let images = [item.primaryAction?.image, item.landscapeImagePhone, action.overflowEntry.image]
            for image in images {
                let symbol = try XCTUnwrap(image)
                XCTAssertTrue(symbol.isSymbolImage)
                XCTAssertEqual(symbol.renderingMode, .alwaysTemplate)
            }
        }
    }

    @MainActor
    func testPhoneMenusFollowToolbarActionsAndRefreshWithThePage() throws {
        let saves = State(wrappedValue: false)
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root")
                    .toolbar { Button("Keep").placement(at: .overflow) }
                    .menuBar {
                        Menu("File") {
                            if saves.wrappedValue { Button("Save") {} }
                            Button("Export") {}
                        }
                        .joins(.file)
                        Menu("Tools") { Button("Clear") {} }
                    }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let page = try XCTUnwrap((host.runtime.tree.root?.first(type: .page)?.native as? UIKitElement)?.controller)
        func sections() -> [UIMenu] {
            let items = page.navigationItem.trailingItemGroups.flatMap(\.barButtonItems)
            return items.compactMap(\.menu).first?.children.compactMap { $0 as? UIMenu } ?? []
        }
        host.settle { !sections().isEmpty }
        let phone = UIDevice.current.userInterfaceIdiom == .phone
        let titles = sections().map { $0.children.map(\.title) }
        XCTAssertEqual(titles, phone ? [["Keep"], ["File", "Tools"]] : [["Keep"]])
        guard phone else { return }
        func file() -> [String] {
            (sections().last?.children.first as? UIMenu)?.children.map(\.title) ?? []
        }
        XCTAssertEqual(file(), ["Export"])
        saves.wrappedValue = true
        host.settle { file().contains("Save") }
        XCTAssertEqual(file(), ["Save", "Export"])
    }

    @MainActor
    func testAStandalonePhonePageOffersItsMenusWithoutToolbarItems() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            Text("Root").menuBar { Menu("File") { Button("Export") {} } }
        }
        defer { host.finish() }
        let page = try XCTUnwrap((host.runtime.tree.root?.first(type: .page)?.native as? UIKitElement)?.controller)
        let navigation = try XCTUnwrap(page.navigationController)
        let phone = UIDevice.current.userInterfaceIdiom == .phone
        XCTAssertEqual(navigation.isNavigationBarHidden, !phone)
        XCTAssertEqual(page.navigationItem.trailingItemGroups.flatMap(\.barButtonItems).compactMap(\.menu).count, phone ? 1 : 0)
    }

    /// Groups placed behind a bar's More are sections of its menu, a line between two - on the bar over the page and
    /// on the bar at its foot.
    @MainActor
    func testGroupsBehindTheOverflowAreSectionsOfItsMenu() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root")
                    .toolbar {
                        ToolbarGroup {
                            Button("Rename")
                            Button("Move")
                        }
                        .placement(at: .overflow)
                        Button("Delete").placement(at: .overflow)
                    }
                    .toolbar(.bottom) {
                        Button("Share").placement(at: .overflow)
                        Button("Print").placement(at: .overflow)
                    }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let controller = { (host.runtime.tree.root.flatMap { Self.first(.page, in: $0) }?.native as? UIKitElement)?.controller }
        host.settle {
            controller().map { !$0.navigationItem.trailingItemGroups.isEmpty && !($0.toolbarItems ?? []).isEmpty } ?? false
        }
        let sections = { (menu: UIMenu?) in
            (menu?.children ?? []).map { entry in
                (entry as? UIMenu).map { $0.options.contains(.displayInline) ? $0.children.map(\.title) : [] } ?? []
            }
        }

        let top = try XCTUnwrap(controller()?.navigationItem.trailingItemGroups.flatMap(\.barButtonItems).first { $0.menu != nil })
        XCTAssertEqual(sections(top.menu), [["Rename", "Move"], ["Delete"]])
        let foot = try XCTUnwrap(controller()?.toolbarItems?.first { $0.identifier == UIKitBottomToolbar.moreIdentifier })
        XCTAssertEqual(sections(foot.menu), [["Share"], ["Print"]])
    }

    /// A window showing a single page presents each of its toolbars as the page declares it.
    @MainActor
    func testAWindowsSinglePageShowsAndHidesItsOwnToolbars() throws {
        let showsTop = State(wrappedValue: true), showsFoot = State(wrappedValue: true)
        let host = UIKitRuntime.running(reducesMotion: true) {
            Text("Desk")
                .toolbar { if showsTop.wrappedValue { Button("Keep layout").accessibilityIdentifier("keep") } }
                .toolbar(.bottom) { if showsFoot.wrappedValue { Text("Saved") } }
        }
        defer { host.finish() }
        let page = try XCTUnwrap((host.runtime.tree.root?.first(type: .page)?.native as? UIKitElement)?.controller)
        let navigation = try XCTUnwrap(page.navigationController, "UIKit displays a page's items through its navigation controller")
        XCTAssertTrue(navigation.topViewController === page)
        XCTAssertFalse(navigation.isNavigationBarHidden)
        XCTAssertFalse(navigation.isToolbarHidden)
        XCTAssertTrue(navigation.navigationBar.topItem?.trailingItemGroups.flatMap(\.barButtonItems).contains {
            $0.accessibilityIdentifier == "keep"
        } == true)
        let saved = try XCTUnwrap(page.toolbarItems?.compactMap { $0.customView as? UIKitBarLabel }.first)
        XCTAssertEqual(saved.words.text, "Saved")
        let window = try XCTUnwrap(navigation.view.window)
        func showsStatus(in view: UIView) -> Bool {
            guard !view.isHidden, view.alpha > 0 else { return false }
            if (view as? UILabel)?.text == "Saved" { return true }
            return view.subviews.contains { showsStatus(in: $0) }
        }
        host.settle { showsStatus(in: window) }
        XCTAssertTrue(showsStatus(in: window), "the status is visible in the window")

        showsTop.wrappedValue = false
        host.settle { navigation.isNavigationBarHidden }
        XCTAssertTrue(navigation.isNavigationBarHidden)
        XCTAssertFalse(navigation.isToolbarHidden)
        showsFoot.wrappedValue = false
        host.settle { navigation.isToolbarHidden }
        XCTAssertTrue(navigation.isToolbarHidden)
        showsTop.wrappedValue = true
        host.settle { !navigation.isNavigationBarHidden }
        XCTAssertFalse(navigation.isNavigationBarHidden)
        XCTAssertTrue(navigation.isToolbarHidden)
        XCTAssertTrue(page.navigationController === navigation)
    }

    /// WORDS ON A BAR AND THEIR PICTURE ARE ONE COLOR, the bar's words', at the top and at the foot: a picture of the
    /// platform's icons is drawn in it as a button's is, and again as the bar takes another.
    @MainActor
    func testABarsWordsAndTheirPictureAreOneColor() throws {
        let words = State(wrappedValue: Color.white)
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Root")
                    .toolbar { Label("Favorites", icon: .star) }
                    .toolbar(.bottom) { Label("Saved", icon: .star) }
            } destination: { _ in Text("Pushed") }
            .barBackground(.color(.black)).barForegroundColor(words.wrappedValue)
        }
        defer { host.finish() }
        let page = { (host.runtime.tree.root?.first(type: .page)?.native as? UIKitElement)?.controller }
        let labels = {
            ((page()?.navigationItem.trailingItemGroups.flatMap(\.barButtonItems) ?? []) + (page()?.toolbarItems ?? []))
                .compactMap { $0.customView as? UIKitBarLabel }
        }
        for color in [Color.white, .red] {
            words.wrappedValue = color
            let wanted = try XCTUnwrap(UIColor(stateUI: color.memberValue))
            host.settle { labels().count == 2 && labels()[0].words.textColor == wanted }
            XCTAssertEqual(labels().count, 2, "one on each bar")
            let top = try XCTUnwrap(labels().first)
            XCTAssertEqual(top.words.textColor, wanted)
            XCTAssertEqual(Self.drawnColor(of: top.picture), Self.components(wanted), "the picture at the top")
            let foot = try XCTUnwrap(labels().last)
            // The words' own gray there is translucent: drawn, it is a shade off, by the system's own.
            let drawn = Self.drawnColor(of: foot.picture)
            let own = Self.components(foot.words.textColor.resolvedColor(with: foot.traitCollection))
            XCTAssertTrue(
                drawn.count == own.count && zip(drawn, own).allSatisfy { abs($0 - $1) <= 8 },
                "the picture at the foot: \(drawn) for \(own)")
        }
    }

    /// The color of the most opaque pixel `picture` draws, its red, green and blue of 0 to 255.
    @MainActor
    private static func drawnColor(of picture: UIImageView) -> [Int] {
        let size = CGSize(width: 24, height: 24)
        let drawn = UIImageView(image: picture.image)
        (drawn.tintColor, drawn.frame, drawn.contentMode) = (picture.tintColor, CGRect(origin: .zero, size: size), .scaleAspectFit)
        drawn.overrideUserInterfaceStyle = picture.traitCollection.userInterfaceStyle
        var pixels = [UInt8](repeating: 0, count: 24 * 24 * 4)
        pixels.withUnsafeMutableBytes { bytes in
            guard let context = CGContext(
                data: bytes.baseAddress, width: 24, height: 24, bitsPerComponent: 8, bytesPerRow: 96,
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return }
            drawn.layer.render(in: context)
        }
        let best = stride(from: 0, to: pixels.count, by: 4).max { pixels[$0 + 3] < pixels[$1 + 3] } ?? 0
        let alpha = max(1, Double(pixels[best + 3]))
        return (0..<3).map { Int((Double(pixels[best + $0]) * 255 / alpha / 5).rounded()) * 5 }
    }

    private static func components(_ color: UIColor) -> [Int] {
        var (red, green, blue, alpha): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return [red, green, blue].map { Int(($0 * 255 / 5).rounded()) * 5 }
    }

    /// THE FOOT'S BUTTONS ARE UIKIT'S OWN: on a phone and a tablet the bar at a page's foot stands its actions as
    /// UIKit's bar button items - no view of StateUI's in their place, its glass UIKit's - a desktop's bare foot being
    /// another platform's.
    @MainActor
    func testTheFootsButtonsAreUIKitsOwn() throws {
        let host = UIKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").toolbar(.bottom) {
                    ToolbarGroup {
                        Button(label: { Label("Bold", icon: .share) })
                        Button("Italic")
                    }
                    Button("Save") {}.menu { Button("Save as") }
                }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let controller = { (host.runtime.tree.root.flatMap { Self.first(.page, in: $0) }?.native as? UIKitElement)?.controller }
        host.settle { (controller()?.toolbarItems ?? []).contains { $0.title == "Italic" } }
        let actions = (controller()?.toolbarItems ?? []).filter { $0.title != nil || $0.image != nil }

        XCTAssertEqual(actions.count, 3, "Bold, Italic, Save")
        for item in actions {
            XCTAssertNil(item.customView, "\(item.title ?? "?") UIKit's own item")
            XCTAssertFalse(item.hidesSharedBackground, "\(item.title ?? "?") on UIKit's glass")
        }
    }

    /// A bar's buttons - an action, and one holding a menu - let go of their elements as the bar drops them: the action
    /// UIKit was handed, which the element keeps, holds neither the element nor its menu's entries.
    @MainActor
    func testABarsButtonsLeaveNothingAlive() throws {
        let shown = State(wrappedValue: true)
        weak var action: MountedElement?
        weak var withMenu: MountedElement?
        weak var actionNative: UIKitElement?
        weak var withMenuNative: UIKitElement?
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").toolbar {
                    if shown.wrappedValue {
                        Button("Add")
                        Button("Save") {}.menu { Button("Save as") }
                    }
                }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let item = { (host.runtime.tree.root.flatMap { Self.first(.page, in: $0) }?.native as? UIKitElement)?.controller?.navigationItem }
        host.settle { item().map { $0.trailingItemGroups.flatMap(\.barButtonItems).count == 2 } ?? false }
        autoreleasepool {
            let buttons = host.runtime.tree.root.map { Self.all(.toolbarButton, in: $0) } ?? []
            XCTAssertEqual(buttons.count, 2)
            (action, withMenu) = (buttons.first, buttons.last)
            (actionNative, withMenuNative) = (action?.native as? UIKitElement, withMenu?.native as? UIKitElement)

            shown.wrappedValue = false
            host.settle { item()?.trailingItemGroups.flatMap(\.barButtonItems).isEmpty ?? false }
        }
        let settled = Date(timeIntervalSinceNow: 0.3)
        while Date() < settled { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.02)) }

        XCTAssertNil(action, "the action's element")
        XCTAssertNil(withMenu, "the element of the button holding a menu")
        XCTAssertNil(actionNative, "the action's UIKit element")
        XCTAssertNil(withMenuNative, "the UIKit element of the button holding a menu")
    }

    /// On a painted bar an action wears the bar's words' color, and one that destroys something stays red.
    @MainActor
    func testADestructiveActionStaysRedOnAPaintedBar() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").toolbar {
                    Button("Save").accessibilityIdentifier("save")
                    Button("Delete").role(.destructive).accessibilityIdentifier("delete")
                }
            } destination: { _ in Text("Pushed") }
            .barBackground(Color(red: 0, green: 0, blue: 128))
        }
        defer { host.finish() }
        let item = { (host.runtime.tree.root.flatMap { Self.first(.page, in: $0) }?.native as? UIKitElement)?.controller?.navigationItem }
        host.settle { item().map { !$0.trailingItemGroups.isEmpty } ?? false }
        let items = try XCTUnwrap(item()).trailingItemGroups.flatMap(\.barButtonItems)
        let tint = { (id: String) in items.first { $0.accessibilityIdentifier == id }?.tintColor }

        XCTAssertEqual(tint("delete"), .systemRed, "the destructive one red")
        var white: CGFloat = -1
        XCTAssertTrue(tint("save")?.getWhite(&white, alpha: nil) == true)
        XCTAssertEqual(white, 1, accuracy: 0.01, "the other in the bar's words, light on navy")
    }

    /// A bar whose actions say what they said keeps its buttons as the page's title or the bar's color moves - a
    /// letter typed in a field on the bar, a frame of a color traveling - recolored, never made again.
    @MainActor
    func testABarKeepsItsButtonsWhileItsActionsSayTheSame() throws {
        let title = State(wrappedValue: "One")
        let dark = State(wrappedValue: true)
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle(title.wrappedValue).toolbar {
                    Button("Save").accessibilityIdentifier("save")
                }
            } destination: { _ in Text("Pushed") }
            .barBackground(dark.wrappedValue ? Color(red: 0, green: 0, blue: 128) : Color(red: 255, green: 230, blue: 0))
        }
        defer { host.finish() }
        let item = { (host.runtime.tree.root.flatMap { Self.first(.page, in: $0) }?.native as? UIKitElement)?.controller?.navigationItem }
        host.settle { item().map { !$0.trailingItemGroups.isEmpty } ?? false }
        let save = try XCTUnwrap(item()?.trailingItemGroups.first?.barButtonItems.first)

        title.wrappedValue = "Two"
        host.settle { item()?.title == "Two" }
        XCTAssertTrue(item()?.trailingItemGroups.first?.barButtonItems.first === save, "kept as the title moved")

        dark.wrappedValue = false
        var white: CGFloat = 1
        host.settle { save.tintColor?.getWhite(&white, alpha: nil) == true && white < 0.5 }
        XCTAssertTrue(item()?.trailingItemGroups.first?.barButtonItems.first === save, "kept as the color moved")
        XCTAssertLessThan(white, 0.5, "and recolored, dark on yellow")
    }

    /// Words on a bar the tree paints stand light on a dark bar and dark on a light one, where the tree writes no
    /// color for them (`BandTextColor`).
    @MainActor
    func testWordsOnAPaintedBarFollowHowDarkItIs() throws {
        let dark = State(wrappedValue: true)
        let (navy, yellow) = (Color(red: 0, green: 0, blue: 128), Color(red: 255, green: 230, blue: 0))
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                TitledPage(title: "Root")
            } destination: { _ in Text("Pushed") }
                .barBackground(dark.wrappedValue ? navy : yellow)
        }
        defer { host.finish() }
        let page = { (host.runtime.tree.root.flatMap { Self.first(.page, in: $0) }?.native as? UIKitElement)?.controller }
        let words = { () -> CGFloat? in
            let color = page()?.navigationItem.standardAppearance?.titleTextAttributes[.foregroundColor] as? UIColor
            var white: CGFloat = -1
            return color?.getWhite(&white, alpha: nil) == true ? white : nil
        }
        host.settle { words() != nil }
        XCTAssertEqual(words() ?? -1, 1, accuracy: 0.01, "light on navy")

        dark.wrappedValue = false
        host.settle { (words() ?? 1) < 0.01 }
        XCTAssertEqual(words() ?? -1, 0, accuracy: 0.01, "dark on yellow")
    }

    /// A tab the user selects from UIKit's More list - a phone offers six and more so - is the tab selected: the
    /// selection follows it.
    @MainActor
    func testATabSelectedFromTheMoreListIsSelected() throws {
        let tab = State(wrappedValue: 0)
        let host = UIKitRuntime.running(reducesMotion: true) {
            TabView(0..<7) { number in Text("Tab \(number)").pageTitle("Tab \(number)") }.selection(tab.projectedValue)
        }
        defer { host.finish() }
        let element = host.runtime.tree.root.flatMap { Self.first(.tabView, in: $0) }
        let tabs = try XCTUnwrap((element?.native as? UIKitElement)?.controller as? UIKitTabBarController)
        guard tabs.traitCollection.horizontalSizeClass == .compact else { throw XCTSkip("an iPad shows every tab") }
        let seventh = try XCTUnwrap(tabs.viewControllers?.last)

        // As the More list does when the user picks a tab in it.
        tabs.selectedViewController = tabs.moreNavigationController
        tabs.moreNavigationController.pushViewController(seventh, animated: false)
        host.settle { tab.wrappedValue == 6 }

        XCTAssertEqual(tab.wrappedValue, 6)
    }

    /// A tab asked for past every whole number a host holds - a number past `Int` - names none: the first shows.
    @MainActor
    func testATabPastEveryWholeNumberNamesNone() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            TabView([0, 1]) { Text("\($0)").pageTitle("Tab \($0)") }.setValue(TabViewContract.selectedTab, Int.max)
        }
        defer { host.finish() }
        let element = host.runtime.tree.root.flatMap { Self.first(.tabView, in: $0) }
        let tabs = try XCTUnwrap((element?.native as? UIKitElement)?.controller as? UIKitTabBarController)
        XCTAssertEqual(tabs.selectedIndex, 0)
    }

    /// A tab bar wears the words' color of the bar on its path as it changes - written on the stack it stands in, so
    /// the tabbed view itself changes nothing - in every layout it lays its tabs in.
    @MainActor
    func testATabBarFollowsTheBarsWordsOnItsPath() throws {
        let white = State(wrappedValue: false)
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                TabView([0, 1]) { Text("\($0)").pageTitle("Tab \($0)") }
            } destination: { _ in Text("Pushed") }
                .barForegroundColor(white.wrappedValue ? .white : .black)
        }
        defer { host.finish() }
        let tabs = { (host.runtime.tree.root.flatMap { Self.first(.tabView, in: $0) }?.native as? UIKitElement)?.controller }
        let words = { () -> CGFloat? in
            let bar = (tabs() as? UITabBarController)?.tabBar.standardAppearance
            let color = bar?.stackedLayoutAppearance.selected.titleTextAttributes[.foregroundColor] as? UIColor
            var shade: CGFloat = -1
            return color?.getWhite(&shade, alpha: nil) == true ? shade : nil
        }
        host.settle { words() != nil }
        XCTAssertEqual(words() ?? -1, 0, accuracy: 0.01, "black")

        white.wrappedValue = true
        host.settle { (words() ?? 0) > 0.99 }
        XCTAssertEqual(words() ?? -1, 1, accuracy: 0.01, "white, the stack's words changed")

        // The same in every layout of the bar: a phone turned and an iPad lay their tabs inline.
        let bar = try XCTUnwrap((tabs() as? UITabBarController)?.tabBar.standardAppearance)
        for layout in [bar.inlineLayoutAppearance, bar.compactInlineLayoutAppearance] {
            XCTAssertEqual(layout.selected.iconColor, bar.stackedLayoutAppearance.selected.iconColor)
            XCTAssertEqual(
                layout.selected.titleTextAttributes[.foregroundColor] as? UIColor,
                bar.stackedLayoutAppearance.selected.titleTextAttributes[.foregroundColor] as? UIColor)
        }
    }

    /// A clear bar is UIKit's transparent bar: nothing under it, and no line between it and the page.
    @MainActor
    func testAClearBarDrawsNoLineUnderIt() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                TitledPage(title: "Root")
            } destination: { _ in Text("Pushed") }
                .barBackground(.transparent)
        }
        defer { host.finish() }
        let page = { (host.runtime.tree.root.flatMap { Self.first(.page, in: $0) }?.native as? UIKitElement)?.controller }
        host.settle { page()?.navigationItem.standardAppearance != nil }
        let appearance = try XCTUnwrap(page()?.navigationItem.standardAppearance)

        var alpha: CGFloat = 0
        appearance.shadowColor?.getWhite(nil, alpha: &alpha)
        XCTAssertEqual(alpha, 0, "no line under the bar")
        appearance.backgroundColor?.getWhite(nil, alpha: &alpha)
        XCTAssertEqual(alpha, 0, "nothing under it")
    }

    /// A page's content stands clear of the bars and the notch, but where it lets itself under them it reaches the
    /// screen's edge; the page's background stands behind the bars either way.
    @MainActor
    func testAPagesContentReachesUnderTheBarsWhereItSaysSo() throws {
        let under = State(wrappedValue: false)
        let host = UIKitRuntime.running {
            ZStack {}.ignoresSafeArea(under.wrappedValue ? .all : [])
        }
        defer { host.finish() }
        let page = { (host.runtime.tree.root.flatMap { Self.first(.page, in: $0) }?.native as? UIKitElement) }
        let controller = try XCTUnwrap(page()?.controller)
        host.settle { controller.view.safeAreaInsets.top > 0 }
        let top = controller.view.safeAreaInsets.top
        XCTAssertGreaterThan(top, 0, "the phone has a notch")
        XCTAssertEqual(try XCTUnwrap(page()?.view).frame.minY, top, "clear of the notch")

        under.wrappedValue = true
        host.settle { page()?.view?.frame.minY == 0 }
        XCTAssertEqual(try XCTUnwrap(page()?.view).frame.minY, 0, "under it")
    }

    /// A stack's bar is part of the safe area of the page under it: the page's content stands clear of it, and where
    /// it lets itself under the bars it reaches the screen's top edge, under the bar.
    @MainActor
    func testAPagesContentReachesUnderAStacksBarWhereItSaysSo() throws {
        let under = State(wrappedValue: false)
        let host = UIKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                ZStack {}.ignoresSafeArea(under.wrappedValue ? .all : []).pageTitle("Under the bar")
            } destination: { _ in Text("Next") }
        }
        defer { host.finish() }
        let page = { (host.runtime.tree.root.flatMap { Self.first(.page, in: $0) }?.native as? UIKitElement) }
        let controller = try XCTUnwrap(page()?.controller)
        let bar = try XCTUnwrap(controller.navigationController?.navigationBar)
        host.settle { bar.window != nil && (page()?.view?.frame.minY ?? 0) > 0 }
        let below = Double(controller.view.convert(bar.bounds, from: bar).maxY)
        let standing = Double(try XCTUnwrap(page()?.view?.frame.minY))
        XCTAssertEqual(standing, below, accuracy: 0.5, "clear of the bar")

        under.wrappedValue = true
        host.settle { page()?.view?.frame.minY == 0 }
        XCTAssertEqual(try XCTUnwrap(page()?.view).frame.minY, 0, "under it")
    }

    /// A page's scroller let under a stack's bar scrolls under it and keeps the bar's depth clear at its start, so
    /// its first row stands clear of the bar at the offset the tree calls nothing.
    @MainActor
    func testAPagesScrollerUnderTheBarKeepsItsFirstRowClear() throws {
        let offset = State(wrappedValue: Point(x: 0, y: 0))
        let host = UIKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Grid { ScrollView { Text("rows").height(2000) }.scrollOffset(offset.projectedValue) }
                    .ignoresSafeArea(.all)
                    .pageTitle("Rows")
            } destination: { _ in Text("Next") }
        }
        defer { host.finish() }
        let scroller = { host.views(UIKitScrollView.self).first?.scroller }
        host.settle { (scroller()?.contentInset.top ?? 0) > 0 }
        let top = Double(try XCTUnwrap(scroller()).contentInset.top)
        XCTAssertGreaterThan(top, 0, "the bar's depth kept clear")
        let start = Double(try XCTUnwrap(scroller()?.contentOffset.y))
        XCTAssertEqual(start, -top, accuracy: 0.5, "its first row clear of the bar")
        XCTAssertEqual(offset.wrappedValue, Point(x: 0, y: 0), "where the tree calls nothing")

        offset.wrappedValue = Point(x: 0, y: 100)
        host.settle { abs(Double(scroller()?.contentOffset.y ?? 0) - (100 - top)) < 0.5 }
        let moved = Double(try XCTUnwrap(scroller()?.contentOffset.y))
        XCTAssertEqual(moved, 100 - top, accuracy: 0.5, "counted from its first row")
    }

    /// A page's scroller let under the strip at its bottom scrolls under the home indicator and keeps the strip
    /// clear at its end, so its last row scrolls out from under it; one standing clear of the strip keeps nothing.
    @MainActor
    func testAPagesScrollerUnderTheHomeIndicatorKeepsItClearAtItsEnd() throws {
        let under = State(wrappedValue: true)
        let host = UIKitRuntime.running {
            Grid { ScrollView { Text("rows") } }
                .ignoresSafeArea(under.wrappedValue ? .bottom : [])
        }
        defer { host.finish() }
        let scroller = { host.views(UIKitScrollView.self).first?.scroller }
        let page = { (host.runtime.tree.root.flatMap { Self.first(.page, in: $0) }?.native as? UIKitElement) }
        let controller = try XCTUnwrap(page()?.controller)
        host.settle { controller.view.safeAreaInsets.bottom > 0 && (scroller()?.contentInset.bottom ?? 0) > 0 }
        let strip = controller.view.safeAreaInsets.bottom
        XCTAssertGreaterThan(strip, 0, "the phone has a home indicator")
        XCTAssertEqual(try XCTUnwrap(scroller()).contentInset.bottom, strip, "the strip kept clear at its end")
        XCTAssertEqual(try XCTUnwrap(scroller()).contentInset.top, 0, "its start as it is")

        under.wrappedValue = false
        host.settle { scroller()?.contentInset.bottom == 0 }
        XCTAssertEqual(try XCTUnwrap(scroller()).contentInset.bottom, 0, "clear of the strip, nothing to keep")
    }

    /// A page's background stands behind the whole screen, the strip under the home indicator and the bars
    /// included - never the system's white there.
    @MainActor
    func testAPagesBackgroundStandsBehindTheWholeScreen() throws {
        let host = UIKitRuntime.running { PaintedPage() }
        defer { host.finish() }
        let page = { (host.runtime.tree.root.flatMap { Self.first(.page, in: $0) }?.native as? UIKitElement) }
        let controller = try XCTUnwrap(page()?.controller)
        host.settle { controller.view.backgroundColor != .systemBackground }
        var (red, green, blue): (CGFloat, CGFloat, CGFloat) = (0, 0, 0)
        controller.view.backgroundColor?.getRed(&red, green: &green, blue: &blue, alpha: nil)
        XCTAssertEqual([red, green, blue].map { Int(($0 * 255).rounded()) }, [247, 245, 252])
    }

    /// A page that paints no background of its own shows its window's: a UIKit window shows only through its
    /// pages, each controller's view opaque.
    @MainActor
    func testAPageWithNoBackgroundShowsItsWindows() throws {
        let host = UIKitRuntime.running { WindowPaintedPage() }
        defer { host.finish() }
        let page = { (host.runtime.tree.root.flatMap { Self.first(.page, in: $0) }?.native as? UIKitElement) }
        let controller = try XCTUnwrap(page()?.controller)
        host.settle { controller.view.backgroundColor != .systemBackground }
        var (red, green, blue): (CGFloat, CGFloat, CGFloat) = (0, 0, 0)
        controller.view.backgroundColor?.getRed(&red, green: &green, blue: &blue, alpha: nil)
        XCTAssertEqual([red, green, blue].map { Int(($0 * 255).rounded()) }, [81, 43, 212], "the window's color")
    }

    /// The first tabbed view in `element`'s tree.
    @MainActor
    private static func tabView(in element: MountedElement) -> MountedElement? {
        first(.tabView, in: element)
    }

    /// The first element of `type` in `element`'s tree.
    @MainActor
    private static func first(_ type: NodeType, in element: MountedElement) -> MountedElement? {
        element.type == type ? element : element.children.lazy.compactMap { first(type, in: $0) }.first
    }

    /// Every element of `type` in `element`'s tree, in order.
    @MainActor
    private static func all(_ type: NodeType, in element: MountedElement) -> [MountedElement] {
        (element.type == type ? [element] : []) + element.children.flatMap { all(type, in: $0) }
    }

    /// ROWS THAT COME IN PLACE OF WORDS KEEP THE BAR CLEAR, as rows there from the start do.
    @MainActor
    func testRowsThatComeInPlaceOfWordsKeepTheBarClear() throws {
        let loaded = State(wrappedValue: false)
        let host = UIKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Grid { if loaded.wrappedValue { ScrollView { Text("rows").height(2000) } } else { Text("Loading") } }
                    .ignoresSafeArea(.all)
                    .pageTitle("Rows")
            } destination: { _ in Text("Next") }
        }
        defer { host.finish() }
        let page = { (host.runtime.tree.root.flatMap { Self.first(.page, in: $0) }?.native as? UIKitElement) }
        host.settle { page()?.view?.window != nil && (page()?.controller?.view.safeAreaInsets.top ?? 0) > 0 }
        loaded.wrappedValue = true
        let scroller = { host.views(UIKitScrollView.self).first?.scroller }
        host.settle { (scroller()?.contentInset.top ?? 0) > 0 }
        XCTAssertGreaterThan(try XCTUnwrap(scroller()).contentInset.top, 0, "the bar's depth kept clear")
    }

    /// A GRADIENT ON THE BAR OF A COLUMN'S PAGE IN NO STACK IS DRAWN AS WIDE AS THE BAR: as the window takes another
    /// width it is drawn again.
    func testAColumnsPagesBarDrawsItsGradientAsWideAsItStands() throws {
        let stops = [GradientStop(.red, 0), GradientStop(.blue, 1)]
        let host = UIKitRuntime.running(reducesMotion: true) {
            SidebarView { Text("Menu") } detail: { Text("Desk").id("desk").pageTitle("Desk") }
                .barBackground(.gradient(.linearGradient(stops, from: Point(x: 0, y: 0.5), to: Point(x: 1, y: 0.5))))
        }
        defer { host.finish() }
        let desk = { (host.runtime.tree.root?.first(id: .named("desk"))?.enclosing(type: .page)?.native as? UIKitElement)?.controller }
        let widths = { () -> (drawn: CGFloat, bar: CGFloat) in
            (desk()?.navigationItem.standardAppearance?.backgroundImage?.size.width ?? 0,
             desk()?.navigationController?.navigationBar.bounds.width ?? -1)
        }
        host.settle { widths().drawn == widths().bar }
        XCTAssertEqual(widths().drawn, widths().bar)
        let (window, before) = (try XCTUnwrap(desk()?.view.window), widths().bar)
        window.frame.size.width -= 100
        host.settle { widths().bar != before && widths().drawn == widths().bar }
        XCTAssertNotEqual(widths().bar, before)
        XCTAssertEqual(widths().drawn, widths().bar, "the window narrower")
    }

    /// THE ROOM BESIDE A STACK'S PAGES IS THEIR GROUND: under an inset around it in a sheet stands the window's color, as
    /// under the pages - or the stack's own background - and never the system's own sheet.
    @MainActor
    func testAnInsetAroundASheetsStackStandsOnItsPagesGround() throws {
        for own in [nil, Color(hex: 0x204060)] {
            let host = UIKitRuntime.running(reducesMotion: true) { PaintedWindowsSheet(own: own) }
            defer { host.finish() }
            let field = { (host.runtime.tree.root?.first(id: .named("field"))?.native as? UIKitElement)?.view }
            let stack = { (host.runtime.tree.root?.first(type: .navigationStack)?.native as? UIKitElement)?.controller }
            host.settle { field()?.window != nil && stack()?.parent?.view.window != nil }
            let beside = try XCTUnwrap(stack()?.parent?.view, "the frame around the stack")
            XCTAssertTrue(try XCTUnwrap(field()).isDescendant(of: beside))
            let wanted = try XCTUnwrap(UIColor(stateUI: (own ?? Color(hex: 0x512BD4)).memberValue))
            host.settle { beside.backgroundColor == wanted }
            XCTAssertEqual(beside.backgroundColor, wanted, "its own \(String(describing: own))")
        }
    }

    /// THE GROUND UNDER A STACK'S INSET FOLLOWS THE TABS HOLDING IT: their background turned, the room beside the stack's
    /// pages turns with the pages.
    @MainActor
    func testTheGroundUnderAnInsetFollowsTheTabsAround() throws {
        let ground = State(wrappedValue: Color(hex: 0x204060))
        let host = UIKitRuntime.running(reducesMotion: true) {
            TabView([0]) { _ in
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) { Text("Stop") } destination: { _ in Text("Next") }
                    .safeAreaInset(edge: .bottom) { Text("Around").id("around") }
            }
            .background(ground.wrappedValue)
        }
        defer { host.finish() }
        let stack = { (host.runtime.tree.root?.first(type: .navigationStack)?.native as? UIKitElement)?.controller }
        for color in [Color(hex: 0x204060), Color(hex: 0x602040)] {
            ground.wrappedValue = color
            let wanted = try XCTUnwrap(UIColor(stateUI: color.memberValue))
            host.settle { stack()?.parent?.view.backgroundColor == wanted }
            XCTAssertEqual(stack()?.parent?.view.backgroundColor, wanted)
        }
    }

    /// THE GROUND UNDER A SHEET'S INSET FOLLOWS THE STACK PRESENTING IT, as the sheet's pages do.
    @MainActor
    func testASheetsInsetFollowsItsPresentingStacksGround() throws {
        let color = State(wrappedValue: Color(hex: 0x204060))
        let visible = State(wrappedValue: true)
        let outer = State(wrappedValue: [Int]())
        let inner = State(wrappedValue: [Int]())
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(outer.projectedValue) {
                Text("Behind")
            } destination: { _ in Text("Next") }
            .background(color.wrappedValue)
            .sheet(isPresented: visible.projectedValue) {
                NavigationStack(inner.projectedValue) {
                    Text("Inside")
                } destination: { _ in Text("Next") }
                .safeAreaInset(edge: .bottom) {
                    Text("Player").height(40).id("player")
                }
            }
        }
        defer { host.finish() }
        let player = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("player")))
        let stack = try XCTUnwrap(player.enclosing(type: .navigationStack))
        let controller = try XCTUnwrap((stack.native as? UIKitElement)?.controller)
        host.settle { controller.parent?.view.window != nil }
        let frame = try XCTUnwrap(controller.parent?.view)

        color.wrappedValue = Color(hex: 0x602040)
        let wanted = try XCTUnwrap(UIColor(stateUI: color.wrappedValue.memberValue))
        host.settle { frame.backgroundColor == wanted }
        XCTAssertEqual(frame.backgroundColor, wanted, "the sheet's band follows its pages")
    }

    /// A PAGE OPENED FROM THE MORE LIST SHOWS ITS OWN BARS: its tabs stand on none, and UIKit's list stands it on its own
    /// stack, where it stays as the tabs are described again.
    @MainActor
    func testAPageOpenedFromTheMoreListShowsItsBar() throws {
        let name = State(wrappedValue: "Tab")
        let host = UIKitRuntime.running(reducesMotion: true) {
            TabView(0..<7) { number in
                Text("Tab \(number)").pageTitle("\(name.wrappedValue) \(number)")
                    .toolbar { Button("Share") {} }
                    .toolbar(.bottom) { Button("Reply") {} }
            }
        }
        defer { host.finish() }
        let element = host.runtime.tree.root.flatMap { Self.first(.tabView, in: $0) }
        let tabs = try XCTUnwrap((element?.native as? UIKitElement)?.controller as? UIKitTabBarController)
        guard tabs.traitCollection.horizontalSizeClass == .compact else { throw XCTSkip("an iPad shows every tab") }
        let seventh = try XCTUnwrap(tabs.viewControllers?.last)

        tabs.selectedViewController = tabs.moreNavigationController
        tabs.moreNavigationController.pushViewController(seventh, animated: false)
        host.settle { tabs.selection.selected == 6 }
        let more = tabs.moreNavigationController
        for title in ["Tab", "Page"] {
            name.wrappedValue = title
            host.settle { more.topViewController?.navigationItem.title == "\(title) 6" }
            let page = try XCTUnwrap(more.topViewController)
            XCTAssertEqual(page.navigationItem.title, "\(title) 6", "its title on the More list's bar")
            XCTAssertFalse(page.navigationItem.trailingItemGroups.isEmpty, "and its action")
            XCTAssertFalse(more.isNavigationBarHidden)
            XCTAssertFalse(more.isToolbarHidden, "and the bar at its foot")
        }

        more.popToRootViewController(animated: false)
        host.settle { more.isToolbarHidden }
        XCTAssertTrue(more.isToolbarHidden, "the list itself has none")
    }

    /// THE GROUND UNDER AN INSET FOLLOWS THE STACK AROUND IT WITH NO PAGE BETWEEN: tabs that hold none yet.
    @MainActor
    func testAnEmptyTabsInsetFollowsItsStacksGround() throws {
        let color = State(wrappedValue: Color(hex: 0x204060))
        let path = State(wrappedValue: [Int]())
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(path.projectedValue) {
                TabView([Int]()) { number in
                    Text("Tab \(number)")
                }
                .safeAreaInset(edge: .bottom) {
                    Text("Status").height(40).id("status")
                }
            } destination: { _ in Text("Next") }
            .background(color.wrappedValue)
        }
        defer { host.finish() }

        let tabs = try XCTUnwrap(
            host.runtime.tree.root?.first(type: .tabView)?.native as? UIKitElement)
        let frame = try XCTUnwrap(tabs.container?.view)
        host.settle { frame.window != nil }
        XCTAssertNotNil(frame.window)

        color.wrappedValue = Color(hex: 0x602040)
        let wanted = try XCTUnwrap(UIColor(stateUI: color.wrappedValue.memberValue))
        host.settle { frame.backgroundColor == wanted }
        XCTAssertEqual(frame.backgroundColor, wanted,
                       "an inset needs no tab to follow its ground")
    }

    /// A PAGE OF TABS IN A TAB HAS ITS BARS TOO: it stands alone however deep the tabs, and what it declares is on them.
    @MainActor
    func testAPageOfTabsInATabShowsItsBars() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            TabView([0]) { _ in
                TabView([0, 1]) { number in
                    Text("Inner \(number)").pageTitle("Inner \(number)")
                        .toolbar { Button("Share") {} }
                        .toolbar(.bottom) { Button("Reply") {} }
                }
            }
        }
        defer { host.finish() }
        let page = try XCTUnwrap(host.runtime.tree.root.flatMap { Self.first(.page, in: $0) })
        let controller = try XCTUnwrap((page.native as? UIKitElement)?.controller)
        host.settle { controller.navigationController?.isNavigationBarHidden == false }
        let navigation = try XCTUnwrap(controller.navigationController)

        XCTAssertFalse(navigation.isNavigationBarHidden)
        XCTAssertFalse(controller.navigationItem.trailingItemGroups.isEmpty, "an empty bar stands over the page")
        XCTAssertFalse(navigation.isToolbarHidden, "and the bar at its foot")
    }

    /// A STACK OPENED FROM THE MORE LIST STAYS THERE as it is described again: it stands there in its frame, its pages its own.
    @MainActor
    func testAStackOpenedFromTheMoreListStaysThere() throws {
        let (name, path) = (State(wrappedValue: "Tab"), State(wrappedValue: [Int]()))
        let host = UIKitRuntime.running(reducesMotion: true) {
            TabView(0..<7) { number in
                NavigationStack(path.projectedValue) {
                    Text("Root").pageTitle("\(name.wrappedValue) \(number)")
                } destination: { _ in Text("Next") }
            }
        }
        defer { host.finish() }
        let element = host.runtime.tree.root.flatMap { Self.first(.tabView, in: $0) }
        let tabs = try XCTUnwrap((element?.native as? UIKitElement)?.controller as? UIKitTabBarController)
        guard tabs.traitCollection.horizontalSizeClass == .compact else { throw XCTSkip("an iPad shows every tab") }
        let seventh = try XCTUnwrap(tabs.viewControllers?.last)
        let stack = try XCTUnwrap(seventh.children.first as? UIKitNavigationController)
        let more = tabs.moreNavigationController

        tabs.selectedViewController = more
        more.pushViewController(seventh, animated: false)
        host.settle { tabs.selection.selected == 6 }
        name.wrappedValue = "Page"
        host.settle { stack.topViewController?.navigationItem.title == "Page 6" }

        XCTAssertEqual(stack.topViewController?.navigationItem.title, "Page 6")
        XCTAssertIdentical(more.topViewController, seventh, "the stack is still on the More list's")
    }

    /// A PAGE THE MORE LIST SHOWS GOES BACK INTO ITS TAB where the tabs grow few enough for the bar to hold them all.
    @MainActor
    func testAPageOnTheMoreListComesBackAsTheTabsGrowFew() throws {
        let numbers = State(wrappedValue: Array(0..<7))
        let host = UIKitRuntime.running(reducesMotion: true) {
            TabView(numbers.wrappedValue) { number in
                Text("Tab \(number)").pageTitle("Tab \(number)").toolbar { Button("Share") {} }
            }
        }
        defer { host.finish() }
        let element = host.runtime.tree.root.flatMap { Self.first(.tabView, in: $0) }
        let tabs = try XCTUnwrap((element?.native as? UIKitElement)?.controller as? UIKitTabBarController)
        guard tabs.traitCollection.horizontalSizeClass == .compact else { throw XCTSkip("an iPad shows every tab") }
        let seventh = try XCTUnwrap(tabs.viewControllers?.last as? UINavigationController)
        let more = tabs.moreNavigationController
        tabs.selectedViewController = more
        more.pushViewController(seventh, animated: false)
        host.settle { tabs.selection.selected == 6 }
        let page = try XCTUnwrap(more.topViewController)

        numbers.wrappedValue = [0, 1, 2, 6]
        host.settle { tabs.viewControllers?.count == 4 && seventh.viewControllers.first === page && page.view.window != nil }

        XCTAssertIdentical(tabs.selectedViewController, seventh, "its tab is shown")
        XCTAssertIdentical(seventh.viewControllers.first, page, "with the page in it")
        XCTAssertNotNil(page.view.window)
        XCTAssertFalse(seventh.isNavigationBarHidden)
    }

    /// A TAB TAKEN AWAY WHILE THE MORE LIST SHOWS ONE HAS NO PARENT AND NO PLACE LEFT, a page alone or a stack in its frame,
    /// some tabs staying, none, or others come: UIKit keeps the parent of a tab taken off the list, and one that outlived it
    /// would be let go into nothing.
    @MainActor
    func testATabTakenOffTheMoreListHasNoParentLeft() throws {
        for (stacked, lefts) in [
            (false, [[0, 1, 2, 3, 4, 5], [0, 1, 2, 3]]), (true, [[0, 1, 2, 3, 4, 5], [0, 1, 2, 3]]),
            (false, [[], [7, 8]]), (true, [[], [7, 8]]),
        ] {
            let (numbers, path) = (State(wrappedValue: Array(0..<7)), State(wrappedValue: [Int]()))
            let host = UIKitRuntime.running(reducesMotion: true) {
                TabView(numbers.wrappedValue) { number in
                    if stacked {
                        NavigationStack(path.projectedValue) {
                            Text("Tab \(number)").pageTitle("Tab \(number)")
                        } destination: { (route: Int) in
                            Text("Page \(route)")
                        }
                    } else {
                        Text("Tab \(number)").pageTitle("Tab \(number)")
                    }
                }
            }
            defer { host.finish() }
            let element = host.runtime.tree.root.flatMap { Self.first(.tabView, in: $0) }
            let tabs = try XCTUnwrap((element?.native as? UIKitElement)?.controller as? UIKitTabBarController)
            guard tabs.traitCollection.horizontalSizeClass == .compact else { throw XCTSkip("an iPad shows every tab") }
            let stood = try XCTUnwrap(tabs.viewControllers)
            tabs.selectedViewController = tabs.moreNavigationController
            tabs.moreNavigationController.pushViewController(stood[6], animated: false)
            host.settle { tabs.selection.selected == 6 }

            for left in lefts {
                numbers.wrappedValue = left
                host.settle { (tabs.viewControllers?.count ?? 0) == left.count }
                for _ in 0..<5 { host.runtime.pump.turn() }

                let said = "\(left.count) tabs now, \(stacked ? "stacks" : "pages alone")"
                XCTAssertEqual(stood.map { $0.parent != nil }, (0..<7).map(left.contains), said)
                XCTAssertFalse(stood[6].viewIfLoaded?.window != nil, "\(said): the tab taken away still shows")
            }
        }
    }

    /// The More list is heard after it went and came: UIKit makes it anew as the tabs grow past the fifth again.
    @MainActor
    func testATabOpenedFromAMoreListMadeAnewIsHeard() throws {
        let numbers = State(wrappedValue: Array(0..<7))
        let shown = State(wrappedValue: 0)
        let host = UIKitRuntime.running(reducesMotion: true) {
            TabView(numbers.wrappedValue) { number in Text("Tab \(number)").pageTitle("Tab \(number)") }
                .selection(shown.projectedValue)
        }
        defer { host.finish() }
        let element = host.runtime.tree.root.flatMap { Self.first(.tabView, in: $0) }
        let tabs = try XCTUnwrap((element?.native as? UIKitElement)?.controller as? UIKitTabBarController)
        guard tabs.traitCollection.horizontalSizeClass == .compact else { throw XCTSkip("an iPad shows every tab") }
        for count in [4, 7] {
            numbers.wrappedValue = Array(0..<count)
            host.settle { tabs.viewControllers?.count == count }
        }

        tabs.selectedViewController = tabs.moreNavigationController
        tabs.moreNavigationController.pushViewController(try XCTUnwrap(tabs.viewControllers?.last), animated: false)
        host.settle { shown.wrappedValue == 6 }
        XCTAssertEqual(shown.wrappedValue, 6, "the state follows the tab the user opened")
    }

    /// A TAB THE MORE LIST SHOWS AND THAT STAYS IS SHOWN WHERE IT STANDS NOW: a page alone or a stack in its frame, the user on
    /// it or gone to another since, the list staying or going.
    @MainActor
    func testATabTheMoreListShowsIsShownWhereItStays() throws {
        for stacked in [false, true] {
            for leftIt in [false, true] {
                for left in [[0, 1, 2, 6], [0, 1, 2, 3, 4, 6]] {
                    let (numbers, path) = (State(wrappedValue: Array(0..<7)), State(wrappedValue: [Int]()))
                    let host = UIKitRuntime.running(reducesMotion: true) {
                        TabView(numbers.wrappedValue) { number in
                            if stacked {
                                NavigationStack(path.projectedValue) {
                                    Text("Tab \(number)").pageTitle("Tab \(number)")
                                } destination: { (route: Int) in
                                    Text("Page \(route)")
                                }
                            } else {
                                Text("Tab \(number)").pageTitle("Tab \(number)")
                            }
                        }
                    }
                    defer { host.finish() }
                    let element = host.runtime.tree.root.flatMap { Self.first(.tabView, in: $0) }
                    let tabs = try XCTUnwrap((element?.native as? UIKitElement)?.controller as? UIKitTabBarController)
                    guard tabs.traitCollection.horizontalSizeClass == .compact else { throw XCTSkip("an iPad shows every tab") }
                    let stood = try XCTUnwrap(tabs.viewControllers)
                    tabs.selectedViewController = tabs.moreNavigationController
                    tabs.moreNavigationController.pushViewController(stood[6], animated: false)
                    host.settle { tabs.selection.selected == 6 }
                    let content = try XCTUnwrap(tabs.moreNavigationController.topViewController)
                    if leftIt {
                        tabs.selectedIndex = 0
                        tabs.tabBarController(tabs, didSelect: stood[0])
                        host.settle { tabs.selection.selected == 0 }
                    }

                    numbers.wrappedValue = left
                    host.settle { tabs.viewControllers?.count == left.count }
                    let place = left.count - 1
                    if leftIt {
                        tabs.selectedIndex = place
                        tabs.tabBarController(tabs, didSelect: stood[6])
                    }
                    host.settle { content.viewIfLoaded?.window != nil }

                    let said = "\(left.count) tabs, \(stacked ? "stacks" : "pages alone")\(leftIt ? ", left and come back to" : "")"
                    XCTAssertEqual(tabs.selection.selected, place, said)
                    XCTAssertNotNil(content.viewIfLoaded?.window, "\(said): the tab is empty")
                }
            }
        }
    }

    /// The More list is heard after the window was wide a while, with no tab come or gone.
    @MainActor
    func testAMoreListIsHeardAfterTheWindowWasWide() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            TabView(0..<7) { number in Text("Tab \(number)").pageTitle("Tab \(number)") }
        }
        defer { host.finish() }
        let element = host.runtime.tree.root.flatMap { Self.first(.tabView, in: $0) }
        let tabs = try XCTUnwrap((element?.native as? UIKitElement)?.controller as? UIKitTabBarController)
        for room in [UIUserInterfaceSizeClass.compact, .regular, .compact] {
            tabs.traitOverrides.horizontalSizeClass = room
            tabs.view.setNeedsLayout()
            tabs.view.layoutIfNeeded()
            host.runtime.pump.turn()
        }
        XCTAssertIdentical(tabs.moreNavigationController.delegate, tabs)
    }

    /// An action at the top of a sheet's page in no stack stands nowhere, so its key does nothing; the foot's key acts.
    func testAHiddenSheetsActionTakesNoShortcut() throws {
        var heard: [String] = []
        let driver = UIKitDriver()
        let tree = driver.start(clock: nil, reducesMotion: true) {
            Text("Under").sheet(
                isPresented: State(wrappedValue: true).projectedValue
            ) {
                Text("Draft").id("draft")
                    .toolbar {
                        ToolbarButton("Erase").keyboardShortcut("d")
                            .onClicked { heard.append("erase") }
                    }
                    .toolbar(.bottom) {
                        ToolbarButton("Keep").keyboardShortcut("k")
                            .onClicked { heard.append("keep") }
                    }
            }
        }
        defer { driver.close() }
        let draft = try XCTUnwrap(tree.root?.first(id: .named("draft")))
        let host = try XCTUnwrap(driver.runtime)
        host.settle { UIKitDriver.windowRoot(of: draft) != nil }

        try driver.perform(.pressKeys(KeyboardShortcut("d")), on: draft)
        try driver.perform(.pressKeys(KeyboardShortcut("k")), on: draft)
        driver.turn()
        XCTAssertEqual(heard, ["keep"], "the invisible top action ran")
    }

    /// A tab opened from the More list goes back to the list: Back there is the list's, never the stack's around the tabs.
    @MainActor
    func testATabOpenedFromTheMoreListGoesBackToTheList() throws {
        let path = State(wrappedValue: [1])
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(path.projectedValue) {
                Text("Home")
            } destination: { _ in
                TabView(0..<7) { number in
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Tab \(number)").pageTitle("Tab \(number)")
                    } destination: { _ in
                        Text("Detail")
                    }
                }
            }
        }
        defer { host.finish() }
        let element = try XCTUnwrap(host.runtime.tree.root?.first(type: .tabView))
        let tabs = try XCTUnwrap((element.native as? UIKitElement)?.controller as? UIKitTabBarController)
        host.settle { tabs.viewIfLoaded?.window != nil }
        guard tabs.traitCollection.horizontalSizeClass == .compact else { throw XCTSkip("an iPad shows every tab") }

        tabs.selectedViewController = tabs.moreNavigationController
        tabs.moreNavigationController.pushViewController(try XCTUnwrap(tabs.viewControllers?.last), animated: false)
        host.settle { tabs.selection.selected == 6 }
        host.runtime.pump.turn()

        let stack = try XCTUnwrap(tabs.viewControllers?.last?.children.first as? UIKitNavigationController)
        XCTAssertFalse(tabs.moreNavigationController.isNavigationBarHidden, "the list's bar has the way back to it")
        XCTAssertNil(stack.topViewController?.navigationItem.backAction, "a second way back under it takes the tabs away")

        // Back on the list, and the same tab opened again: it has the list's way back alone from the first moment.
        let (more, seventh) = (tabs.moreNavigationController, try XCTUnwrap(tabs.viewControllers?.last))
        more.popToRootViewController(animated: false)
        host.settle { more.viewControllers.count == 1 && seventh.parent !== more }
        host.runtime.pump.turn()
        more.pushViewController(seventh, animated: true)
        host.settle { more.transitionCoordinator != nil }
        XCTAssertNil(stack.topViewController?.navigationItem.backAction, "a second way back slides in with the tab")
        host.settle { more.transitionCoordinator == nil }

        // Among the bar's own tabs there is no other.
        tabs.selectedIndex = 0
        tabs.tabBarController(tabs, didSelect: try XCTUnwrap(tabs.viewControllers?.first))
        host.runtime.pump.turn()
        let first = try XCTUnwrap(tabs.viewControllers?.first?.children.first as? UIKitNavigationController)
        XCTAssertNotNil(first.topViewController?.navigationItem.backAction)
    }

    /// The program's choice of one listed tab after another leaves each the list's way back alone.
    @MainActor
    func testOneListedTabAfterAnotherHasTheListsWayBack() throws {
        let (path, tab) = (State(wrappedValue: [1]), State(wrappedValue: 6))
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(path.projectedValue) {
                Text("Home")
            } destination: { _ in
                TabView(0..<7) { number in
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Tab \(number)").pageTitle("Tab \(number)")
                    } destination: { _ in
                        Text("Detail")
                    }
                }
                .selection(tab.projectedValue)
            }
        }
        defer { host.finish() }
        let element = try XCTUnwrap(host.runtime.tree.root?.first(type: .tabView))
        let tabs = try XCTUnwrap((element.native as? UIKitElement)?.controller as? UIKitTabBarController)
        host.settle { tabs.viewIfLoaded?.window != nil }
        guard tabs.traitCollection.horizontalSizeClass == .compact else { throw XCTSkip("an iPad shows every tab") }
        for chosen in [6, 5, 6, 0, 5] {
            tab.wrappedValue = chosen
            let shown = try XCTUnwrap(tabs.viewControllers?[chosen])
            let listed = { shown.parent === tabs.moreNavigationController }
            host.settle { tabs.selection.selected == chosen && listed() == (chosen > 3) }
            let stack = try XCTUnwrap(shown.children.first as? UIKitNavigationController)
            XCTAssertEqual(stack.topViewController?.navigationItem.backAction == nil, listed(), "tab \(chosen)")
        }
    }

    /// The same with tabs in the listed tab, each a stack of its own: at the root of the tab's stack the innermost bar's way
    /// back passes the list by, and tabs pushed there go back to the page they were pushed from.
    @MainActor
    func testTabsInAListedTabGoBackAsFarAsTheList() throws {
        for pushed in [false, true] {
            let (path, inner) = (State(wrappedValue: [1]), State(wrappedValue: pushed ? [1] : [Int]()))
            @MainActor @ViewBuilder func tabs(_ number: Int) -> some View {
                TabView([0]) { _ in
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Tab \(number)").id("innermost\(number)")
                    } destination: { _ in
                        Text("Detail")
                    }
                }
            }
            let host = UIKitRuntime.running(reducesMotion: true) {
                NavigationStack(path.projectedValue) {
                    Text("Home")
                } destination: { _ in
                    TabView(0..<7) { number in
                        NavigationStack(inner.projectedValue) {
                            if pushed { Text("Start \(number)") } else { tabs(number) }
                        } destination: { _ in
                            tabs(number)
                        }
                    }
                }
            }
            defer { host.finish() }
            let element = try XCTUnwrap(host.runtime.tree.root?.first(type: .tabView))
            let outer = try XCTUnwrap((element.native as? UIKitElement)?.controller as? UIKitTabBarController)
            host.settle { outer.viewIfLoaded?.window != nil }
            guard outer.traitCollection.horizontalSizeClass == .compact else { throw XCTSkip("an iPad shows every tab") }

            outer.selectedViewController = outer.moreNavigationController
            outer.moreNavigationController.pushViewController(try XCTUnwrap(outer.viewControllers?.last), animated: false)
            host.settle { outer.selection.selected == 6 }
            host.runtime.pump.turn()

            let page = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("innermost6")))
            let stack = try XCTUnwrap(sequence(first: page, next: \.parent).first { $0.type == .navigationStack })
            let controller = try XCTUnwrap((stack.native as? UIKitElement)?.controller as? UIKitNavigationController)
            XCTAssertEqual(
                controller.topViewController?.navigationItem.backAction != nil, pushed,
                pushed ? "tabs pushed in the listed tab have no way back" : "a second way back under the list's takes the tabs away")
        }
    }

    /// A tab has one way back as the window turns: the More list's while the list shows it, its own bar's in a wide one.
    @MainActor
    func testATabKeepsOneWayBackAsTheWindowTurns() throws {
        guard UIDevice.current.userInterfaceIdiom == .pad else { throw XCTSkip("a phone's tab bar is never wide") }
        let (path, tab) = (State(wrappedValue: [1]), State(wrappedValue: 6))
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(path.projectedValue) {
                Text("Home")
            } destination: { _ in
                TabView(0..<7) { number in
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Tab \(number)").pageTitle("Tab \(number)")
                    } destination: { _ in
                        Text("Detail")
                    }
                }
                .selection(tab.projectedValue)
            }
        }
        defer { host.finish() }
        let element = try XCTUnwrap(host.runtime.tree.root?.first(type: .tabView))
        let tabs = try XCTUnwrap((element.native as? UIKitElement)?.controller as? UIKitTabBarController)
        host.settle { tabs.viewIfLoaded?.window != nil }
        let stack = try XCTUnwrap(tabs.viewControllers?.last?.children.first as? UIKitNavigationController)
        for room in [UIUserInterfaceSizeClass.regular, .compact, .regular] {
            tabs.traitOverrides.horizontalSizeClass = room
            tabs.view.setNeedsLayout()
            tabs.view.layoutIfNeeded()
            let listed = { tabs.moreNavigationController.viewControllers.count > 1 }
            host.settle { listed() == (room == .compact) }
            XCTAssertEqual(listed(), room == .compact)
            XCTAssertEqual(stack.topViewController?.navigationItem.backAction == nil, room == .compact,
                           room == .compact ? "a second way back under the list's" : "no way back on the only bar")
        }
    }

    /// The More list lets nobody put the tabs in another order: theirs is the application's, which each description says again,
    /// and a tab's place is what the selection is told by.
    @MainActor
    func testTheMoreListOffersNoOtherOrderOfTheTabs() throws {
        let numbers = State(wrappedValue: Array(0..<7))
        let host = UIKitRuntime.running(reducesMotion: true) {
            TabView(numbers.wrappedValue) { number in Text("Tab \(number)").pageTitle("Tab \(number)") }
        }
        defer { host.finish() }
        let element = try XCTUnwrap(host.runtime.tree.root?.first(type: .tabView))
        let tabs = try XCTUnwrap((element.native as? UIKitElement)?.controller as? UIKitTabBarController)
        host.settle { tabs.viewIfLoaded?.window != nil }
        guard tabs.traitCollection.horizontalSizeClass == .compact else { throw XCTSkip("an iPad shows every tab") }

        for count in [7, 8] {
            numbers.wrappedValue = Array(0..<count)
            host.settle { tabs.viewControllers?.count == count }
            tabs.selectedViewController = tabs.moreNavigationController
            let list = try XCTUnwrap(tabs.moreNavigationController.viewControllers.first)
            host.settle { list.viewIfLoaded?.window != nil }
            XCTAssertNotNil(list.viewIfLoaded?.window)
            XCTAssertNil(list.navigationItem.rightBarButtonItem, "the list offers to edit the order of \(count) tabs")
        }
    }

    /// A tab selected later offers the same way back on its bar, which stood without one until then.
    @MainActor
    func testATabSelectedLaterOffersTheOuterPop() throws {
        let (path, tab) = (State(wrappedValue: [1]), State(wrappedValue: 0))
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(path.projectedValue) {
                Text("Home")
            } destination: { _ in
                TabView([0, 1]) { number in
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Tab \(number)")
                    } destination: { _ in
                        Text("Detail")
                    }
                }
                .selection(tab.projectedValue)
            }
        }
        defer { host.finish() }
        let outer = try XCTUnwrap(host.runtime.tree.root?.first(type: .navigationStack))
        let stacks = try XCTUnwrap(outer.arrangedChildren.last).arrangedChildren
        for selected in [1, 0, 1] {
            tab.wrappedValue = selected
            host.settle { outer.visibleNavigationStack === stacks[selected] }
            let inner = try XCTUnwrap(outer.visibleNavigationStack)
            XCTAssertIdentical(inner, stacks[selected], "the tab was never selected")
            let bar = try XCTUnwrap((inner.native as? UIKitElement)?.controller as? UIKitNavigationController).navigationBar
            func back() -> UIControl? {
                guard bar.window != nil else { return nil }
                bar.layoutIfNeeded()
                let hit = bar.hitTest(CGPoint(x: bar.layoutMargins.left + 16, y: 22), with: nil)
                return sequence(first: hit, next: { $0?.superview }).lazy.compactMap { $0 as? UIControl }.first
            }
            host.settle { back() != nil }
            XCTAssertNotNil(back(), "tab \(selected) offers no button for the outer pop")
        }
    }

    /// The one bar in sight, a tab's stack's at its root, offers the way back to the page before the tabs.
    func testTheInnerRootsBarOffersTheOuterPop() throws {
        let path = State(wrappedValue: [1])
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(path.projectedValue) {
                Text("Home").backButtonTitle("Inbox")
            } destination: { _ in
                TabView([0, 1]) { tab in
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Tab \(tab)")
                    } destination: { _ in
                        Text("Detail")
                    }
                }
            }
        }
        defer { host.finish() }

        let outer = try XCTUnwrap(
            host.runtime.tree.root?.first(type: .navigationStack))
        let inner = try XCTUnwrap(outer.visibleNavigationStack)
        let navigation = try XCTUnwrap(
            (inner.native as? UIKitElement)?.controller
                as? UIKitNavigationController)
        host.settle { navigation.viewIfLoaded?.window != nil }

        XCTAssertTrue(outer.visibleBackStack === outer)
        XCTAssertFalse(inner === outer)
        XCTAssertEqual(navigation.viewControllers.count, 1)
        let bar = navigation.navigationBar
        host.settle { bar.bounds.width > 0 }
        bar.layoutIfNeeded()
        let hit = bar.hitTest(CGPoint(x: bar.layoutMargins.left + 16, y: 22), with: nil)
        let back = try XCTUnwrap(
            sequence(first: hit, next: { $0?.superview }).lazy.compactMap { $0 as? UIControl }.first,
            "the inner root offers no button for the outer pop")
        let said = navigation.topViewController?.navigationItem.backAction
        XCTAssertNil(said?.image, "the bar draws the arrow: a second one")
        XCTAssertEqual(said?.title, "Inbox", "the words the page under the tabs gave its way back")
        back.sendActions(for: .touchUpInside)
        back.sendActions(for: .primaryActionTriggered)
        host.runtime.pump.turn()
        XCTAssertEqual(path.wrappedValue, [], "the bar's way back left the tabs on the outer stack")
    }

    /// A plain page opened from the More list goes back to the list alone, the stack's Back around the tabs put away.
    @MainActor
    func testAPlainListedTabOffersOnlyTheWayBackToMore() throws {
        let path = State(wrappedValue: [1])
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(path.projectedValue) {
                Text("Home").pageTitle("Home")
            } destination: { _ in
                TabView(0..<7) { number in
                    Text("Tab \(number)").pageTitle("Tab \(number)")
                }
            }
        }
        defer { host.finish() }

        let root = try XCTUnwrap(host.runtime.tree.root)
        let outer = try XCTUnwrap(
            (root.first(type: .navigationStack)?.native as? UIKitElement)?
                .controller as? UIKitNavigationController)
        let tabs = try XCTUnwrap(
            (root.first(type: .tabView)?.native as? UIKitElement)?
                .controller as? UIKitTabBarController)
        host.settle { tabs.viewIfLoaded?.window != nil }
        guard tabs.traitCollection.horizontalSizeClass == .compact else {
            throw XCTSkip("requires More")
        }

        let more = tabs.moreNavigationController
        let seventh = try XCTUnwrap(tabs.viewControllers?.last)
        tabs.selectedViewController = more
        more.pushViewController(seventh, animated: false)
        host.settle {
            tabs.selection.selected == 6 && seventh.view.window != nil
        }
        host.runtime.pump.turn()

        func back(_ navigation: UINavigationController) -> UIControl? {
            guard !navigation.isNavigationBarHidden else { return nil }
            let bar = navigation.navigationBar
            bar.layoutIfNeeded()
            let hit = bar.hitTest(
                CGPoint(x: bar.layoutMargins.left + 16, y: 22), with: nil)
            return sequence(first: hit, next: { $0?.superview })
                .lazy.compactMap { $0 as? UIControl }.first
        }

        XCTAssertNotNil(back(more), "no way back to More")
        XCTAssertNil(back(outer),
                     "a second Back takes the whole tab view away")

        // Another tab, and More again: the page is still open on the list.
        let first = try XCTUnwrap(tabs.viewControllers?.first)
        tabs.selectedIndex = 0
        tabs.tabBarController(tabs, didSelect: first)
        host.settle { back(outer) != nil }
        XCTAssertNotNil(back(outer), "an ordinary tab has no way back")
        tabs.selectedViewController = more
        tabs.tabBarController(tabs, didSelect: more)
        host.settle { back(outer) == nil }
        XCTAssertNil(back(outer), "a second Back beside the page still open on the list")
        host.settle { tabs.selection.selected == 6 }
        XCTAssertEqual(tabs.selection.selected, 6, "the page in sight is the seventh tab's, the state says another")

        more.popToRootViewController(animated: false)
        host.settle { more.viewControllers.count == 1 }
        tabs.selectedIndex = 0
        tabs.tabBarController(tabs, didSelect: try XCTUnwrap(
            tabs.viewControllers?.first))
        host.settle { back(outer) != nil }
        XCTAssertNotNil(back(outer), "Back did not return to the ordinary tab")
        XCTAssertEqual(path.wrappedValue, [1])
    }
}

/// A page that names itself.
private struct TitledPage: View {
    let title: String

    var body: some View {
        Text(title).pageTitle(title)
    }
}

/// A page whose background the page itself says, as the Gallery's pages do.
private struct PaintedPage: View {
    var body: some View {
        Text("Painted").pageBackground(Color(hex: 0xF7F5FC))
    }
}

private struct WindowPaintedPage: View {
    @Environment(\.window) private var window

    var body: some View {
        Text("Plain").onCreated { window.background = .color(Color(hex: 0x512BD4)) }
    }
}

/// A window painted, whose sheet is a stack with a field around it.
private struct PaintedWindowsSheet: View {
    let own: Color?
    @Environment(\.window) private var window

    var body: some View {
        Text("Plain").onCreated { window.background = .color(Color(hex: 0x512BD4)) }
            .sheet(isPresented: State(wrappedValue: true).projectedValue) { tour }
    }

    private var tour: some View {
        let stack = NavigationStack(State(wrappedValue: [Int]()).projectedValue) { Text("Stop") } destination: { _ in Text("Next") }
            .safeAreaInset(edge: .bottom) { TextField(State(wrappedValue: "").projectedValue).id("field") }
        return own.map { stack.background($0) } ?? stack
    }
}
