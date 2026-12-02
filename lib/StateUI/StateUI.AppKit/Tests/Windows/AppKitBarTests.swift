// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// The bar in AppKit's window chrome: the title area a sidebar's page says, the line under the title, and the bar's
/// colors an arrangement declares.
@MainActor
final class AppKitBarTests: XCTestCase {
    /// A window whose pages say no title is named by the application, as the system names it in the Window menu,
    /// Mission Control and VoiceOver.
    @MainActor
    /// In full screen the bars hide until the pointer comes to the top, so the window's ground runs to the screen's
    /// top as it does in a window, rather than under the system's full-screen bar in its own gray.
    func testFullScreenHidesTheBarsUntilThePointerComes() throws {
        let host = AppKitRuntime.running { Text("Full screen") }
        defer { host.finish() }
        let controller = try XCTUnwrap(host.windowsForTesting.first)
        let window = try XCTUnwrap(controller.window)
        let options = try XCTUnwrap(window.delegate?.window?(window, willUseFullScreenPresentationOptions: []))
        XCTAssertTrue(options.isSuperset(of: [.fullScreen, .autoHideToolbar, .autoHideMenuBar]), "\(options)")
    }

    func testAWindowSayingNoTitleIsNamedByTheApplication() throws {
        let host = AppKitRuntime.running { Text("Untitled") }
        defer { host.finish() }
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)

        XCTAssertFalse(host.runtime.core.applicationName.isEmpty)
        XCTAssertEqual(window.title, host.runtime.core.applicationName)
    }

    /// The title area a sidebar's page says is text at the trailing edge of the window's title bar, in the system's
    /// colors rather than a toolbar control's glass, while the visible page names the window. A foreground with no
    /// background declared keeps the system's colors: on the toolbar's material it could vanish.
    @MainActor
    func testTheTitleAreaStandsAtTheTrailingEdgeInSystemColors() throws {
        let host = testRuntime(resourceDirectory: TestPictures.directory, presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(flyoutTree(bar(background: nil), menu: menu()))

        let controller = try XCTUnwrap(host.windowsForTesting.first)
        let window = try XCTUnwrap(controller.window)
        let accessory = try XCTUnwrap(controller.titleAccessoryForTesting)
        let cluster = controller.titleClusterForTesting

        XCTAssertEqual(window.title, "Page")
        XCTAssertEqual(accessory.layoutAttribute, .trailing)
        XCTAssertTrue(accessory.view === cluster)
        XCTAssertTrue(window.titlebarAccessoryViewControllers.contains(accessory))
        XCTAssertFalse(controller.toolbarForTesting.toolbar.items.contains { $0.view === cluster })
        XCTAssertEqual(cluster.titleForTesting, "Notes")
        XCTAssertEqual(cluster.titleColorForTesting, .labelColor)
        XCTAssertNotNil(cluster.imageForTesting)
        XCTAssertTrue(window.styleMask.contains(.fullSizeContentView))
        XCTAssertEqual(window.titleVisibility, .visible)
        XCTAssertEqual(window.toolbarStyle, .unified)
        XCTAssertTrue(window.backgroundColor.isEqual(NSColor.windowBackgroundColor))
    }

    /// With nothing said any more - each value arriving as nothing - the window keeps the plain native chrome:
    /// no accessory, the system's background. A sidebar's page saying nothing names no
    /// application: a Mac window names none of itself.
    @MainActor
    func testTakingTheBarAwayLeavesThePlainNativeWindowChrome() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(flyoutTree(bar(), menu: menu()))
        host.applyForTesting(flyoutTree(bar().mapValues { _ in .nothing }, menu: menu().mapValues { _ in .nothing }))

        let controller = try XCTUnwrap(host.windowsForTesting.first)
        let window = try XCTUnwrap(controller.window)
        XCTAssertTrue(window.toolbar === controller.toolbarForTesting.toolbar)
        XCTAssertNil(controller.titleAccessoryForTesting)
        XCTAssertTrue(window.titlebarAccessoryViewControllers.isEmpty)
        XCTAssertEqual(window.title, "Page")
        XCTAssertTrue(window.backgroundColor.isEqual(NSColor.windowBackgroundColor))
        XCTAssertFalse(window.titlebarAppearsTransparent)
        XCTAssertNil((window.contentView as? AppKitWindowContentView)?.barBrush.color)
    }

    /// A declared bar color paints the band the title bar and toolbar cover - the window's own background standing -
    /// and the title area takes the declared foreground there.
    @MainActor
    func testADeclaredBarColorPaintsTheBandAndColorsTheTitleArea() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(flyoutTree(bar(), menu: menu()))

        let controller = try XCTUnwrap(host.windowsForTesting.first)
        let window = try XCTUnwrap(controller.window)
        let content = try XCTUnwrap(window.contentView as? AppKitWindowContentView)
        XCTAssertTrue(window.titlebarAppearsTransparent)
        XCTAssertEqual(content.barBrush.color, NSColor(srgbRed: 54 / 255, green: 42 / 255, blue: 86 / 255, alpha: 1))
        XCTAssertEqual(controller.titleClusterForTesting.titleColorForTesting, NSColor(
            srgbRed: 246 / 255, green: 244 / 255, blue: 1, alpha: 1))
        XCTAssertEqual(window.backgroundColor, .windowBackgroundColor, "the bars' color paints the bars alone")
    }

    /// The title area follows what the sidebar's page says, in the same toolbar and accessory.
    @MainActor
    func testTheTitleAreaUpdatesInPlace() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(flyoutTree(bar(), menu: menu(title: "Notes")))

        let controller = try XCTUnwrap(host.windowsForTesting.first)
        let window = try XCTUnwrap(controller.window)
        let toolbar = try XCTUnwrap(window.toolbar)
        let accessory = try XCTUnwrap(controller.titleAccessoryForTesting)

        host.applyForTesting(flyoutTree(bar(), menu: menu(title: "Archive")))

        XCTAssertTrue(window.toolbar === toolbar)
        XCTAssertTrue(controller.titleAccessoryForTesting === accessory)
        XCTAssertEqual(window.title, "Page")
        XCTAssertEqual(controller.titleClusterForTesting.titleForTesting, "Archive")
    }

    /// A stack declaring the bar keeps the page's content inside the native content layout, and a bar declared later
    /// lays the page out again inside it.
    @MainActor
    func testADeclaredBarKeepsThePageInsideTheNativeContentLayout() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(tree([:]))
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        let content = try XCTUnwrap(window.contentView as? AppKitWindowContentView)
        let navigation = try XCTUnwrap(host.viewForTesting(id: .named("navigation")) as? AppKitNavigationStackView)
        content.layoutSubtreeIfNeeded()
        XCTAssertGreaterThan(content.safeAreaInsets.top, 0)
        XCTAssertEqual(navigation.frame, content.safeAreaRect)

        host.applyForTesting(tree(bar()))
        content.layoutSubtreeIfNeeded()

        XCTAssertGreaterThan(content.safeAreaInsets.top, 0)
        XCTAssertEqual(navigation.frame, content.safeAreaRect)
    }

    /// The toolbar is part of the safe area of the page under it: the page's content stands clear of it, and where
    /// it lets itself under the bars it reaches the window's top edge, under the toolbar.
    @MainActor
    func testAPagesContentReachesUnderTheToolbarWhereItSaysSo() throws {
        let under = State(wrappedValue: false)
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                ZStack {}.ignoresSafeArea(under.wrappedValue ? .all : []).id("content").pageTitle("Under")
            } destination: { _ in Text("Next") }
        }
        defer { host.finish() }
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        let content = try XCTUnwrap(window.contentView as? AppKitWindowContentView)
        let page = try XCTUnwrap(host.viewForTesting(id: .named("content")))
        content.layoutSubtreeIfNeeded()
        XCTAssertGreaterThan(content.safeAreaRect.minY, 0, "a toolbar over the page")
        XCTAssertEqual(content.convert(page.bounds, from: page).minY, content.safeAreaRect.minY, "clear of it")

        under.wrappedValue = true
        host.runtime.pump.turn()
        content.layoutSubtreeIfNeeded()
        page.superview?.layoutSubtreeIfNeeded()
        XCTAssertEqual(content.convert(page.bounds, from: page).minY, 0, "under it")
    }

    /// A page's scroller let under the toolbar scrolls under it and keeps the toolbar's depth clear at its start, so
    /// its first row stands clear of it at the offset the tree calls nothing.
    @MainActor
    func testAPagesScrollerUnderTheToolbarKeepsItsFirstRowClear() throws {
        let offset = State(wrappedValue: Point(x: 0, y: 0))
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Grid { ScrollView { Text("rows").height(2000) }.scrollOffset(offset.projectedValue).id("scroll") }
                    .ignoresSafeArea(.all)
                    .pageTitle("Rows")
            } destination: { _ in Text("Next") }
        }
        defer { host.finish() }
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        let content = try XCTUnwrap(window.contentView as? AppKitWindowContentView)
        let scroll = try XCTUnwrap(host.viewForTesting(id: .named("scroll")) as? AppKitScrollView)
        content.layoutSubtreeIfNeeded()
        scroll.layoutSubtreeIfNeeded()
        let top = content.safeAreaRect.minY
        XCTAssertGreaterThan(top, 0, "a toolbar over the page")
        XCTAssertEqual(scroll.contentInsets.top, top, "its depth kept clear")
        XCTAssertEqual(scroll.contentView.bounds.origin.y, -top, accuracy: 0.5, "its first row clear of it")
        XCTAssertEqual(offset.wrappedValue, Point(x: 0, y: 0), "where the tree calls nothing")

        offset.wrappedValue = Point(x: 0, y: 100)
        for _ in 0..<100 {
            guard abs(scroll.contentView.bounds.origin.y - (100 - top)) > 0.5 else { break }
            RunLoop.current.run(until: Date().addingTimeInterval(0.02))
            host.runtime.pump.turn()
            host.displayFrameForTesting()
            scroll.layoutSubtreeIfNeeded()
        }
        XCTAssertEqual(scroll.contentView.bounds.origin.y, 100 - top, accuracy: 0.5, "counted from its first row")
    }

    /// Under the toolbar over a page, where macOS draws no edge for StateUI's content, the host draws the bars' edge
    /// while the rows pass under it: none at their start, a blur once they scroll under, a line along it where the edge
    /// is hard.
    @MainActor
    func testTheToolbarShowsItsEdgeWhileRowsPassUnderIt() throws {
        let (offset, edge) = (State(wrappedValue: Point(x: 0, y: 0)),
            State(wrappedValue: ScrollEdgeTreatment.automatic))
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Grid { ScrollView { Text("rows").height(2000) }.scrollOffset(offset.projectedValue).id("scroll") }
                    .ignoresSafeArea(.all)
                    .pageTitle("Rows")
            } destination: { _ in Text("Next") }
            .barScrollEdge(edge.wrappedValue)
        }
        defer { host.finish() }
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        let content = try XCTUnwrap(window.contentView as? AppKitWindowContentView)
        let settle = { (done: () -> Bool) in
            for _ in 0..<100 {
                guard !done() else { break }
                RunLoop.current.run(until: Date().addingTimeInterval(0.02))
                host.runtime.pump.turn()
                host.displayFrameForTesting()
                window.layoutIfNeeded()
            }
        }
        let band = { content.subviews.lazy.compactMap { $0 as? AppKitTopEdgeView }.first }
        let line = { band()?.subviews.lazy.compactMap { $0 as? NSBox }.first }
        content.layoutSubtreeIfNeeded()
        XCTAssertEqual(band()?.isHidden, true, "the rows at their start")

        offset.wrappedValue = Point(x: 0, y: 300)
        settle { band()?.isHidden == false }
        XCTAssertEqual(band()?.isHidden, false, "a blur once they pass under")
        XCTAssertEqual(line()?.isHidden, true, "no line for the automatic edge")

        edge.wrappedValue = .hard
        settle { line()?.isHidden == false }
        XCTAssertEqual(line()?.isHidden, false, "a line for the hard one")
    }

    /// A sidebar view declaring the bar keeps its sidebar, its stack and a scroll view in the stack inside the native
    /// content.
    @MainActor
    func testASidebarViewDeclaringTheBarKeepsItsScrollInsideNativeContent() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(flyoutTree(bar(), menu: menu()))

        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        let content = try XCTUnwrap(window.contentView as? AppKitWindowContentView)
        let flyout = try XCTUnwrap(host.viewForTesting(id: .named("flyout")) as? AppKitSidebarView)
        let scroll = try XCTUnwrap(host.viewForTesting(id: .named("scroll")) as? AppKitScrollView)
        content.layoutSubtreeIfNeeded()

        XCTAssertEqual(flyout.frame, content.bounds)
        XCTAssertEqual(flyout.splitController.view.frame, flyout.bounds)
        XCTAssertEqual(host.windowsForTesting.first?.titleClusterForTesting.titleForTesting, "Notes")
        let scrollFrame = content.convert(scroll.bounds, from: scroll)
        let hierarchy = sequence(first: scroll as NSView?) { $0?.superview }
            .prefix(8)
            .compactMap { $0 }
            .map { "\(type(of: $0))=\($0.frame)" }
            .joined(separator: ", ")
        XCTAssertGreaterThanOrEqual(scrollFrame.minY, content.safeAreaRect.minY, "scroll=\(scrollFrame); \(hierarchy)")
        XCTAssertLessThanOrEqual(scrollFrame.maxY, content.safeAreaRect.maxY, "scroll=\(scrollFrame); \(hierarchy)")
    }
}

private extension AppKitBarTests {
    /// A window whose page is a stack declaring `bar` over a page titled "Page".
    func tree(_ bar: [PropertyKey: MemberValue]) -> HostPatch {
        var label = HostPatch(id: .named("page-label"), type: .text)
        label.properties[.text] = .string("Page")

        var page = HostPatch(id: .named("page"), type: .page)
        page.properties[PageElementContract.title.token] = .string("Page")
        page.children = .arranged([label])

        var navigation = HostPatch(id: .named("navigation"), type: .navigationStack)
        navigation.properties = bar
        navigation.children = .arranged([page])

        var window = HostPatch(id: .named("window"), type: .window)
        window.children = .arranged([navigation])
        return application(window)
    }

    /// What an arrangement declares of the bar: the colors given.
    func bar(
        background: (UInt8, UInt8, UInt8)? = (54, 42, 86),
        foreground: (UInt8, UInt8, UInt8)? = (246, 244, 255)
    ) -> [PropertyKey: MemberValue] {
        var bar: [PropertyKey: MemberValue] = [:]
        if let foreground {
            bar[.barForegroundColor] = .color(red: foreground.0, green: foreground.1, blue: foreground.2, alpha: 255)
        }
        if let background {
            bar[.barBackground] = .color(red: background.0, green: background.1, blue: background.2, alpha: 255)
        }
        return bar
    }

    /// What a sidebar's page says of itself: its title and its picture.
    func menu(title: String = "Notes") -> [PropertyKey: MemberValue] {
        [PageElementContract.title.token: .string(title), .icon: .string("notes.png")]
    }

    /// A window whose page is a sidebar view declaring `bar`: a menu saying `menu` of itself beside a stack over a long
    /// scrolling page.
    func flyoutTree(_ bar: [PropertyKey: MemberValue], menu said: [PropertyKey: MemberValue] = [:]) -> HostPatch {
        let rows = (0..<30).map { index -> HostPatch in
            var row = HostPatch(id: .named("row-\(index)"), type: .text)
            row.properties[.text] = .string("Row \(index)")
            return row
        }
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.properties[StackElementContract.spacing.token] = .number(12)
        stack.children = .arranged(rows)
        var scroll = HostPatch(id: .named("scroll"), type: .scrollView)
        scroll.children = .arranged([stack])
        var page = HostPatch(id: .named("page"), type: .page)
        page.properties[PageElementContract.title.token] = .string("Page")
        page.children = .arranged([scroll])
        var navigation = HostPatch(id: .named("navigation"), type: .navigationStack)
        navigation.children = .arranged([page])

        var menuLabel = HostPatch(id: .named("menu-label"), type: .text)
        menuLabel.properties[.text] = .string("Menu")
        var menu = HostPatch(id: .named("menu"), type: .page)
        menu.properties = said
        menu.children = .arranged([menuLabel])

        var flyout = HostPatch(id: .named("flyout"), type: .sidebarView)
        flyout.properties = bar
        flyout.children = .arranged([menu, navigation])

        var window = HostPatch(id: .named("window"), type: .window)
        window.children = .arranged([flyout])
        return application(window)
    }

    /// `window`, alone in a scene of an application.
    func application(_ window: HostPatch) -> HostPatch {
        var scene = HostPatch(id: .named("scene"), type: .scene)
        scene.children = .arranged([window])
        var application = HostPatch(id: .named("application"), type: .application)
        application.children = .arranged([scene])
        return application
    }
}

#endif
