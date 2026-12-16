// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import StateUIConformance
import XCTest

@MainActor
final class AppKitPageTests: XCTestCase {
    /// The top page names the window, and the way back is the system's
    /// navigational toolbar item, labeled by the page it returns to.
    @MainActor
    func testTheWindowToolbarCarriesTheTopPageAndTheWayBack() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var home = page("home", title: "Home")
        home.properties[.backButtonTitle] = .string("Start")
        host.applyForTesting(tree(navigation([
            home,
            page("details", title: "Details"),
        ])))

        let controller = try XCTUnwrap(host.windowsForTesting.first)
        let back = try XCTUnwrap(
            controller.toolbarForTesting.itemForTesting(AppKitWindowToolbar.back))
        XCTAssertEqual(controller.window?.title, "Details")
        XCTAssertEqual(back.label, "Start")
        XCTAssertTrue(back.isNavigational)
        XCTAssertTrue(back.image === AppKitWindowToolbar.backImage(saying: host.runtime.core.chromeWords.back))

        host.applyForTesting(tree(navigation([home])))

        XCTAssertEqual(controller.window?.title, "Home")
        XCTAssertNil(controller.toolbarForTesting.itemForTesting(AppKitWindowToolbar.back))
    }

    /// The chrome's own controls speak the system's language: the way back's glyph and the overflow say their words
    /// as the library has them.
    @MainActor
    func testTheChromesOwnControlsSpeakTheSystemsLanguage() throws {
        let locale = StandardEnvironment.locale
        let before = HostUserLocale(
            language: locale.language, timeZone: locale.timeZone,
            uses24HourClock: locale.uses24HourClock, firstDayOfWeek: locale.firstDayOfWeek,
            isMetric: locale.isMetric, writingDirection: locale.writingDirection, languages: locale.languages)
        defer { HostBoundary.setUserLocale(before) }
        HostBoundary.setUserLocale(HostUserLocale(
            language: "pl-PL", timeZone: before.timeZone, uses24HourClock: true,
            firstDayOfWeek: before.firstDayOfWeek, isMetric: true, writingDirection: .leftToRight))
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var delete = HostPatch(id: .named("delete"), type: .toolbarButton)
        delete.properties = [.text: .string("Delete")]
        var group = HostPatch(id: .named("later"), type: .toolbarGroup)
        group.properties = [.position: ToolbarPosition.overflow.memberValue]
        group.children = .arranged([delete])
        var details = page("details", title: "Details")
        details.children = .arranged(details.children.arrangedForTesting + [group])
        host.applyForTesting(tree(navigation([page("home", title: "Home"), details])))

        let toolbar = try XCTUnwrap(host.windowsForTesting.first).toolbarForTesting
        let back = try XCTUnwrap(toolbar.itemForTesting(AppKitWindowToolbar.back))
        XCTAssertEqual(back.image?.accessibilityDescription, "Wstecz")
        let overflow = try XCTUnwrap(toolbar.itemForTesting(AppKitWindowToolbar.overflow))
        XCTAssertEqual(overflow.label, "Więcej")
        XCTAssertEqual(overflow.image?.accessibilityDescription, "Więcej")
    }

    /// The window's chrome is the system's: a unified toolbar over full-size
    /// content, the page in the safe area under it, and the native window
    /// background. With no bar color written, AppKit keeps its toolbar's own
    /// material.
    @MainActor
    func testANavigationStackStandsUnderTheWindowsNativeToolbar() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(tree(navigation([page("home", title: "Home")])))

        let controller = try XCTUnwrap(host.windowsForTesting.first)
        let window = try XCTUnwrap(controller.window)
        let content = try XCTUnwrap(window.contentView)
        let navigation = try XCTUnwrap(
            host.viewForTesting(id: .named("navigation")) as? AppKitNavigationStackView)
        content.layoutSubtreeIfNeeded()
        XCTAssertTrue(window.toolbar === controller.toolbarForTesting.toolbar)
        XCTAssertTrue(window.styleMask.contains(.fullSizeContentView))
        XCTAssertEqual(window.toolbarStyle, .unified)
        XCTAssertEqual(window.titleVisibility, .visible)
        XCTAssertFalse(window.titlebarAppearsTransparent)
        XCTAssertGreaterThan(content.safeAreaInsets.top, 0)
        XCTAssertEqual(navigation.frame, content.safeAreaRect)
        XCTAssertTrue(navigation.topViewForTesting === host.viewForTesting(id: .named("home")))
        XCTAssertTrue(window.backgroundColor.isEqual(NSColor.windowBackgroundColor))
        XCTAssertNil((content as? AppKitWindowContentView)?.barBrush.color)
    }

    /// A written bar color paints the band the title bar and toolbar cover
    /// above the page, and the title bar lets it show; the window's own
    /// background stands, and a color taken away gives the material back.
    @MainActor
    func testAWrittenBarColorPaintsTheBandAboveThePage() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var stack = navigation([page("home", title: "Home")])
        stack.properties[.barBackground] = .color(
            red: 54, green: 42, blue: 86, alpha: 255)
        host.applyForTesting(tree(stack))

        let controller = try XCTUnwrap(host.windowsForTesting.first)
        let window = try XCTUnwrap(controller.window)
        let content = try XCTUnwrap(window.contentView as? AppKitWindowContentView)
        content.layoutSubtreeIfNeeded()
        XCTAssertTrue(window.titlebarAppearsTransparent)
        XCTAssertEqual(content.barBrush.color, NSColor(
            srgbRed: 54 / 255, green: 42 / 255, blue: 86 / 255, alpha: 1))
        XCTAssertGreaterThan(content.barBand.height, 0)
        XCTAssertEqual(content.barBand, NSRect(
            x: 0, y: 0, width: content.bounds.width, height: content.safeAreaRect.minY))
        XCTAssertEqual(window.backgroundColor, .windowBackgroundColor, "the bars' color paints the bars alone")

        // On the band the page's title is the bar's: white on a dark band
        // when no foreground is written. The window keeps its name.
        let toolbar = controller.toolbarForTesting
        let title = try XCTUnwrap(
            toolbar.itemForTesting(AppKitWindowToolbar.title)?.view as? NSTextField)
        XCTAssertEqual(window.titleVisibility, .hidden)
        XCTAssertEqual(window.title, "Home")
        XCTAssertEqual(title.stringValue, "Home")
        XCTAssertEqual(title.textColor, .white)

        stack.properties[.barBackground] = .nothing
        host.applyForTesting(tree(stack))
        XCTAssertFalse(window.titlebarAppearsTransparent)
        XCTAssertNil(content.barBrush.color)
        XCTAssertTrue(window.backgroundColor.isEqual(NSColor.windowBackgroundColor))
        XCTAssertEqual(window.titleVisibility, .visible)
        XCTAssertNil(toolbar.itemForTesting(AppKitWindowToolbar.title))
    }

    /// On the band a navigation stack paints, the page's title stands in the
    /// foreground the stack writes for its bars.
    @MainActor
    func testAWrittenBarForegroundColorsThePagesTitleOnTheBand() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var stack = navigation([page("home", title: "Home")])
        stack.properties[.barBackground] = .color(red: 54, green: 42, blue: 86, alpha: 255)
        stack.properties[.barForegroundColor] = .color(red: 51, green: 179, blue: 230, alpha: 255)
        host.applyForTesting(tree(stack))

        let toolbar = try XCTUnwrap(host.windowsForTesting.first).toolbarForTesting
        let title = try XCTUnwrap(
            toolbar.itemForTesting(AppKitWindowToolbar.title)?.view as? NSTextField)
        XCTAssertEqual(title.stringValue, "Home")
        XCTAssertEqual(title.textColor, NSColor(
            srgbRed: 51 / 255, green: 179 / 255, blue: 230 / 255, alpha: 1))
    }

    /// In a sidebar view the bars' color paints the window's band, under the
    /// sidebar's glass, and the detail's, which the pane under the bars
    /// paints; the sidebar keeps its own glass.
    @MainActor
    func testAWrittenBarColorPaintsTheBandsUnderTheSidebarView() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var stack = navigation([page("home", title: "Home")])
        stack.properties[.barBackground] = .color(
            red: 54, green: 42, blue: 86, alpha: 255)
        host.applyForTesting(tree(flyout(
            presented: true,
            menu: page("menu", title: "Menu"),
            detail: stack)))

        let controller = try XCTUnwrap(host.windowsForTesting.first)
        let window = try XCTUnwrap(controller.window)
        let content = try XCTUnwrap(window.contentView as? AppKitWindowContentView)
        let split = try XCTUnwrap(
            host.viewForTesting(id: .named("flyout")) as? AppKitSidebarView)
        XCTAssertTrue(window.titlebarAppearsTransparent)
        XCTAssertEqual(split.detailBarBrushForTesting.color, NSColor(
            srgbRed: 54 / 255, green: 42 / 255, blue: 86 / 255, alpha: 1))
        XCTAssertNil(split.sidebarBarBrushForTesting.color)
        XCTAssertEqual(content.barBrush.color, NSColor(
            srgbRed: 54 / 255, green: 42 / 255, blue: 86 / 255, alpha: 1), "the window's band, under the sidebar")
    }

    /// A gradient written for the bars runs across the window's one band: the
    /// detail's pane paints its part of it, so where the detail begins it
    /// shows the color the window's band shows there, not the gradient's start.
    @MainActor
    func testABarsGradientRunsAcrossTheWindowsOneBand() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var stack = navigation([page("home", title: "Home")])
        stack.properties[.barBackground] = Material.gradient(.linearGradient(
            [GradientStop(.black, 0), GradientStop(.white, 1)], to: Point(x: 1, y: 0))).memberValue
        host.applyForTesting(tree(flyout(
            presented: true,
            menu: page("menu", title: "Menu"),
            detail: stack)))

        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        let content = try XCTUnwrap(window.contentView as? AppKitWindowContentView)
        let split = try XCTUnwrap(
            host.viewForTesting(id: .named("flyout")) as? AppKitSidebarView)
        content.layoutSubtreeIfNeeded()
        XCTAssertEqual(split.detailBarBrushForTesting, content.barBrush, "one brush, the window's and the detail's")

        let pane = split.detailSurfaceForTesting
        let band = try XCTUnwrap(content.subviews.lazy.compactMap { $0 as? AppKitBandView }.first)
        let start = pane.convert(pane.bounds, to: content).minX
        XCTAssertGreaterThan(start, 0, "the detail stands beside the sidebar")
        func drawn(_ view: NSView, atX x: CGFloat) throws -> CGFloat {
            let rep = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: rep)
            let scale = CGFloat(rep.pixelsWide) / view.bounds.width
            return try XCTUnwrap(rep.colorAt(x: Int(x * scale) + 1, y: Int(pane.barBand.midY * scale))).redComponent
        }
        XCTAssertEqual(try drawn(pane, atX: 0), try drawn(band, atX: start), accuracy: 0.02,
                       "the window's gradient where the detail begins, not its start")
        XCTAssertGreaterThan(try drawn(pane, atX: 0), 0.2)
    }

    /// A written bar color paints the bars alone: the window around a
    /// floating sidebar keeps the system's background, with the color written
    /// and once it goes.
    @MainActor
    func testAWrittenBarColorLeavesTheWindowsBackground() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var stack = navigation([page("home", title: "Home")])
        stack.properties[.barBackground] = .color(
            red: 54, green: 42, blue: 86, alpha: 255)
        host.applyForTesting(tree(flyout(
            presented: true,
            menu: page("menu", title: "Menu"),
            detail: stack)))

        let painted = try XCTUnwrap(host.windowsForTesting.first?.window)
        XCTAssertEqual(painted.backgroundColor, .windowBackgroundColor)

        stack.properties[.barBackground] = .nothing
        host.applyForTesting(tree(flyout(
            presented: true,
            menu: page("menu", title: "Menu"),
            detail: stack)))

        let plain = try XCTUnwrap(host.windowsForTesting.first?.window)
        XCTAssertEqual(plain.backgroundColor, .windowBackgroundColor,
                       "with no color written the window is the system's")
    }

    /// A window asked to be translucent lets the desktop show through it: it
    /// is not opaque, keeps no background of its own and lays a material that
    /// blends with what is behind the window under its page - and all of it
    /// goes when nothing asks for it any more.
    @MainActor
    func testATranslucentWindowLaysItsMaterialUnderThePage() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(windowTree(page("home", title: "Home"), translucent: true))

        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        let content = try XCTUnwrap(window.contentView as? AppKitWindowContentView)
        XCTAssertFalse(window.isOpaque)
        XCTAssertEqual(window.backgroundColor, .clear)
        let material = try XCTUnwrap(content.materialForTesting, "no material under the page")
        XCTAssertEqual(material.blendingMode, .behindWindow)
        XCTAssertTrue(content.subviews.first === material, "the material lies under the page")

        host.applyForTesting(windowTree(page("home", title: "Home"), translucent: nil))

        XCTAssertTrue(window.isOpaque)
        XCTAssertTrue(window.backgroundColor.isEqual(NSColor.windowBackgroundColor))
        XCTAssertNil(content.materialForTesting)
    }

    /// On a translucent window a color written for the bars paints the bars
    /// alone: the window's band, under the floating sidebar's glass, and the
    /// detail's - over the material, which stays the system's; the window keeps
    /// no background, so the desktop shows around the sidebar. An opaque window
    /// keeps the system's background.
    @MainActor
    func testATranslucentWindowsBarColorPaintsTheBarsAlone() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var stack = navigation([page("home", title: "Home")])
        stack.properties[.barBackground] = .color(
            red: 54, green: 42, blue: 86, alpha: 255)
        host.applyForTesting(windowTree(flyout(
            presented: true,
            menu: page("menu", title: "Menu"),
            detail: stack), translucent: true))

        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        let content = try XCTUnwrap(window.contentView as? AppKitWindowContentView)
        let split = try XCTUnwrap(
            host.viewForTesting(id: .named("flyout")) as? AppKitSidebarView)
        let color = NSColor(srgbRed: 54 / 255, green: 42 / 255, blue: 86 / 255, alpha: 1)
        XCTAssertEqual(window.backgroundColor, .clear, "the material shows around the sidebar")
        XCTAssertEqual(split.detailBarBrushForTesting.color, color, "the detail's bar wears the color")
        XCTAssertEqual(content.barBrush.color, color, "the window's band stands under the sidebar's glass")
        XCTAssertNil(split.sidebarBarBrushForTesting.color, "the sidebar's glass shows the band beneath it")
        XCTAssertNotNil(content.materialForTesting)
        content.layoutSubtreeIfNeeded()
        let order = content.subviews.map { String(describing: type(of: $0)) }
        XCTAssertEqual(order.prefix(3), ["AppKitMaterialView", "AppKitBandView", "AppKitSidebarView"],
                       "the material, the band over it, the sidebar view over both")

        host.applyForTesting(windowTree(flyout(
            presented: true,
            menu: page("menu", title: "Menu"),
            detail: stack), translucent: false))
        XCTAssertEqual(window.backgroundColor, .windowBackgroundColor)
        XCTAssertEqual(split.detailBarBrushForTesting.color, color)
        XCTAssertNil(split.sidebarBarBrushForTesting.color, "the sidebar's glass shows the band behind it")
        XCTAssertEqual(content.barBrush.color, color)
        XCTAssertNil(content.materialForTesting)
    }

    /// On a translucent window the material lies under the whole window,
    /// untinted, and a window with no sidebar view paints its bars' band over
    /// it.
    @MainActor
    func testATranslucentWindowsMaterialStaysTheSystems() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var stack = navigation([page("home", title: "Home")])
        stack.properties[.barBackground] = .color(
            red: 81, green: 43, blue: 212, alpha: 255)
        host.applyForTesting(windowTree(stack, translucent: true))

        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        let content = try XCTUnwrap(window.contentView as? AppKitWindowContentView)
        content.layoutSubtreeIfNeeded()
        let material = try XCTUnwrap(content.materialForTesting)
        XCTAssertEqual(material.frame, content.bounds)
        XCTAssertTrue(material.subviews.allSatisfy(\.isHidden), "nothing lies over the material")
        XCTAssertEqual(content.barBrush.color, NSColor(srgbRed: 81 / 255, green: 43 / 255, blue: 212 / 255, alpha: 1),
                       "the bars' band is painted over the material")
    }

    /// A background written for a translucent window tints its whole material
    /// - under the pages and around the floating sidebar - and lets it show;
    /// another window wears it as its own background, and one that lets the
    /// desktop through is no longer opaque.
    @MainActor
    func testAWindowsBackgroundTintsItsMaterial() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var stack = navigation([page("home", title: "Home")])
        stack.properties[.barBackground] = .color(red: 81, green: 43, blue: 212, alpha: 255)
        let tint = MemberValue.color(red: 81, green: 43, blue: 212, alpha: 38)
        host.applyForTesting(windowTree(flyout(
            presented: true,
            menu: page("menu", title: "Menu"),
            detail: stack), translucent: true, background: tint))

        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        let content = try XCTUnwrap(window.contentView as? AppKitWindowContentView)
        content.layoutSubtreeIfNeeded()
        let material = try XCTUnwrap(content.materialForTesting)
        let over = try XCTUnwrap(content.materialTintForTesting, "no tint over the material")
        XCTAssertFalse(over.isHidden)
        XCTAssertEqual(over.frame, material.bounds, "the tint covers the whole material")
        XCTAssertEqual(over.layer?.backgroundColor?.alpha ?? 0, 38.0 / 255.0, accuracy: 0.001)
        XCTAssertEqual(window.backgroundColor, .clear)

        host.applyForTesting(windowTree(flyout(
            presented: true,
            menu: page("menu", title: "Menu"),
            detail: stack), translucent: false, background: tint))
        XCTAssertEqual(window.backgroundColor, NSColor(srgbRed: 81 / 255, green: 43 / 255, blue: 212 / 255,
                                                       alpha: 38 / 255), "the window's own background")
        XCTAssertFalse(window.isOpaque, "the desktop shows through the color's alpha")
        XCTAssertNil(content.materialForTesting)
    }

    /// The detail meets a floating sidebar: its page and its band begin at the
    /// sidebar's trailing edge, the window's margin standing only between the
    /// sidebar and the window's own edges.
    @MainActor
    func testTheDetailMeetsAFloatingSidebar() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var stack = navigation([page("home", title: "Home")])
        stack.properties[.barBackground] = .color(
            red: 54, green: 42, blue: 86, alpha: 255)
        host.applyForTesting(tree(flyout(
            presented: true,
            menu: page("menu", title: "Menu"),
            detail: stack), width: 1200))

        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        window.setContentSize(NSSize(width: 1200, height: 800))
        window.contentView?.layoutSubtreeIfNeeded()

        let split = try XCTUnwrap(
            host.viewForTesting(id: .named("flyout")) as? AppKitSidebarView)
        let panes = split.splitController.splitViewItems.map(\.viewController.view)
        let sidebar = panes[0].convert(panes[0].bounds, to: nil)
        let detail = try XCTUnwrap(panes[1] as? AppKitPaneView)
        let shown = try XCTUnwrap(host.viewForTesting(id: .named("navigation")))
        XCTAssertEqual(shown.convert(shown.bounds, to: nil).minX, sidebar.maxX,
                       "the page begins at the sidebar's edge")
        XCTAssertEqual(detail.barBand.minX, 0, "and so does the band")
        // Whether the sidebar floats is AppKit's, and the hosted runner's draws it at the window's edge.
        try XCTSkipIf(
            ProcessInfo.processInfo.environment["CI"] != nil && sidebar.minX == 0,
            """
            this runner's AppKit draws the sidebar at the window's edge (\
            \(ProcessInfo.processInfo.operatingSystemVersionString), Reduce Transparency \
            \(NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency)); the page and its band met it there
            """)
        XCTAssertGreaterThan(sidebar.minX, 0, "the sidebar floats in the window's margin")
    }

    /// A page in a sidebar view's column stands clear of the window's bar over its pane, and under it where its own
    /// layout ignores the safe area - as a window's page does.
    @MainActor
    func testAColumnsPageRunsUnderTheBarWhereItIgnoresTheSafeArea() throws {
        func top(ignoring edges: SafeAreaEdges) throws -> CGFloat {
            let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
            defer { host.finish() }
            var column = HostPatch(id: .named("column"), type: .stack)
            column.properties[.ignoresSafeArea] = edges.memberValue
            var home = page("home", title: "Home")
            home.children = .arranged([column])
            host.applyForTesting(tree(flyout(
                presented: true, menu: page("menu", title: "Menu"), detail: navigation([home])), width: 1200))

            let window = try XCTUnwrap(host.windowsForTesting.first?.window)
            window.setContentSize(NSSize(width: 1200, height: 800))
            window.contentView?.layoutSubtreeIfNeeded()
            let shown = try XCTUnwrap(host.viewForTesting(id: .named("navigation")))
            return shown.frame.minY
        }

        let clear = try top(ignoring: [])
        XCTAssertGreaterThan(clear, 0, "clear of the bar over its pane")
        XCTAssertEqual(try top(ignoring: .all), 0, "and under it, ignoring the safe area")
    }

    @MainActor
    func testUserTabSelectionReportsTheSelectedIndexOnce() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(tree(tabbed([
            page("home", title: "Home", events: 100),
            page("browse", title: "Browse", events: 200),
        ], selected: 0, changed: 9)))

        let tabs = try XCTUnwrap(
            host.viewForTesting(id: .named("tabs")) as? AppKitTabView)
        tabs.selectForTesting(1)

        XCTAssertEqual(tabs.selectedIndexForTesting, 1)
    }

    /// A tabbed view on the window's page path shows its tabs in a row
    /// beneath the window's toolbar - beneath the title bar where there is no
    /// sidebar view - one select-one segmented control sharing the width
    /// equally, and none on its content, where nothing is painted. Choosing in
    /// the row is the user choosing.
    @MainActor
    func testAWindowsTabViewSelectsFromTheRowBeneathItsToolbar() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }
        let pages = [
            page("home", title: "Home", events: 100),
            page("browse", title: "Browse", events: 200),
        ]

        var painted = tabbed(pages, selected: 0, changed: 9)
        painted.properties[.barBackground] = .color(red: 54, green: 42, blue: 86, alpha: 255)
        host.applyForTesting(tree(painted))

        let controller = try XCTUnwrap(host.windowsForTesting.first)
        let row = controller.tabRowForTesting
        let control = row.controlForTesting
        XCTAssertTrue(controller.tabRowStandsInTitleBarForTesting)
        XCTAssertEqual(controller.tabRowAccessoryForTesting?.preferredScrollEdgeEffectStyle, .soft)
        XCTAssertEqual(control.trackingMode, .selectOne)
        XCTAssertEqual(control.segmentDistribution, .fillEqually)
        XCTAssertEqual(
            (0..<control.segmentCount).map { control.label(forSegment: $0) },
            ["Home", "Browse"])
        XCTAssertEqual(control.selectedSegment, 0)

        let tabs = try XCTUnwrap(
            host.viewForTesting(id: .named("tabs")) as? AppKitTabView)
        XCTAssertFalse(tabs.showsTabsForTesting)
        XCTAssertNil(tabs.layer?.backgroundColor, "the tab row and the tab view are the system's")

        row.chooseForTesting(1)
        XCTAssertEqual(tabs.selectedIndexForTesting, 1)

        host.applyForTesting(tree(tabbed(pages, selected: 1, changed: 9)))
        XCTAssertEqual(control.selectedSegment, 1)
    }

    /// A tab the user selects changes the window's chrome at once - its
    /// title and its row - whether or not the application binds the selection
    /// and renders again.
    @MainActor
    func testAUserSelectedTabRenamesTheWindowAtOnce() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var unbound = tabbed([
            page("home", title: "Home", events: 100),
            page("browse", title: "Browse", events: 200),
        ], selected: 0)
        unbound.events = .replace([:])
        unbound.properties[.selectedTab] = nil
        host.applyForTesting(tree(unbound))

        let controller = try XCTUnwrap(host.windowsForTesting.first)
        XCTAssertEqual(controller.window?.title, "Home")

        controller.tabRowForTesting.chooseForTesting(1)
        XCTAssertEqual(controller.window?.title, "Browse")
        XCTAssertEqual(controller.tabRowForTesting.controlForTesting.selectedSegment, 1)

        controller.tabRowForTesting.chooseForTesting(0)
        XCTAssertEqual(controller.window?.title, "Home")
    }

    /// A tabbed view pushed onto the stack in a sidebar view's detail keeps below
    /// the row its tabs stand in, and the page left when it is popped rises
    /// back beneath the toolbar: the row coming and going changes the detail's
    /// safe area, and the detail lays its page out again in it.
    @MainActor
    func testATabbedPageOnTheDetailsStackKeepsBelowItsTabRow() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        let menu = page("menu", title: "Menu", events: 100)
        let home = page("home", title: "Home", events: 200)
        host.applyForTesting(tree(flyout(
            presented: true, menu: menu, detail: navigation([home])), width: 1200))
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        window.setContentSize(NSSize(width: 1200, height: 800))
        window.contentView?.layoutSubtreeIfNeeded()

        let pushed = tabbed([
            page("example", title: "Example", events: 300),
            page("code", title: "In Code", events: 400),
        ], selected: 0)
        host.applyForTesting(tree(flyout(
            presented: true, menu: menu, detail: navigation([home, pushed])), width: 1200))
        window.contentView?.layoutSubtreeIfNeeded()

        let split = try XCTUnwrap(
            host.viewForTesting(id: .named("flyout")) as? AppKitSidebarView)
        let row = try XCTUnwrap(split.detailRowForTesting)
        let rowFrame = row.convert(row.bounds, to: nil)
        let tabs = try XCTUnwrap(host.viewForTesting(id: .named("tabs")))
        XCTAssertGreaterThan(rowFrame.height, 0)
        XCTAssertLessThanOrEqual(
            tabs.convert(tabs.bounds, to: nil).maxY, rowFrame.minY,
            "the pushed tabbed view keeps below its tab row")

        host.applyForTesting(tree(flyout(
            presented: true, menu: menu, detail: navigation([home])), width: 1200))
        window.contentView?.layoutSubtreeIfNeeded()
        let shown = try XCTUnwrap(host.viewForTesting(id: .named("home")))
        XCTAssertNil(split.detailRowForTesting)
        XCTAssertGreaterThan(
            shown.convert(shown.bounds, to: nil).maxY, rowFrame.minY,
            "the page left rises back beneath the toolbar")
    }

    /// A tabbed view in a sidebar view's detail shows its tabs in the row
    /// beneath the toolbar - across that column as its own accessory - and a
    /// detail that is no tabbed view takes the row away; a tabbed view in the
    /// sidebar keeps its tabs on its content.
    @MainActor
    func testATabbedDetailShowsItsTabsBeneathTheToolbar() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(tree(flyout(
            presented: true,
            menu: page("menu", title: "Menu", events: 100),
            detail: tabbed([
                page("home", title: "Home", events: 200),
                page("browse", title: "Browse", events: 300),
            ], selected: 0))))

        let controller = try XCTUnwrap(host.windowsForTesting.first)
        let split = try XCTUnwrap(
            host.viewForTesting(id: .named("flyout")) as? AppKitSidebarView)
        XCTAssertEqual(controller.tabRowForTesting.controlForTesting.segmentCount, 2)
        XCTAssertTrue(split.detailRowForTesting === controller.tabRowForTesting)
        XCTAssertTrue(controller.tabRowSplitForTesting === split)
        XCTAssertFalse(controller.tabRowStandsInTitleBarForTesting)
        XCTAssertEqual(split.detailRowAccessoryForTesting?.preferredScrollEdgeEffectStyle, .soft)

        host.applyForTesting(tree(flyout(
            presented: true,
            menu: page("menu", title: "Menu", events: 100),
            detail: page("detail", title: "Detail", events: 400))))
        XCTAssertFalse(controller.tabRowStandsInTitleBarForTesting)
        XCTAssertNil(split.detailRowForTesting)

        host.applyForTesting(tree(flyout(
            presented: true,
            menu: tabbed([
                page("near", title: "Near", events: 500),
                page("far", title: "Far", events: 600),
            ], selected: 0, changed: 904, id: "sidebar-tabs"),
            detail: page("detail", title: "Detail", events: 400))))
        let sidebarTabs = try XCTUnwrap(
            host.viewForTesting(id: .named("sidebar-tabs")) as? AppKitTabView)
        XCTAssertTrue(sidebarTabs.showsTabsForTesting)
        XCTAssertFalse(controller.tabRowStandsInTitleBarForTesting)
    }

    @MainActor
    func testATabViewInsideATabShowsItsTabsOnItsContent() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(tree(tabbed([
            tabbed([
                page("home", title: "Home", events: 100),
                page("more", title: "More", events: 300),
            ], selected: 0, changed: 903, id: "inner"),
            page("browse", title: "Browse", events: 200),
        ], selected: 0)))

        let inner = try XCTUnwrap(
            host.viewForTesting(id: .named("inner")) as? AppKitTabView)
        let outer = try XCTUnwrap(
            host.viewForTesting(id: .named("tabs")) as? AppKitTabView)
        XCTAssertTrue(inner.showsTabsForTesting)
        XCTAssertEqual(inner.tabLabelsForTesting, ["Home", "More"])
        XCTAssertFalse(outer.showsTabsForTesting)

        inner.selectForTesting(1)
    }

    /// Each of a window's tabs shows its glyph beside its title, the tabs
    /// sharing the row's width equally: the picture as a template the system
    /// tints, at a glyph's height, the tab's own picture left as it is. A tab
    /// is a capsule on macOS 26 and later, and a row across a column is as
    /// tall as its tabs.
    @MainActor
    func testATabShowsItsGlyphBesideItsTitle() {
        let picture = NSImage(size: NSSize(width: 48, height: 48))
        let row = AppKitTabsView(frame: NSRect(x: 0, y: 0, width: 600, height: 40))
        row.apply(AppKitWindowTabs(
            titles: ["Home", "Browse"],
            images: [picture, nil],
            selected: 0,
            select: { _ in }))

        let control = row.controlForTesting
        XCTAssertEqual(control.segmentDistribution, .fillEqually)
        XCTAssertEqual(control.label(forSegment: 0), "Home")
        XCTAssertEqual(control.image(forSegment: 0)?.isTemplate, true)
        XCTAssertEqual(control.image(forSegment: 0)?.size.height, NSImage.glyphHeight)
        XCTAssertNil(control.image(forSegment: 1))
        XCTAssertFalse(picture.isTemplate)
        XCTAssertEqual(picture.size, NSSize(width: 48, height: 48))
        XCTAssertEqual(row.frame.height, control.fittingSize.height)
        XCTAssertEqual(control.borderShape, .capsule)
    }

    /// A tab is named by the title and the icon of what it shows - a page,
    /// or an arrangement of pages: its caption and its glyph.
    @MainActor
    func testATabIsNamedByTheTitleAndIconOfWhatItShows() throws {
        let host = testRuntime(
            resourceDirectory: TestPictures.directory,
            presentsWindows: false)
        defer { host.finish() }

        var library = navigation([page("shelf", title: "Shelf", events: 100)])
        library.properties[PageElementContract.title.token] = .string("Library")
        library.properties[.icon] = .string("books.png")
        var mail = flyout(
            presented: true,
            menu: page("folders", title: "Folders", events: 200),
            detail: page("inbox", title: "Inbox", events: 300))
        mail.properties[PageElementContract.title.token] = .string("Mail")
        mail.properties[.icon] = .string("mail.png")
        var more = tabbed(
            [page("settings", title: "Settings", events: 400)],
            selected: 0,
            changed: 903,
            id: "more")
        more.properties[PageElementContract.title.token] = .string("More")
        more.properties[.icon] = .string("more.png")
        var home = page("home", title: "Home", events: 500)
        home.properties[.icon] = .string("home.png")
        host.applyForTesting(tree(tabbed([library, mail, more, home], selected: 3)))

        let tabs = try XCTUnwrap(
            host.viewForTesting(id: .named("tabs")) as? AppKitTabView)
        XCTAssertEqual(tabs.tabLabelsForTesting, ["Library", "Mail", "More", "Home"])
        let row = try XCTUnwrap(host.windowsForTesting.first).tabRowForTesting.controlForTesting
        XCTAssertEqual(
            (0..<row.segmentCount).map { row.label(forSegment: $0) },
            ["Library", "Mail", "More", "Home"])
        XCTAssertEqual((0..<row.segmentCount).filter { row.image(forSegment: $0) != nil }, [0, 1, 2, 3])
    }

    /// A navigation stack, a tabbed view and a sidebar view carry their
    /// accessibility identifier on the native view that presents them.
    @MainActor
    func testAnArrangementCarriesItsAccessibilityIdentifier() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var stack = navigation([page("shelf", title: "Shelf", events: 100)])
        stack.properties[.accessibilityIdentifier] = .string("arrangement.stack")
        var tabs = tabbed([stack], selected: 0)
        tabs.properties[.accessibilityIdentifier] = .string("arrangement.tabs")
        var split = flyout(
            presented: true,
            menu: page("folders", title: "Folders", events: 200),
            detail: tabs)
        split.properties[.accessibilityIdentifier] = .string("arrangement.split")
        host.applyForTesting(tree(split))

        XCTAssertEqual(
            host.viewForTesting(id: .named("navigation"))?.accessibilityIdentifier(),
            "arrangement.stack")
        XCTAssertEqual(
            host.viewForTesting(id: .named("tabs"))?.accessibilityIdentifier(),
            "arrangement.tabs")
        XCTAssertEqual(
            host.viewForTesting(id: .named("flyout"))?.accessibilityIdentifier(),
            "arrangement.split")
    }

    /// A page holds what it shows across all of it and paints its
    /// background color behind it.
    @MainActor
    func testAPagesContentFillsItAndItsBackgroundReachesItsView() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var painted = HostPatch(id: .named("painted"), type: .page)
        painted.properties = [.background: .color(red: 51, green: 102, blue: 153, alpha: 255)]
        painted.children = .arranged([HostPatch(id: .named("content"), type: .rectangle)])
        host.applyForTesting(tree(painted))

        let native = try XCTUnwrap(host.viewForTesting(id: .named("painted")))
        let content = try XCTUnwrap(host.viewForTesting(id: .named("content")))
        native.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        native.layoutSubtreeIfNeeded()

        XCTAssertEqual(content.frame, native.bounds)
        assertChannels(channels(native.layer?.backgroundColor), [0.2, 0.4, 0.6, 1])
    }

    @MainActor
    func testUserFlyoutToggleReportsItsSettledValueOnce() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(tree(flyout(
            presented: false,
            menu: page("menu", events: 100),
            detail: page("detail", events: 200),
            changed: 9), width: 600))

        let flyout = try XCTUnwrap(
            host.viewForTesting(id: .named("flyout")) as? AppKitSidebarView)
        flyout.toggleForTesting()

        XCTAssertTrue(flyout.isEffectivelyPresentedForTesting)
    }

    @MainActor
    func testSidebarUsesTheSystemSplitViewController() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(tree(flyout(
            presented: false,
            menu: page("menu", events: 100),
            detail: page("detail", events: 200)), width: 600))

        let controller = try XCTUnwrap(host.windowsForTesting.first)
        let content = try XCTUnwrap(controller.window?.contentView)
        let flyout = try XCTUnwrap(
            host.viewForTesting(id: .named("flyout")) as? AppKitSidebarView)
        let split = flyout.splitController
        let toolbar = controller.toolbarForTesting
        content.layoutSubtreeIfNeeded()

        XCTAssertTrue(split.view.superview === flyout)
        XCTAssertEqual(split.splitViewItems.count, 2)
        XCTAssertEqual(split.splitViewItems[0].behavior, .sidebar)
        XCTAssertTrue(split.splitViewItems[0].allowsFullHeightLayout)
        XCTAssertTrue(split.splitViewItems[0].canCollapse)
        XCTAssertTrue(split.splitViewItems[0].isCollapsed)
        XCTAssertFalse(split.splitViewItems[1].isCollapsed)
        XCTAssertEqual(flyout.frame, content.bounds)
        XCTAssertTrue(toolbar.sidebarForTesting === split)
        XCTAssertEqual(
            Array(toolbar.identifiersForTesting.prefix(2)),
            [.toggleSidebar, .sidebarTrackingSeparator])
    }

    /// The system toggle hides a sidebar the host showed for a wide window,
    /// and the user's answer stands: nothing forces it back.
    @MainActor
    func testTheUserMayHideTheSidebarOfAWideWindow() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(tree(flyout(
            presented: false,
            menu: page("menu", events: 100),
            detail: page("detail", events: 200),
            changed: 9), width: 900))
        let flyout = try XCTUnwrap(
            host.viewForTesting(id: .named("flyout")) as? AppKitSidebarView)
        host.windowsForTesting.first?.window?.contentView?.layoutSubtreeIfNeeded()
        XCTAssertTrue(flyout.isEffectivelyPresentedForTesting)

        flyout.toggleForTesting()
        flyout.needsLayout = true
        flyout.layoutSubtreeIfNeeded()

        XCTAssertFalse(flyout.isEffectivelyPresentedForTesting)
    }

    @MainActor
    func testWideFlyoutUsesTheNativeSidebarAndSettlesItsBinding() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(tree(flyout(
            presented: false,
            menu: page("menu", events: 100),
            detail: navigation([page("detail", events: 200)]),
            changed: 9), width: 900))

        let flyout = try XCTUnwrap(
            host.viewForTesting(id: .named("flyout")) as? AppKitSidebarView)
        host.windowsForTesting.first?.window?.contentView?.layoutSubtreeIfNeeded()

        XCTAssertTrue(flyout.isEffectivelyPresentedForTesting)
        XCTAssertGreaterThanOrEqual(flyout.sidebarWidthForTesting, 260)
    }

    /// A search field in the title's place stands as the toolbar's own search item's field, which AppKit draws as
    /// its rounded field; any other title view stands as a plain item's view.
    @MainActor
    func testATitleSearchFieldIsTheToolbarsSearchItem() throws {
        let searching = State(wrappedValue: true)
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Page").titleView {
                    if searching.wrappedValue { SearchField("").id("query") } else { Text("Title") }
                }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let toolbar = try XCTUnwrap(host.windowsForTesting.first?.toolbarForTesting)
        let search = try XCTUnwrap(host.viewForTesting(id: .named("query")) as? AppKitSearchFieldView)

        let item = try XCTUnwrap(toolbar.itemForTesting(AppKitWindowToolbar.center) as? NSSearchToolbarItem)
        XCTAssertTrue(item.searchField === search, "our field, the search item's")

        searching.wrappedValue = false
        host.runtime.pump.turn()
        let plain = try XCTUnwrap(toolbar.itemForTesting(AppKitWindowToolbar.center))
        XCTAssertFalse(plain is NSSearchToolbarItem)
        XCTAssertNotNil(plain.view, "the label's view")
    }

    /// A SEARCH FIELD THE TOOLBAR ADOPTS TAKES INPUT AS ITS ELEMENT SAYS: AppKit's search item enables the field it
    /// is given, and the field is put back - in the title's place and as the bar's search alike.
    @MainActor
    func testASearchFieldTheToolbarAdoptsTakesInputAsItsElementSays() throws {
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Page")
                    .titleView { SearchField("").isEnabled(false).id("title") }
                    .toolbar { SearchField("").isEnabled(false).id("bar") }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let toolbar = try XCTUnwrap(host.windowsForTesting.first?.toolbarForTesting)
        for (id, place) in [("title", AppKitWindowToolbar.center), ("bar", AppKitWindowToolbar.search)] {
            let search = try XCTUnwrap(host.viewForTesting(id: .named(id)) as? AppKitSearchFieldView)
            let item = try XCTUnwrap(toolbar.itemForTesting(place) as? NSSearchToolbarItem)
            XCTAssertTrue(item.searchField === search, "\(id): the search item's field")
            XCTAssertFalse(search.isEnabled, "\(id): it takes no input")
        }
    }

    /// The page's search on its bar is the toolbar's last item, a search item holding the field; what is typed there
    /// lands on its state.
    @MainActor
    func testTheBarsSearchIsTheToolbarsLastSearchItem() throws {
        let query = State(wrappedValue: "")
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Page").toolbar {
                    Button("Add") {}
                    SearchField(query.projectedValue).id("search")
                }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let toolbar = try XCTUnwrap(host.windowsForTesting.first?.toolbarForTesting)
        let search = try XCTUnwrap(host.viewForTesting(id: .named("search")) as? AppKitSearchFieldView)
        let item = try XCTUnwrap(toolbar.itemForTesting(AppKitWindowToolbar.search) as? NSSearchToolbarItem)
        XCTAssertTrue(item.searchField === search, "our field, the search item's")
        XCTAssertEqual(toolbar.toolbar.items.last?.itemIdentifier, AppKitWindowToolbar.search, "at the bar's end")

        search.typeForTesting("rain")
        host.runtime.pump.turn()
        XCTAssertEqual(query.wrappedValue, "rain")
    }

    /// A MAC KEEPS ITS BAR'S SEARCH IN SIGHT: in a window narrower than its bar's actions beside the search, AppKit -
    /// which owns a window's overflow - keeps the search item at the bar's end and moves the actions that have no
    /// room behind its own chevron, as the Mac's applications stand their search.
    @MainActor
    func testAMacKeepsItsBarsSearchInSight() throws {
        let query = State(wrappedValue: "")
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Page").pageTitle("Notes").toolbar {
                    Button("Add") {}
                    Button("Share") {}
                    Button("Export") {}
                    SearchField(query.projectedValue).id("search")
                }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let controller = try XCTUnwrap(host.windowsForTesting.first)
        let window = try XCTUnwrap(controller.window)
        window.setContentSize(NSSize(width: 420, height: 400))
        window.layoutIfNeeded()
        window.displayIfNeeded()

        let toolbar = controller.toolbarForTesting.toolbar
        let spaces: Set<NSToolbarItem.Identifier> = [.space, .flexibleSpace]
        let visible = (toolbar.visibleItems ?? []).map(\.itemIdentifier).filter { !spaces.contains($0) }
        let items = toolbar.items.map(\.itemIdentifier).filter { !spaces.contains($0) }
        XCTAssertEqual(visible.last, AppKitWindowToolbar.search, "the search in sight at the end: \(visible.map(\.rawValue))")
        XCTAssertLessThan(visible.count, items.count, "actions with no room behind AppKit's chevron")
    }

    /// A PLAIN FIELD AS A TITLE VIEW STAYS PLAIN: the toolbar makes a search item only of a search field.
    @MainActor
    func testAPlainFieldAsATitleViewStaysPlain() throws {
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Page").titleView { TextField("").id("query") }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let toolbar = try XCTUnwrap(host.windowsForTesting.first?.toolbarForTesting)
        let item = try XCTUnwrap(toolbar.itemForTesting(AppKitWindowToolbar.center))
        XCTAssertFalse(item is NSSearchToolbarItem, "a plain field's own item")
        XCTAssertTrue(item.view is AppKitTextFieldView)
    }

    @MainActor
    func testNavigationUsesThePagesTitleViewAndToolbarItems() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var title = HostPatch(id: .named("title-label"), type: .text)
        title.properties[.text] = .string("Search title")
        var titleSlot = HostPatch(id: .named("title-slot"), type: .titleView)
        titleSlot.children = .arranged([title])

        var save = HostPatch(id: .named("save"), type: .toolbarButton)
        save.properties[.text] = .string("Save")
        save.events = .replace([.clicked: 50])
        var toolbar = HostPatch(id: .named("toolbar"), type: .toolbarGroup)
        toolbar.children = .arranged([save])

        var details = page("details", title: "Ignored", events: 200)
        var content = details.children.arrangedForTesting
        content.append(contentsOf: [titleSlot, toolbar])
        details.children = .arranged(content)

        host.applyForTesting(tree(navigation([
            page("home", events: 100),
            details,
        ])))

        let chrome = try XCTUnwrap(host.windowsForTesting.first).toolbarForTesting
        let customTitle = try XCTUnwrap(
            chrome.itemForTesting(AppKitWindowToolbar.center)?.view as? AppKitTextView)
        XCTAssertEqual(customTitle.stringValue, "Search title")
        XCTAssertEqual(chrome.actionTitlesForTesting, ["Save"])
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        XCTAssertEqual(window.title, "Ignored", "the title still names the window")
        XCTAssertEqual(window.titleVisibility, .hidden, "the title view stands in for it")

        let saveItem = try XCTUnwrap(chrome.itemForTesting(titled: "Save"))
        chrome.performForTesting(saveItem.itemIdentifier)
    }

    /// A layout standing in the toolbar stands at the size StateUI measures it at - AppKit measures a toolbar item's
    /// view by Auto Layout and warns of any at nothing - so it stands out of the toolbar while it holds nothing, and
    /// in it once it holds something.
    @MainActor
    func testALayoutInTheToolbarSaysItsSize() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        func details(_ words: [String]) -> HostPatch {
            var row = HostPatch(id: .named("row"), type: .stack)
            row.properties[StackContract.orientation.token] = Orientation.horizontal.memberValue
            row.children = .arranged(words.map { word in
                var label = HostPatch(id: .named(word), type: .text)
                label.properties[.text] = .string(word)
                return label
            })
            var slot = HostPatch(id: .named("title-slot"), type: .titleView)
            slot.children = .arranged([row])
            var page = page("details", title: "Details", events: 200)
            var content = page.children.arrangedForTesting
            content.append(slot)
            page.children = .arranged(content)
            return page
        }
        host.applyForTesting(tree(navigation([page("home", events: 100), details([])])))
        let chrome = try XCTUnwrap(host.windowsForTesting.first).toolbarForTesting
        XCTAssertNil(chrome.itemForTesting(AppKitWindowToolbar.center), "nothing held, no item")

        host.applyForTesting(tree(navigation([page("home", events: 100), details(["Search", "title"])])))
        let held = try XCTUnwrap(chrome.itemForTesting(AppKitWindowToolbar.center)?.view)
        XCTAssertGreaterThan(held.fittingSize.width, 40, "the words' room")
        XCTAssertGreaterThan(held.fittingSize.height, 10)
    }

    /// The page's actions are native toolbar items: each group by its order,
    /// a space between two groups, a leading group before the flexible space,
    /// and the overflow's behind the toolbar's own overflow menu, apart from
    /// the group before it.
    @MainActor
    func testThePagesGroupsStandInTheToolbarByTheirOrder() throws {
        let host = testRuntime(
            resourceDirectory: TestPictures.directory,
            presentsWindows: false)
        defer { host.finish() }

        func toolbarButton(
            _ id: String,
            title: String,
            enabled: Bool = true,
            destructive: Bool = false,
            icon: String? = nil
        ) -> HostPatch {
            var item = HostPatch(id: .named(id), type: .toolbarButton)
            item.properties = [
                .text: .string(title),
                .isEnabled: .bool(enabled),
                ActionElementContract.role.token: (destructive ? ActionRole.destructive : ActionRole.normal).memberValue,
            ]
            if let icon { item.properties[.icon] = .string(icon) }
            return item
        }
        func group(
            _ id: String, order: Double, at position: ToolbarPosition = .end, _ items: [HostPatch]
        ) -> HostPatch {
            var group = HostPatch(id: .named(id), type: .toolbarGroup)
            group.properties = [ToolbarGroupContract.order.token: .number(order), .position: .enumeration(position.rawValue)]
            group.children = .arranged(items)
            return group
        }

        var details = page("details", title: "Details", events: 200)
        details.children = .arranged(details.children.arrangedForTesting + [
            group("later", order: 1, [toolbarButton("save", title: "Save", enabled: false, icon: "save.png")]),
            group("tucked", order: 0, at: .overflow, [toolbarButton("delete", title: "Delete", destructive: true)]),
            group("first", order: 0, [toolbarButton("earlier", title: "Earlier")]),
            group("start", order: 0, at: .start, [toolbarButton("compose", title: "Compose")]),
        ])
        var stack = navigation([
            page("home", title: "Home", events: 100),
            details,
        ])
        stack.properties[.barForegroundColor] = .color(
            red: 51, green: 179, blue: 230, alpha: 255)
        host.applyForTesting(tree(stack))

        let chrome = try XCTUnwrap(host.windowsForTesting.first).toolbarForTesting
        let save = try XCTUnwrap(chrome.itemForTesting(titled: "Save"))
        let earlier = try XCTUnwrap(chrome.itemForTesting(titled: "Earlier"))
        let compose = try XCTUnwrap(chrome.itemForTesting(titled: "Compose"))
        let identifiers = chrome.identifiersForTesting

        XCTAssertEqual(chrome.actionTitlesForTesting, ["Compose", "Earlier", "Save"])
        XCTAssertEqual(chrome.overflowTitlesForTesting, ["Delete"])
        XCTAssertLessThan(
            try XCTUnwrap(identifiers.firstIndex(of: compose.itemIdentifier)),
            try XCTUnwrap(identifiers.firstIndex(of: .flexibleSpace)), "the leading group before the flexible space")
        let from = try XCTUnwrap(identifiers.firstIndex(of: earlier.itemIdentifier))
        let to = try XCTUnwrap(identifiers.firstIndex(of: save.itemIdentifier))
        XCTAssertEqual(identifiers[from...to].filter { $0 == .space }.count, 1, "a space between two groups")
        XCTAssertNil(chrome.itemForTesting(titled: "Delete"))
        let overflow = try XCTUnwrap(identifiers.firstIndex(of: AppKitWindowToolbar.overflow))
        XCTAssertEqual(identifiers[overflow - 1], .space, "the overflow apart from the group before it")
        XCTAssertFalse(save.isEnabled)
        XCTAssertNotNil(save.image)
        XCTAssertTrue(save.isBordered)
        XCTAssertEqual(earlier.title, "Earlier")
        XCTAssertTrue(earlier.isBordered)
    }

    /// A menu on the bar at the page's foot opens as it does on the window's: its click opening it where its button
    /// has none of its own, a split button's from an arrow beside it - the button's click its own - and one behind
    /// More a submenu of the entries it shows there; EVERY CONTROL OF THE FOOT BARE AT REST, its ground under the
    /// pointer - a setting's on while it is on.
    @MainActor
    func testAMenuOnTheBottomToolbarOpensAsOnTheWindowsBar() throws {
        let heard = Received<String>()
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Files")
                    .toolbar(.bottom) {
                        Menu("Sort") { Button("A to Z") {} }
                        Button("Save") { heard.values.append("save") }
                            .menu { Button("Save as") {} }
                        ToolbarToggle("Pin", isOn: State(wrappedValue: true).projectedValue)
                        Menu("Share") { Button("Mail") {} }.placement(at: .overflow)
                    }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let foot = try XCTUnwrap(host.windowsForTesting.first?.window?.contentView.flatMap(Self.bottomToolbar))
        func control(_ title: String) -> NSView? {
            func search(_ view: NSView) -> NSView? {
                if let split = view as? AppKitBarSplit, split.button.toolTip == title { return split }
                if let button = view as? NSButton, button.toolTip == title { return button }
                return view.subviews.lazy.compactMap(search).first
            }
            return search(foot)
        }

        let sort = try XCTUnwrap(control("Sort") as? AppKitBarMenuButton, "a click opening a menu")
        let watch = MenuWatch()
        defer { watch.stop() }
        XCTAssertTrue(sort.accessibilityPerformShowMenu())
        XCTAssertEqual(watch.opened, ["A to Z"], "Sort's menu opened")

        let save = try XCTUnwrap(control("Save") as? AppKitBarSplit, "a button and its arrow apart")
        save.button.performClick(nil)
        XCTAssertEqual(heard.values, ["save"], "its click its own")
        XCTAssertTrue(save.arrow.accessibilityPerformShowMenu())
        XCTAssertEqual(watch.opened, ["Save as"], "its arrow opens its menu")
        XCTAssertEqual(save.arrow.accessibilityLabel(), "Save", "the arrow named by its action")
        XCTAssertEqual(save.arrow.accessibilityRole(), .menuButton, "a menu's button to assistive technology")
        XCTAssertEqual(sort.accessibilityRole(), .menuButton)

        // The keyboard presses a focused button by its click: each opens its menu so.
        let keyed = MenuWatch()
        defer { keyed.stop() }
        sort.performClick(nil)
        XCTAssertEqual(keyed.opened, ["A to Z"], "Sort's menu by the keyboard")
        save.arrow.performClick(nil)
        XCTAssertEqual(keyed.opened, ["Save as"], "the arrow's menu by the keyboard")

        let pin = try XCTUnwrap(control("Pin") as? NSButton)
        XCTAssertEqual(pin.state, .on, "a setting on while it is on")
        let share = try XCTUnwrap(foot.overflowMenuForTesting.items.first { $0.title == "Share" })
        XCTAssertEqual(share.submenu?.items.map(\.title), ["Mail"], "behind More, a submenu")

        let buttons = Self.buttons(in: foot)
        XCTAssertEqual(buttons.count, 5, "Sort, Save and its arrow, Pin, More - every one read")
        for button in buttons {
            XCTAssertEqual(button.bezelStyle, .accessoryBarAction, "\(button.toolTip ?? "?") an accessory bar control")
            XCTAssertTrue(button.showsBorderOnlyWhileMouseInside, "\(button.toolTip ?? "?") bare at rest")
        }
    }

    /// An item showing its words alone stands on the window's bar with no picture, its words in its button; behind
    /// the overflow, an entry of its menu, it keeps its picture as every entry there.
    @MainActor
    func testAnItemShowingItsWordsAloneStandsWithoutItsPicture() throws {
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Files").toolbar {
                    Button("Save") {}.icon(.download).shows(.textOnly)
                    Button("Share") {}.icon(.add).shows(.textOnly).placement(at: .overflow)
                }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let toolbar = try XCTUnwrap(host.windowsForTesting.first).toolbarForTesting
        let save = try XCTUnwrap(toolbar.itemForTesting(titled: "Save"))
        let more = try XCTUnwrap(toolbar.itemForTesting(AppKitWindowToolbar.overflow) as? NSMenuToolbarItem)

        XCTAssertNil(save.image, "on the bar, no picture")
        XCTAssertEqual(save.title, "Save", "its words in its button")
        XCTAssertNotNil(more.menu.items.first { $0.title == "Share" }?.image, "behind the overflow, its picture")
    }

    /// A held menu on the bar at the page's foot is held as on the window's: no arrow and no split, its click its own,
    /// and assistive technology asking for its menu opens it - bare at rest as its neighbors.
    @MainActor
    func testALongPressMenuOnTheBottomToolbarKeepsItsClickItsOwn() throws {
        let heard = Received<String>()
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Files")
                    .toolbar(.bottom) {
                        Button("Copy") { heard.values.append("copy") }
                            .contextMenu { Button("Copy as") {} }
                    }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let foot = try XCTUnwrap(host.windowsForTesting.first?.window?.contentView.flatMap(Self.bottomToolbar))
        let copy = try XCTUnwrap(Self.buttons(in: foot).first { $0.toolTip == "Copy" })
        XCTAssertFalse(copy is AppKitBarMenuButton || copy.superview is AppKitBarSplit, "no arrow and no split")
        XCTAssertEqual(copy.bezelStyle, NSButton.BezelStyle.accessoryBarAction, "an accessory bar control as its neighbors")
        XCTAssertTrue(copy.showsBorderOnlyWhileMouseInside, "bare at rest")
        copy.performClick(nil)
        XCTAssertEqual(heard.values, ["copy"], "its click its own")

        let watch = MenuWatch()
        defer { watch.stop() }
        XCTAssertTrue(copy.accessibilityPerformShowMenu())
        XCTAssertEqual(watch.opened, ["Copy as"], "its menu opened")
    }

    /// The bar at the foot under `view`, where it shows anything.
    private static func bottomToolbar(_ view: NSView) -> AppKitBottomToolbar? {
        if let bar = view as? AppKitBottomView, bar.showsAnything { return bar.toolbar }
        return view.subviews.lazy.compactMap(bottomToolbar).first
    }

    /// The buttons under `view`, in the order they stand.
    private static func buttons(in view: NSView) -> [NSButton] {
        (view as? NSButton).map { [$0] } ?? view.subviews.flatMap(buttons(in:))
    }

    /// Groups placed behind a bar's More are sections of its menu, a line between two - on the window's bar and on
    /// the bar at the page's foot.
    @MainActor
    func testGroupsBehindTheOverflowAreSectionsOfItsMenu() throws {
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Files")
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
        let controller = try XCTUnwrap(host.windowsForTesting.first)
        let said = { (items: [NSMenuItem]) in items.map { $0.isSeparatorItem ? "-" : $0.title } }

        let more = try XCTUnwrap(
            controller.toolbarForTesting.itemForTesting(AppKitWindowToolbar.overflow) as? NSMenuToolbarItem)
        XCTAssertEqual(said(more.menu.items), ["Rename", "Move", "-", "Delete"])
        func bottomToolbar(_ view: NSView) -> AppKitBottomToolbar? {
            if let bar = view as? AppKitBottomView, bar.showsAnything { return bar.toolbar }
            return view.subviews.lazy.compactMap(bottomToolbar).first
        }
        let foot = try XCTUnwrap(controller.window?.contentView.flatMap(bottomToolbar))
        XCTAssertEqual(said(foot.overflowMenuForTesting.items), ["Share", "-", "Print"])
    }

    @MainActor
    func testVisiblePageBuildsNativeNestedMenuItems() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var save = HostPatch(id: .named("save"), type: .menuItem)
        save.menuKey = .name("save")
        save.properties[.text] = .string("Save")
        save.events = .replace([.clicked: 60])
        let separator = HostPatch(id: .named("separator"), type: .menuSeparator)
        var recentFile = HostPatch(id: .named("recent-file"), type: .menuItem)
        recentFile.menuKey = .name("recent-file")
        recentFile.properties[.text] = .string("notes.txt")
        var recent = HostPatch(id: .named("recent"), type: .menu)
        recent.menuKey = .name("recent")
        recent.properties[.text] = .string("Recent")
        recent.children = .arranged([recentFile])
        var file = HostPatch(id: .named("file"), type: .menu)
        file.menuKey = .name("file")
        file.properties[.text] = .string("File")
        file.children = .arranged([save, separator, recent])
        var menus = HostPatch(id: .named("menus"), type: .menuBar)
        menus.children = .arranged([file])

        var details = page("details", events: 200)
        var content = details.children.arrangedForTesting
        content.append(menus)
        details.children = .arranged(content)

        host.applyForTesting(tree(navigation([
            page("home", events: 100),
            details,
        ])))

        let menu = try XCTUnwrap(host.windowsForTesting.first?.pageMenuItemsForTesting.first)
        XCTAssertEqual(menu.title, "File")
        XCTAssertEqual(menu.submenu?.items.map(\.title), ["Save", "", "Recent"])
        XCTAssertEqual(menu.submenu?.items.last?.submenu?.items.map(\.title), ["notes.txt"])

        menu.submenu?.performActionForItem(at: 0)
    }

    @MainActor
    func testSheetsMoveVisibilityBetweenRootAndTopSheet() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(tree(page("root", events: 100)))

        host.applyForTesting(tree(
            page("root", events: 100),
            modals: [page("sheet", events: 200)]))
        XCTAssertEqual(host.windowsForTesting.first?.modalCountForTesting, 1)

        host.applyForTesting(tree(
            page("root", events: 100),
            modals: [page("sheet", events: 200), page("about", events: 300)]))

        host.applyForTesting(tree(page("root", events: 100), modals: []))
        XCTAssertEqual(host.windowsForTesting.first?.modalCountForTesting, 0)
    }

    /// A sheet stands as large as its page asks, within the room AppKit's sheet has - here the least, its words few -
    /// and one holding a stack, whose pages come and go, at the standard size, held within the window.
    @MainActor
    func testASheetStandsAsLargeAsItsPageAndAStacksAtTheStandardSize() throws {
        let host = AppKitRuntime.running {
            Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) { Text("A note") }
        }
        defer { host.finish() }
        let sheet = try XCTUnwrap(host.windowsForTesting.first?.modalsForTesting.first?.window)
        XCTAssertEqual(sheet.contentLayoutRect.size, NSSize(width: 320, height: 180))

        let stacked = AppKitRuntime.running {
            Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) { Text("Root") } destination: { _ in Text("Next") }
            }
        }
        defer { stacked.finish() }
        let stackSheet = try XCTUnwrap(stacked.windowsForTesting.first?.modalsForTesting.first?.window)
        let around = try XCTUnwrap(stacked.windowsForTesting.first?.window).contentLayoutRect.size
        XCTAssertEqual(
            stackSheet.contentLayoutRect.size,
            NSSize(width: min(560, around.width - 48), height: min(480, around.height - 48)),
            "the standard size, within the window it hangs from")
    }

    /// A popover whose page is larger than any screen stands within the screen: AppKit raises over a frame past its
    /// 32-bit points, which ends the application, and a popover larger than the screen shows no more of itself.
    @MainActor
    func testAPopoverLargerThanAnyScreenStandsWithinIt() throws {
        let host = AppKitRuntime.running {
            Text("Beneath").popover(isPresented: State(wrappedValue: true).projectedValue) {
                Text("Wide").width(1e12).height(1e12)
            }
        }
        defer { host.finish() }
        for _ in 0..<3 { host.runtime.pump.turn() }
        let popover = try XCTUnwrap(host.runtime.tree.root?.first(type: .popover)?.native as? AppKitElement)
        XCTAssertTrue(popover.shownPopover?.isShown ?? false, "it stands")
        let screen = try XCTUnwrap(NSScreen.main).visibleFrame.size
        let shown = try XCTUnwrap(popover.view?.window).frame.size
        XCTAssertLessThanOrEqual(shown.width, screen.width)
        XCTAssertLessThanOrEqual(shown.height, screen.height)
    }

    /// A stack in a sheet brings its bar to the sheet: the top page names the sheet, the way back returns to the
    /// page beneath, and the close button takes the sheet away, false onto its state.
    @MainActor
    func testAStackInASheetBringsItsBar() throws {
        let (shows, path) = (State(wrappedValue: true), State(wrappedValue: [Int]()))
        let host = AppKitRuntime.running {
            Text("Beneath").sheet(isPresented: shows.projectedValue) {
                NavigationStack(path.projectedValue) {
                    Text("Root").pageTitle("Root")
                } destination: { number in
                    Text("Page \(number)").pageTitle("Pushed").id("pushed")
                }
            }
        }
        defer { host.finish() }
        let sheet = try XCTUnwrap(host.windowsForTesting.first?.modalsForTesting.first)
        let toolbar = sheet.toolbarForTesting
        XCTAssertTrue(sheet.window?.toolbar === toolbar.toolbar, "the stack's bar")
        XCTAssertEqual(sheet.window?.title, "Root")
        XCTAssertNil(toolbar.itemForTesting(AppKitWindowToolbar.back), "no way back from the root")
        XCTAssertNotNil(toolbar.itemForTesting(AppKitWindowToolbar.close))

        path.wrappedValue = [1]
        host.runtime.pump.turn()
        XCTAssertEqual(sheet.window?.title, "Pushed")
        let pushed = try XCTUnwrap(host.viewForTesting(id: .named("pushed")))
        XCTAssertTrue(pushed.window === sheet.window && !pushed.isHiddenOrHasHiddenAncestor, "the pushed page shows")

        toolbar.performForTesting(AppKitWindowToolbar.back)
        host.runtime.pump.turn()
        XCTAssertEqual(path.wrappedValue, [], "back to the root")

        toolbar.performForTesting(AppKitWindowToolbar.close)
        host.runtime.pump.turn()
        XCTAssertFalse(shows.wrappedValue, "the sheet closed")
    }

    /// A stack a composed view's anchor holds in a sheet is the sheet's page: its root shows in the sheet's window,
    /// which it names.
    @MainActor
    func testAStackAnAnchorHoldsInASheetShows() throws {
        let path = State(wrappedValue: [Int]())
        let host = AppKitRuntime.running {
            Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                AnchoredStack(path: path.projectedValue, compact: true).onChanged(true) {}
            }
        }
        defer { host.finish() }
        let sheet = try XCTUnwrap(host.windowsForTesting.first?.modalsForTesting.first)
        XCTAssertEqual(sheet.window?.title, "Root")
        let root = try XCTUnwrap(host.viewForTesting(id: .named("root")))
        XCTAssertTrue(root.window === sheet.window && !root.isHiddenOrHasHiddenAncestor, "the root shows in the sheet")
    }

    /// A sheet's bar crowded with its page's actions keeps its close button last: the groups that do not fit go
    /// behind the bar's More, ahead of what stands there anyway, and AppKit hides nothing behind a chevron of its own.
    @MainActor
    func testASheetsCloseButtonStandsLastBesideManyActions() throws {
        let shows = State(wrappedValue: true)
        let host = AppKitRuntime.running {
            Text("Beneath").sheet(isPresented: shows.projectedValue) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Root").pageTitle("A draft with a long title").toolbar {
                        Button("Undo").placement(at: .start)
                        Button("Save")
                        Button("Add")
                        Button("Share")
                        Button("Export")
                        Button("Print")
                        Button("Delete").placement(at: .overflow)
                    }
                } destination: { _ in Text("Pushed") }
            }
        }
        defer { host.finish() }
        let sheet = try XCTUnwrap(host.windowsForTesting.first?.modalsForTesting.first)
        let window = try XCTUnwrap(sheet.window)
        window.layoutIfNeeded()
        window.displayIfNeeded()

        let toolbar = sheet.toolbarForTesting.toolbar
        let spaces: Set<NSToolbarItem.Identifier> = [.space, .flexibleSpace]
        let visible = (toolbar.visibleItems ?? []).map(\.itemIdentifier).filter { !spaces.contains($0) }
        let items = toolbar.items.map(\.itemIdentifier).filter { !spaces.contains($0) }
        XCTAssertEqual(visible, items, "AppKit hides none behind its chevron")
        XCTAssertEqual(visible.last, AppKitWindowToolbar.close, "the close button last: \(visible.map(\.rawValue))")
        let more = sheet.toolbarForTesting.overflowTitlesForTesting
        XCTAssertEqual(more.last, "Delete", "what stood behind More anyway comes after the groups that left: \(more)")
        XCTAssertGreaterThan(more.count, 1, "the groups that do not fit stand behind More")
    }

    /// The sidebar's part of a window's bar fits itself: AppKit hides what has no room before the separator tracking
    /// the sidebar, with no chevron there, so the groups that do not fit stand behind the part's own More.
    @MainActor
    func testTheSidebarsPartPutsWhatHasNoRoomBehindItsMore() throws {
        let host = AppKitRuntime.running {
            SidebarView {
                Text("Folders").pageTitle("Library")
            } detail: {
                Text("Books").pageTitle("All books")
            }
            .showsSidebar(State(wrappedValue: true).projectedValue)
            .toolbar {
                Button("New folder").placement(.sidebar)
                Button("Import").placement(.sidebar)
                Button("Export").placement(.sidebar)
                Button("Share").placement(.sidebar)
                Button("Sort").placement(.sidebar)
            }
        }
        defer { host.finish() }
        let controller = try XCTUnwrap(host.windowsForTesting.first)
        let window = try XCTUnwrap(controller.window)
        window.layoutIfNeeded()
        window.displayIfNeeded()

        let chrome = controller.toolbarForTesting
        let spaces: Set<NSToolbarItem.Identifier> = [.space, .flexibleSpace, .sidebarTrackingSeparator]
        let visible = (chrome.toolbar.visibleItems ?? []).map(\.itemIdentifier).filter { !spaces.contains($0) }
        let items = chrome.toolbar.items.map(\.itemIdentifier).filter { !spaces.contains($0) }
        XCTAssertEqual(visible, items, "AppKit hides none of the sidebar's part")
        XCTAssertTrue(items.contains(AppKitWindowToolbar.sidebarOverflow), "the part's own More: \(items.map(\.rawValue))")
        XCTAssertGreaterThan(chrome.sidebarOverflowForTesting.count, 0, "the groups that do not fit stand behind it")
    }

    /// A page that takes its way back away offers none in the window's
    /// toolbar, where the page beneath it offered one.
    @MainActor
    func testAPageWithoutABackButtonOffersNoWayBack() throws {
        let path = State(wrappedValue: [ChromeRoute]())
        let host = AppKitRuntime.running {
            NavigationStack(path.projectedValue) {
                Text("Root")
            } destination: { route in
                ChromePage(route: route)
            }
        }
        defer { host.finish() }
        let toolbar = try XCTUnwrap(host.windowsForTesting.first).toolbarForTesting

        path.wrappedValue = [.plain]
        host.runtime.pump.turn()
        XCTAssertNotNil(toolbar.itemForTesting(AppKitWindowToolbar.back), "an ordinary page")

        path.wrappedValue = [.plain, .withoutBackButton]
        host.runtime.pump.turn()
        XCTAssertNil(toolbar.itemForTesting(AppKitWindowToolbar.back))
    }

    /// A page without a navigation bar puts neither its way back nor its
    /// actions in the window's toolbar, where the page beneath it showed
    /// both.
    @MainActor
    func testAPageWithoutANavigationBarKeepsItsWayBackAndActionsOutOfTheToolbar() throws {
        let path = State(wrappedValue: [ChromeRoute]())
        let host = AppKitRuntime.running {
            NavigationStack(path.projectedValue) {
                Text("Root")
            } destination: { route in
                ChromePage(route: route)
            }
        }
        defer { host.finish() }
        let toolbar = try XCTUnwrap(host.windowsForTesting.first).toolbarForTesting

        path.wrappedValue = [.plain]
        host.runtime.pump.turn()
        XCTAssertNotNil(toolbar.itemForTesting(AppKitWindowToolbar.back), "an ordinary page")
        XCTAssertEqual(toolbar.actionTitlesForTesting, ["Save"], "an ordinary page")

        path.wrappedValue = [.plain, .withoutNavigationBar]
        host.runtime.pump.turn()
        XCTAssertNil(toolbar.itemForTesting(AppKitWindowToolbar.back))
        XCTAssertEqual(toolbar.actionTitlesForTesting, [])
    }

    /// As the window's button folds the sidebar away or opens it, every box of the detail's page follows the divider -
    /// a text's growing from the box it stood in to the one it rests in - and the words stand laid out in the box they
    /// rest in from the start; resting, they stand by themselves.
    @MainActor
    func testADetailsWordsStandWhereTheSidebarRests() throws {
        let host = AppKitRuntime.running {
            SidebarView { Text("Folders") } detail: {
                VStack { Text(String(repeating: "Words that wrap across the detail. ", count: 12)) }
            }
            .showsSidebar(State(wrappedValue: true).projectedValue)
        }
        defer { host.finish() }
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        window.setContentSize(NSSize(width: 1200, height: 800))
        window.layoutIfNeeded()
        let split = try XCTUnwrap(host.nativeViews(AppKitSidebarView.self).first)
        let text = try XCTUnwrap(host.nativeViews(AppKitTextView.self).first { $0.subviews.contains {
            ($0 as? NSTextField)?.stringValue.hasPrefix("Words") == true } })
        var stood = text.frame.width

        for name in ["folding", "opening"] {
            split.splitController.toggleSidebar(nil)
            window.layoutIfNeeded()
            let (box, words) = (text.frame.width, text.wordsFrame?.width)
            // AppKit's animation runs on its own clock: the fold rests as its group completes and lets the words go.
            let bound = Date().addingTimeInterval(10)
            while text.wordsFrame != nil, Date() < bound { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
            window.layoutIfNeeded()
            let rests = text.frame.width

            XCTAssertGreaterThan(abs(rests - stood), 100, "\(name), the sidebar changed the detail's room")
            XCTAssertEqual(box, stood, accuracy: 0.5, "\(name), its box sets out from where it stood")
            XCTAssertEqual(words ?? -1, rests, accuracy: 0.5, "\(name), its words laid out in the box it rests in")
            XCTAssertNil(text.wordsFrame, "\(name) rested, the words stand by themselves")
            stood = rests
        }
    }

    /// A sidebar folded away, the window narrowed or widened, then opened: the detail's text rests as tall as its
    /// words need in the room it rests in - nothing of the room the detail stood in beside the sidebar before.
    @MainActor
    func testADetailsTextRestsAsTallAsItsWordsOnceTheSidebarOpensInANarrowedWindow() throws {
        let host = AppKitRuntime.running {
            SidebarView { Text("Folders") } detail: {
                VStack { Text(String(repeating: "Words that wrap across the detail. ", count: 12)) }
            }
            .showsSidebar(State(wrappedValue: true).projectedValue)
        }
        defer { host.finish() }
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        window.setContentSize(NSSize(width: 1200, height: 800))
        window.layoutIfNeeded()
        let split = try XCTUnwrap(host.nativeViews(AppKitSidebarView.self).first)
        let text = try XCTUnwrap(host.nativeViews(AppKitTextView.self).first { $0.subviews.contains {
            ($0 as? NSTextField)?.stringValue.hasPrefix("Words") == true } })
        let field = try XCTUnwrap(text.subviews.compactMap { $0 as? NSTextField }.first)
        func toggle() {
            split.splitController.toggleSidebar(nil)
            let bound = Date().addingTimeInterval(10)
            // AppKit's animation runs on its own clock: the fold rests as its group completes and lets the words go.
            while split.foldsForTesting, Date() < bound { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
            XCTAssertFalse(split.foldsForTesting, "the fold rested")
            window.layoutIfNeeded()
        }
        func needs() -> CGFloat {
            field.cell?.cellSize(forBounds: NSRect(x: 0, y: 0, width: text.frame.width, height: 10_000)).height ?? 0
        }

        for (room, name) in [(700.0, "narrowed"), (1200, "widened")] {
            toggle()
            window.setContentSize(NSSize(width: room, height: 800))
            window.layoutIfNeeded()
            toggle()
            XCTAssertTrue(split.isEffectivelyPresentedForTesting, "\(name), the sidebar opened")
            XCTAssertEqual(text.frame.height, needs(), accuracy: 1, "\(name), rested \(text.frame.width) wide")
        }
    }

    /// A row whose caption takes two lines beside the sidebar and one without it, in a window narrowed while the
    /// sidebar shows: as the sidebar folds away and opens again the row stands as tall as its title and caption on
    /// every step of the way and once it rests - nothing of the lines the caption had stays behind.
    @MainActor
    func testARowStandsAsTallAsItsWordsAsTheSidebarFoldsAndOpens() throws {
        let host = AppKitRuntime.running {
            SidebarView { Text("Folders") } detail: {
                VStack {
                    Button("State and bindings", action: {}) {
                        Grid {
                            VStack {
                                Text("State and bindings").id("title")
                                Text("A view is a value, made again and again - and its state survives that, as any "
                                    + "value does, whoever reads it.")
                                    .font(.caption)
                                    .maximumLines(2)
                                    .id("caption")
                            }
                            .spacing(2)
                            .alignment(horizontal: .fill)
                        }
                        .columns(.fill)
                        .padding(horizontal: 16, vertical: 11)
                        .id("content")
                    }
                    .id("row")
                }
            }
            .showsSidebar(State(wrappedValue: true).projectedValue)
        }
        defer { host.finish() }
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        window.setContentSize(NSSize(width: 1200, height: 800))
        window.layoutIfNeeded()
        window.setContentSize(NSSize(width: 700, height: 800))
        window.layoutIfNeeded()
        let split = try XCTUnwrap(host.nativeViews(AppKitSidebarView.self).first)
        let (row, content, title, caption) = try (
            XCTUnwrap(host.viewForTesting(id: .named("row"))), XCTUnwrap(host.viewForTesting(id: .named("content"))),
            XCTUnwrap(host.viewForTesting(id: .named("title"))), XCTUnwrap(host.viewForTesting(id: .named("caption"))))
        XCTAssertTrue(split.isEffectivelyPresentedForTesting, "the sidebar shows")
        let around = row.frame.height - content.frame.height
        func words() -> CGFloat { 11 + title.frame.height + 2 + caption.frame.height + 11 }

        for (name, lines) in [("folding", -1.0), ("opening", 1)] {
            let stood = caption.frame.height
            split.splitController.toggleSidebar(nil)
            var astray: [String] = []
            var steps = 0
            let bound = Date().addingTimeInterval(10)
            while split.foldsForTesting, Date() < bound {
                RunLoop.main.run(until: Date().addingTimeInterval(0.01))
                steps += 1
                if abs(content.frame.height - words()) > 1 { astray.append("\(content.frame.height) for \(words())") }
            }
            window.layoutIfNeeded()

            XCTAssertGreaterThan(steps, 3, "\(name), steps on the way")
            XCTAssertTrue(astray.isEmpty, "\(name), the row as tall as its words on the way: \(astray.prefix(4))")
            XCTAssertGreaterThan((caption.frame.height - stood) * lines, 5, "\(name), the caption from \(stood)")
            XCTAssertEqual(content.frame.height, words(), accuracy: 0.5, "\(name), the row as tall as its words")
            XCTAssertEqual(row.frame.height - content.frame.height, around, accuracy: 0.5, "\(name), the row as before")
        }
    }

    /// With motion reduced, the sidebar folded away and opened again in a narrow window: each text of the detail rests
    /// as tall as its words in the room it rests in, framed nowhere - a row's caption on the lines its room gives it.
    @MainActor
    func testWithMotionReducedTheDetailsTextsRestAsTallAsTheirWords() throws {
        let host = AppKitRuntime.running(reducesMotion: true) {
            SidebarView { Text("Folders") } detail: {
                VStack {
                    Text(String(repeating: "Words that wrap across the detail. ", count: 12)).id("paragraph")
                    Button("State and bindings", action: {}) {
                        Grid {
                            VStack {
                                Text("State and bindings").id("title")
                                Text("A view is a value, made again and again - and its state survives that, as any "
                                    + "value does, whoever reads it.")
                                    .font(.caption)
                                    .maximumLines(2)
                                    .id("caption")
                            }
                            .spacing(2)
                            .alignment(horizontal: .fill)
                        }
                        .columns(.fill)
                        .padding(horizontal: 16, vertical: 11)
                        .id("content")
                    }
                }
            }
            .showsSidebar(State(wrappedValue: true).projectedValue)
        }
        defer { host.finish() }
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        window.setContentSize(NSSize(width: 1200, height: 800))
        window.layoutIfNeeded()
        window.setContentSize(NSSize(width: 700, height: 800))
        window.layoutIfNeeded()
        let split = try XCTUnwrap(host.nativeViews(AppKitSidebarView.self).first)
        let paragraph = try XCTUnwrap(host.viewForTesting(id: .named("paragraph")) as? AppKitTextView)
        let (content, title, caption) = try (
            XCTUnwrap(host.viewForTesting(id: .named("content"))), XCTUnwrap(host.viewForTesting(id: .named("title"))),
            XCTUnwrap(host.viewForTesting(id: .named("caption"))))
        let field = try XCTUnwrap(paragraph.subviews.compactMap { $0 as? NSTextField }.first)
        func needs() -> CGFloat {
            field.cell?.cellSize(forBounds: NSRect(x: 0, y: 0, width: paragraph.frame.width, height: 10_000)).height ?? 0
        }

        for name in ["folded", "opened", "folded again"] {
            split.splitController.toggleSidebar(nil)
            let bound = Date().addingTimeInterval(10)
            while split.foldsForTesting, Date() < bound { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
            window.layoutIfNeeded()

            XCTAssertNil(paragraph.wordsFrame, "\(name), its words stand by themselves")
            XCTAssertEqual(paragraph.frame.height, needs(), accuracy: 1, "\(name), \(paragraph.frame.width) wide")
            XCTAssertEqual(
                content.frame.height, 11 + title.frame.height + 2 + caption.frame.height + 11, accuracy: 0.5,
                "\(name), the row as tall as its title and caption")
        }
    }

    /// As the window's button opens the sidebar beside a detail whose words are wider than the room it will rest in,
    /// the detail follows the divider the whole way and arrives where it rests with no jump - its content's natural
    /// width no floor under the divider; in a window with room for them, the same.
    @MainActor
    func testTheDetailFollowsTheDividerAsTheSidebarOpensBesideWideWords() throws {
        for room in [808.0, 1300] {
            let host = AppKitRuntime.running {
                SidebarView { Text("Folders") } detail: {
                    VStack { Text(String(repeating: "Words that wrap across the detail. ", count: 3)) }
                }
                .showsSidebar(State(wrappedValue: false).projectedValue)
            }
            defer { host.finish() }
            let window = try XCTUnwrap(host.windowsForTesting.first?.window)
            window.setContentSize(NSSize(width: room, height: 800))
            window.layoutIfNeeded()
            let split = try XCTUnwrap(host.nativeViews(AppKitSidebarView.self).first)
            let text = try XCTUnwrap(host.nativeViews(AppKitTextView.self).first { $0.subviews.contains {
                ($0 as? NSTextField)?.stringValue.hasPrefix("Words") == true } })
            func rest() {
                let bound = Date().addingTimeInterval(10)
                while split.foldsForTesting, Date() < bound { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
                window.layoutIfNeeded()
            }
            if split.isEffectivelyPresentedForTesting {
                split.splitController.toggleSidebar(nil)
                rest()
            }
            func x() -> CGFloat { text.convert(text.bounds, to: nil).minX }
            let stood = x()

            split.splitController.toggleSidebar(nil)
            var way: [CGFloat] = []
            let bound = Date().addingTimeInterval(10)
            while split.foldsForTesting, Date() < bound {
                RunLoop.main.run(until: Date().addingTimeInterval(0.01))
                way.append(x())
            }
            rest()
            let rests = x()

            XCTAssertTrue(split.isEffectivelyPresentedForTesting, "\(room), the sidebar opened")
            XCTAssertGreaterThan(rests - stood, 200, "\(room), the detail stands beside it")
            XCTAssertLessThan(
                abs((way.dropLast().last ?? stood) - rests), 40, "\(room), arrived with no jump from \(stood): \(way)")
        }
    }
}

/// What a pushed page asks of the navigation furniture above it.
private enum ChromeRoute: Hashable {
    case plain
    case withoutBackButton
    case withoutNavigationBar
}

/// A pushed page that declares one action and, for its route, takes its way
/// back or its whole navigation bar away.
private struct ChromePage: View {
    let route: ChromeRoute

    var body: some View {
        Text("Pushed").toolbar { Button("Save") }
            .showsBackButton(route != .withoutBackButton)
            .showsNavigationBar(route != .withoutNavigationBar)
    }
}

private extension AppKitPageTests {
    func tree(_ page: HostPatch, width: Double? = nil) -> HostPatch {
        tree(page, modals: nil, width: width)
    }

    func tree(
        _ page: HostPatch,
        modals: [HostPatch]?,
        width: Double? = nil
    ) -> HostPatch {
        var window = HostPatch(id: .named("window"), type: .window)
        if let width { window.properties[WindowContract.width.token] = .number(width) }
        // The window's page presents the sheets, each a slot of its own holding its page.
        var root = page
        if let modals, !modals.isEmpty {
            guard case .arranged(let children) = page.children else { preconditionFailure("a page of children") }
            root.children = .arranged(children + modals.enumerated().map { place, modal in
                var sheet = HostPatch(id: .named("sheet \(place)"), type: .sheet)
                sheet.properties[.isPresented] = .bool(true)
                sheet.events = .replace([.isPresentedChanged: 902 + Int32(place)])
                sheet.children = .arranged([modal])
                return sheet
            })
        }
        window.children = .arranged([root])

        var scene = HostPatch(id: .named("scene"), type: .scene)
        scene.children = .arranged([window])

        var application = HostPatch(id: .named("application"), type: .application)
        application.children = .arranged([scene])
        return application
    }

    func navigation(_ pages: [HostPatch], popped: Int32 = 900) -> HostPatch {
        var navigation = HostPatch(id: .named("navigation"), type: .navigationStack)
        navigation.events = .replace([.popped: popped])
        navigation.children = .arranged(pages)
        return navigation
    }

    func tabbed(
        _ pages: [HostPatch],
        selected: Int,
        changed: Int32 = 901,
        id: String = "tabs"
    ) -> HostPatch {
        var tabs = HostPatch(id: .named(id), type: .tabView)
        tabs.properties[.selectedTab] = .number(Double(selected))
        tabs.events = .replace([.selectedTabChanged: changed])
        tabs.children = .arranged(pages)
        return tabs
    }

    func flyout(
        presented: Bool,
        menu: HostPatch,
        detail: HostPatch,
        changed: Int32 = 902
    ) -> HostPatch {
        var flyout = HostPatch(id: .named("flyout"), type: .sidebarView)
        flyout.properties[.showsSidebar] = .bool(presented)
        flyout.events = .replace([.showsSidebarChanged: changed])
        flyout.children = .arranged([menu, detail])
        return flyout
    }

    func page(_ id: String, title: String? = nil, events base: Int32) -> HostPatch {
        var label = HostPatch(id: .named("label-\(id)"), type: .text)
        label.properties[.text] = .string(id)

        var page = HostPatch(id: .named(id), type: .page)
        if let title { page.properties[PageElementContract.title.token] = .string(title) }
        page.events = .replace([
            .appearing: base,
            .disappearing: base + 1,
            .navigatedTo: base + 2,
            .navigatingFrom: base + 3,
            .navigatedFrom: base + 4,
        ])
        page.children = .arranged([label])
        return page
    }

    /// One window holding `content`, asked - or, given nil, no longer asked -
    /// to let the desktop show through it.
    func windowTree(_ content: HostPatch, translucent: Bool?, background: MemberValue? = nil) -> HostPatch {
        var window = HostPatch(id: .named("window"), type: .window)
        // A translucent window shows the desktop through a thick blur, the background its tint.
        let tint = background.flatMap(Color.init(memberValue:))
        let blur = Material.blur(tint.map { Blur.thick.tint($0) } ?? .thick).memberValue.resolvingTheme()
        window.properties[.background] = translucent == true ? blur : (background ?? .nothing)
        window.children = .arranged([content])

        var scene = HostPatch(id: .named("scene"), type: .scene)
        scene.children = .arranged([window])

        var application = HostPatch(id: .named("application"), type: .application)
        application.children = .arranged([scene])
        return application
    }

    func page(_ id: String, title: String) -> HostPatch {
        page(id, title: title, events: 1_000)
    }
}

private extension HostChildrenUpdate {
    var arrangedForTesting: [HostPatch] {
        guard case .arranged(let children) = self else { return [] }
        return children
    }
}


/// One stack or another, as a composed view builds it.
private struct AnchoredStack: View {
    let path: Binding<[Int]>
    let compact: Bool

    var body: some View {
        if compact {
            NavigationStack(path) { Text("Root").pageTitle("Root").id("root") } destination: { _ in Text("Next") }
        } else {
            NavigationStack(path) { Text("Wide").pageTitle("Wide") } destination: { _ in Text("Next") }
        }
    }
}
#endif
