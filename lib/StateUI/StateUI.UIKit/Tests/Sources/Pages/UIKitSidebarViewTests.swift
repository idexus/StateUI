// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import XCTest

/// A sidebar view's columns as UIKit shows them: the sidebar over the detail in a narrow room, as on a phone, and
/// beside it in a wide one, as on an iPad.
@MainActor
final class UIKitSidebarViewTests: XCTestCase {
    /// In a narrow room the sidebar view stays two columns - the sidebar sliding over the detail, never one column
    /// standing in for the other - and each column is as narrow as the room: its tabs and sheets are a phone's.
    @MainActor
    func testTheSidebarSlidesOverTheDetailInANarrowRoom() throws {
        let menuOpen = State(wrappedValue: false)
        let host = UIKitRuntime.running(reducesMotion: true) {
            SidebarView { Text("Sidebar") } detail: { Text("Detail") }.showsSidebar(menuOpen.projectedValue)
        }
        defer { host.finish() }
        let split = try XCTUnwrap(Self.controller(of: .sidebarView, in: host) as? UISplitViewController)
        host.settle { split.view.window != nil }
        let room = try XCTUnwrap(split.view.window?.windowScene?.traitCollection.horizontalSizeClass)

        XCTAssertFalse(split.isCollapsed, "two columns, never one")
        if room == .compact {
            XCTAssertEqual(split.preferredSplitBehavior, .overlay, "the sidebar over the detail")
            for column in split.children {
                XCTAssertEqual(column.traitCollection.horizontalSizeClass, .compact, "a column as narrow as the room")
            }
        }

        menuOpen.wrappedValue = true
        host.runtime.pump.turn()
        host.settle { split.displayMode != .secondaryOnly }
        XCTAssertEqual(split.displayMode, room == .compact ? .oneOverSecondary : .oneBesideSecondary)
        XCTAssertTrue(menuOpen.wrappedValue, "the program's move is not told back as another")
    }

    /// A SIDEBAR SHOWN FOR THE FIRST TIME SLIDES IN WHOLE: its page meets the window's safe area only as UIKit slides it in,
    /// and what stands by it - the foot over the home indicator, a page's or its arrangement's - stands there from the
    /// slide's first frame rather than travel to it; nor does the blur UIKit draws under it at the scroller's edge.
    func testASidebarsFootStandsStillAsItFirstSlidesIn() throws {
        for kind in ["scroller", "list", "stack"] {
            let menuOpen = State(wrappedValue: false)
            let path = State(wrappedValue: [Int]())
            let host = UIKitRuntime.running {
                SidebarView {
                    if kind == "list" {
                        ItemsView(0..<40) { Text("Row \($0)").height(44) }
                            .ignoresSafeArea(.all)
                            .safeAreaInset(edge: .bottom) { Text("Foot").padding(12).id("foot") }
                    } else if kind == "stack" {
                        NavigationStack(path.projectedValue) {
                            Text("Menu")
                        } destination: { _ in
                            Text("Next")
                        }
                        .safeAreaInset(edge: .bottom) { Text("Foot").padding(12).id("foot") }
                    } else {
                        ScrollView {
                            VStack { ForEach(0..<40) { Text("Row \($0)").height(44) } }
                        }
                        .ignoresSafeArea(.all)
                        .safeAreaInset(edge: .bottom) { Text("Foot").padding(12).id("foot") }
                    }
                } detail: {
                    Text("Detail")
                }
                .showsSidebar(menuOpen.projectedValue)
            }
            defer { host.finish() }
            let split = try XCTUnwrap(Self.controller(of: .sidebarView, in: host) as? UISplitViewController)
            let column = try XCTUnwrap(split.viewController(for: .primary))
            let foot = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("foot"))?.native as? UIKitElement)?.view)
            var inset: UIView = foot
            while let above = inset.superview, above.bounds.height < 300 { inset = above }
            // The hidden column is laid out where no window gives it a safe area.
            host.settle { split.view.window != nil && foot.bounds.height > 0 }
            for _ in 0..<10 { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.02)) }

            menuOpen.wrappedValue = true
            host.runtime.pump.turn()
            var stood: [CGFloat] = []
            var traveling: Set<String> = []
            func look(_ layer: CALayer, under name: String) {
                let name = layer.delegate.map { "\(type(of: $0))" } ?? name + "'s \(type(of: layer))"
                let moves = (layer.animationKeys() ?? []).filter { $0.hasPrefix("position") || $0.hasPrefix("bounds") }
                if !moves.isEmpty { traveling.insert("\(name) \(moves) \(layer.frame)") }
                for each in layer.sublayers ?? [] { look(each, under: name) }
            }
            for _ in 0..<20 {
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.02))
                for each in inset.layer.superlayer?.sublayers ?? [] { look(each, under: "") }
                guard let shown = foot.layer.presentation(), let page = column.view.layer.presentation() else { continue }
                stood.append(shown.convert(shown.bounds, to: page).minY)
            }
            let rests = foot.convert(foot.bounds, to: column.view).minY
            XCTAssertGreaterThan(stood.count, 5, "the slide was seen, of a \(kind)")
            for each in stood { XCTAssertEqual(each, rests, accuracy: 0.5, "on the way in, of a \(kind)") }
            XCTAssertEqual(traveling, [], "nothing of it on its own way, of a \(kind)")
            for scroller in Self.scrollers(in: column.view) {
                XCTAssertEqual(scroller.contentOffset.y, -scroller.adjustedContentInset.top, accuracy: 0.5, "at its start, of a \(kind)")
            }
        }
    }

    /// A sidebar beside the detail is a column beside its page, no part of what the page runs under: content ignoring
    /// the safe area on every edge stands from the sidebar's edge, and runs under the bars and out to the window's
    /// other edges.
    @MainActor
    func testADetailRunningUnderItsBarsStandsBesideTheSidebar() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            SidebarView { Text("Sidebar") } detail: {
                ZStack {}.ignoresSafeArea(.all).id("content")
            }
            .showsSidebar(State(wrappedValue: true).projectedValue)
        }
        defer { host.finish() }
        let split = try XCTUnwrap(Self.controller(of: .sidebarView, in: host) as? UISplitViewController)
        host.settle { split.view.window != nil && split.displayMode != .secondaryOnly }
        guard split.displayMode == .oneBesideSecondary else { throw XCTSkip("a phone's sidebar slides over the detail") }
        let content = { (host.runtime.tree.root?.first(id: .named("content"))?.native as? UIKitElement)?.view }
        let sidebar = try XCTUnwrap(split.viewController(for: .primary)?.view)
        host.settle { content()?.window != nil }
        let view = try XCTUnwrap(content())
        let frame = view.convert(view.bounds, to: nil)
        let window = try XCTUnwrap(view.window).bounds

        XCTAssertGreaterThanOrEqual(frame.minX, sidebar.convert(sidebar.bounds, to: nil).maxX - 0.5, "beside the sidebar")
        XCTAssertEqual(frame.minY, window.minY, accuracy: 0.5, "under the bar")
        XCTAssertEqual(frame.maxX, window.maxX, accuracy: 0.5, "out to the trailing edge")
    }

    /// A detail's words beside a sidebar that slides stand laid out as they will once the slide rests, from its start,
    /// while their box follows the slide - every box's width travels, only the words stand where they are going - and
    /// stand by themselves once it rests.
    @MainActor
    func testADetailsWordsStandWhereTheSlideRests() throws {
        let clock = DriverClock()
        let menuOpen = State(wrappedValue: true)
        let host = UIKitRuntime.running(clock: clock) {
            SidebarView { Text("Sidebar") } detail: {
                VStack { Text(String(repeating: "Words that wrap across the detail. ", count: 12)).id("notes") }
            }
            .showsSidebar(menuOpen.projectedValue)
        }
        defer { host.finish() }
        let split = try XCTUnwrap(Self.controller(of: .sidebarView, in: host) as? UISplitViewController)
        let notes = { (host.runtime.tree.root?.first(id: .named("notes"))?.native as? UIKitElement)?.view }
        host.settle { split.view.window != nil && notes()?.window != nil && split.displayMode != .secondaryOnly }
        guard split.displayMode == .oneBesideSecondary else { throw XCTSkip("a phone's sidebar slides over the detail") }
        let text = try XCTUnwrap(notes() as? UIKitTextView)
        var stood = text.bounds.width

        for (shown, name) in [(false, "out"), (true, "in")] {
            menuOpen.wrappedValue = shown
            host.runtime.pump.turn()
            host.settle { split.displayMode == (shown ? .oneBesideSecondary : .secondaryOnly) }
            clock.now += 100
            host.frame()
            host.layOut()
            let (box, words) = (text.bounds.width, text.wordsFrame?.width)
            clock.now += 2_000
            host.frame()
            host.layOut()
            let rests = text.bounds.width

            XCTAssertGreaterThan(abs(rests - stood), 100, "sliding \(name), the sidebar changed the detail's room")
            XCTAssertTrue(box > min(stood, rests) + 1 && box < max(stood, rests) - 1, "sliding \(name), its box on the way: \(box)")
            XCTAssertEqual(words ?? -1, rests, accuracy: 0.5, "sliding \(name), its words laid out in the box it rests in")
            XCTAssertNil(text.wordsFrame, "rested \(name), the words stand by themselves")
            stood = rests
        }
    }

    /// With motion reduced, the sidebar beside the detail hidden and shown again: the detail's text rests as tall as
    /// its words in the room it rests in, framed nowhere.
    @MainActor
    func testWithMotionReducedTheDetailsWordsRestAsTallAsTheyAre() throws {
        let menuOpen = State(wrappedValue: true)
        let host = UIKitRuntime.running(reducesMotion: true) {
            SidebarView { Text("Sidebar") } detail: {
                VStack { Text(String(repeating: "Words that wrap across the detail. ", count: 12)).id("notes") }
            }
            .showsSidebar(menuOpen.projectedValue)
        }
        defer { host.finish() }
        let split = try XCTUnwrap(Self.controller(of: .sidebarView, in: host) as? UISplitViewController)
        let notes = { (host.runtime.tree.root?.first(id: .named("notes"))?.native as? UIKitElement)?.view }
        host.settle { split.view.window != nil && notes()?.window != nil && split.displayMode != .secondaryOnly }
        guard split.displayMode == .oneBesideSecondary else { throw XCTSkip("a phone's sidebar slides over the detail") }
        let text = try XCTUnwrap(notes() as? UIKitTextView)

        for (shown, name) in [(false, "hidden"), (true, "shown"), (false, "hidden again")] {
            menuOpen.wrappedValue = shown
            host.runtime.pump.turn()
            host.settle { split.displayMode == (shown ? .oneBesideSecondary : .secondaryOnly) }
            host.layOut()
            let needs = text.sizeThatFits(CGSize(width: text.bounds.width, height: .greatestFiniteMagnitude)).height

            XCTAssertNil(text.wordsFrame, "\(name), its words stand by themselves")
            XCTAssertEqual(text.bounds.height, needs, accuracy: 1, "\(name), as tall as its words, \(text.bounds.width) wide")
        }
    }

    /// On a page shaped as the Gallery's - a grid holding a scroller of stacks, a row a button holding content - every
    /// box beside a sliding sidebar follows the slide live, a text's growing between the box it stood in and the one
    /// it rests in, and only the words stand laid out as they will once it rests.
    @MainActor
    func testEveryBoxOfAScrolledPageFollowsTheSlide() throws {
        let clock = DriverClock()
        let menuOpen = State(wrappedValue: true)
        let host = UIKitRuntime.running(clock: clock) {
            SidebarView { Text("Sidebar") } detail: {
                Grid {
                    ScrollView {
                        VStack {
                            Text(String(repeating: "Words that wrap across the detail. ", count: 12)).id("summary")
                            VStack {
                                Button("A row", action: {}) {
                                    HStack { Text(String(repeating: "A row's words. ", count: 16)).id("rowWords") }
                                }
                                .id("row")
                            }
                            .background(.white)
                        }
                        .spacing(16)
                        .padding(24)
                    }
                }
                .ignoresSafeArea(.all)
            }
            .showsSidebar(menuOpen.projectedValue)
        }
        defer { host.finish() }
        let split = try XCTUnwrap(Self.controller(of: .sidebarView, in: host) as? UISplitViewController)
        let view = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? UIKitElement)?.view }
        host.settle { split.view.window != nil && view("row")?.window != nil && split.displayMode != .secondaryOnly }
        guard split.displayMode == .oneBesideSecondary else { throw XCTSkip("a phone's sidebar slides over the detail") }
        // UIKit may say the first sidebar shown once the room is known: the detail comes beside it by a slide, whose
        // frames the test gives.
        host.settle {
            clock.now += 100
            host.frame()
            return (view("row")?.bounds.width ?? .infinity) < split.view.bounds.width - 200
        }
        clock.now += 2_000
        host.frame()
        host.layOut()
        let (row, summary) = (try XCTUnwrap(view("row")), try XCTUnwrap(view("summary") as? UIKitTextView))
        let rowWords = try XCTUnwrap(view("rowWords"))
        var stood = (row: row.bounds.width, summary: summary.bounds.width, rowWords: rowWords.bounds.width)

        for (shown, name) in [(false, "out"), (true, "in")] {
            menuOpen.wrappedValue = shown
            host.runtime.pump.turn()
            host.settle { split.displayMode == (shown ? .oneBesideSecondary : .secondaryOnly) }
            clock.now += 100
            host.frame()
            host.layOut()
            let midway = (
                row: row.bounds.width, summary: summary.bounds.width, words: summary.wordsFrame?.width,
                rowWords: rowWords.bounds.width)
            clock.now += 2_000
            host.frame()
            host.layOut()
            let rests = (row: row.bounds.width, summary: summary.bounds.width, rowWords: rowWords.bounds.width)

            XCTAssertGreaterThan(abs(rests.row - stood.row), 100, "sliding \(name), the detail's room changed")
            XCTAssertTrue(
                midway.row > min(stood.row, rests.row) + 1 && midway.row < max(stood.row, rests.row) - 1,
                "sliding \(name), the row's box on the way: \(midway.row) from \(stood.row) to \(rests.row)")
            XCTAssertTrue(
                midway.summary > min(stood.summary, rests.summary) + 1
                    && midway.summary < max(stood.summary, rests.summary) - 1,
                "sliding \(name), the text's box on the way: \(midway.summary)")
            XCTAssertEqual(midway.words ?? -1, rests.summary, accuracy: 0.5, "sliding \(name), its words where it rests")
            XCTAssertTrue(
                midway.rowWords > min(stood.rowWords, rests.rowWords) + 1
                    && midway.rowWords < max(stood.rowWords, rests.rowWords) - 1,
                "sliding \(name), a text's box inside a button's content on the way: \(midway.rowWords)")
            stood = rests
        }
    }

    /// A sidebar whose page says no title names its column's bar by the application's name; the detail stays
    /// untitled.
    @MainActor
    func testAnUntitledSidebarIsNamedByTheApplication() throws {
        // The tests' host reports no application; one does as it starts.
        HostBoundary.setApplicationInfo(HostApplicationInfo(name: "Notes", packageName: "", version: "", build: ""))
        let host = UIKitRuntime.running(reducesMotion: true) {
            SidebarView { Text("Sidebar") } detail: { Text("Detail") }.showsSidebar(State(wrappedValue: true).projectedValue)
        }
        defer { host.finish() }
        let split = try XCTUnwrap(host.runtime.tree.root?.first(type: .sidebarView))
        let name = host.runtime.core.applicationName

        XCTAssertFalse(name.isEmpty, "the host reported the application's name")
        let chrome = { (page: MountedElement?) in (page?.native as? UIKitElement)?.chrome.title }
        XCTAssertEqual(chrome(split.children.first), name)
        XCTAssertEqual(chrome(split.children.dropFirst().first), "")
    }

    /// A sidebar the application paints stands apart from the detail by a line of UIKit's separator color down its
    /// edge, and on UIKit's sidebar material all the same - under which the detail's column slides with the sidebar
    /// as it shows and hides; UIKit's plain column parts them by its own line, and its detail jumps to its width.
    @MainActor
    func testASidebarTheApplicationPaintsStandsApartFromTheDetail() throws {
        let painted = State(wrappedValue: true)
        let host = UIKitRuntime.running(reducesMotion: true) {
            if painted.wrappedValue {
                SidebarView { Text("Sidebar") } detail: { Text("Detail") }
                    .showsSidebar(State(wrappedValue: true).projectedValue)
                    .sidebarBackground(.color(Color(hex: 0x251E4C)))
            } else {
                SidebarView { Text("Sidebar") } detail: { Text("Detail") }.showsSidebar(State(wrappedValue: true).projectedValue)
            }
        }
        defer { host.finish() }
        let split = { Self.controller(of: .sidebarView, in: host) as? UIKitSidebarViewController }
        host.settle { split()?.view.window != nil }
        XCTAssertEqual(split()?.primaryBackgroundStyle, .sidebar, "UIKit's sidebar material, its columns sliding together")
        let sidebar = try XCTUnwrap(split()?.viewController(for: .primary)?.view)
        XCTAssertTrue(split()?.separator.superview === sidebar, "a line down the sidebar's edge")
        XCTAssertEqual(split()?.separator.backgroundColor, .opaqueSeparator)

        painted.wrappedValue = false
        host.settle { split()?.separator.superview == nil }
        XCTAssertNil(split()?.separator.superview, "the platform's own sidebar draws no line of the host's")
        XCTAssertEqual(split()?.primaryBackgroundStyle, .sidebar, "the platform's own sidebar")
    }

    /// A blur or glass under the sidebar is UIKit's own effect under what the sidebar page shows - beside the
    /// detail and over it alike - never a color standing in for it.
    @MainActor
    func testASidebarOnGlassStandsOnUIKitsEffect() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            SidebarView { Text("Sidebar") } detail: { Text("Detail") }
                .showsSidebar(State(wrappedValue: true).projectedValue)
                .sidebarBackground(.glass(.regular))
                .sidebarOverlayBackground(.glass(.regular))
        }
        defer { host.finish() }
        let split = { Self.controller(of: .sidebarView, in: host) as? UISplitViewController }
        func grounds(in view: UIView?) -> [UIKitBackdropView] {
            guard let view else { return [] }
            return (view as? UIKitBackdropView).map { [$0] } ?? view.subviews.flatMap { grounds(in: $0) }
        }
        host.settle { grounds(in: split()?.view).contains { $0.effect is UIGlassEffect } }

        XCTAssertTrue(grounds(in: split()?.view).contains { $0.effect is UIGlassEffect }, "UIKit's glass under it")
    }

    /// A page pushed as the sidebar goes - a group chosen from a menu - stands at once: it is laid out where it
    /// stands, never grown from nothing with the sidebar's slide.
    @MainActor
    func testAPagePushedAsTheSidebarGoesIsNotGrownFromNothing() throws {
        try assertStandsAtOnce(from: [], to: [1])
    }

    /// A page taking the top's place as the sidebar goes - another group chosen from the menu - stands at once too.
    @MainActor
    func testAPageReplacingTheTopAsTheSidebarGoesIsNotGrownFromNothing() throws {
        try assertStandsAtOnce(from: [1], to: [2])
    }

    /// A PAGE'S FOOT STANDS AT ITS FOOT FROM ITS FIRST FRAME: an inset laid out for the first time inside an
    /// animation - a sidebar's page as UIKit slides the sidebar in for the first time - is not carried down to its
    /// place from the top, nor is what it shows grown from nothing.
    @MainActor
    func testAPagesFootStandsAtItsFootFromItsFirstFrame() throws {
        let shows = State(wrappedValue: false)
        let host = UIKitRuntime.running {
            Grid { ScrollView { VStack { Text("Rows") } } }
                .ignoresSafeArea(.all)
                .safeAreaInset(edge: .bottom) {
                    ZStack { if shows.wrappedValue { Text("Foot").padding(horizontal: 12, vertical: 8).background(.gray) } }
                }
                .pageTitle("Menu")
        }
        defer { host.finish() }
        let controller = try XCTUnwrap(Self.controller(of: .page, in: host) as? UIKitPageController)
        let page: UIView = controller.view
        host.settle { page.window != nil }
        UIView.animate(withDuration: 1) {
            shows.wrappedValue = true
            host.runtime.pump.turn()
            page.setNeedsLayout()
            page.layoutIfNeeded()
        }

        let foot: UIKitTextView = try XCTUnwrap(host.views(UIKitTextView.self).first { $0.attributedText?.string == "Foot" })
        XCTAssertGreaterThan(foot.convert(foot.bounds, to: page).minY, page.bounds.height / 2, "at the page's foot")
        var moved: [String] = []
        var each: UIView? = foot
        while let view = each, view !== page {
            for key in ["position", "bounds.size", "bounds.origin", "bounds"] where view.layer.animation(forKey: key) != nil {
                moved.append("\(type(of: view)).\(key)")
            }
            each = view.superview
        }
        XCTAssertEqual(moved, [], "the foot stands at its place from its first frame")
        // Nor does what UIKit draws for it - the edge the scroller shows under the bar: nothing of the page travels down.
        var travelling: [String] = []
        var laying: [UIView] = [page]
        while let view = laying.popLast() {
            if let position = view.layer.animation(forKey: "position") as? CABasicAnimation, position.isAdditive,
               let from = (position.fromValue as? NSValue)?.cgPointValue, abs(from.y) > 1 {
                travelling.append("\(type(of: view)) from \(Int(from.y))")
            }
            laying += view.subviews
        }
        XCTAssertEqual(travelling, [], "nothing of the page travels to the foot")
    }

    /// The stack's top page, its path moved from `before` to `after` as the sidebar goes, stands where it is laid
    /// out from its first frame - a page taking the top's place laid out as the slide begins - and fills its column
    /// once the slide ends.
    private func assertStandsAtOnce(
        from before: [Int], to after: [Int], file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let path = State(wrappedValue: before)
        let menuOpen = State(wrappedValue: true)
        let host = UIKitRuntime.running {
            SidebarView { Text("Sidebar") } detail: {
                NavigationStack(path.projectedValue) { Text("Home") } destination: { number in Text("Group \(number)") }
            }
            .showsSidebar(menuOpen.projectedValue)
        }
        defer { host.finish() }
        let split = try XCTUnwrap(Self.controller(of: .sidebarView, in: host) as? UISplitViewController)
        let stack = try XCTUnwrap(Self.controller(of: .navigationStack, in: host) as? UINavigationController)
        host.settle {
            split.view.window != nil && split.displayMode != .secondaryOnly && stack.transitionCoordinator == nil
        }

        path.wrappedValue = after
        menuOpen.wrappedValue = false
        host.runtime.pump.turn()

        let top = "Group \(after.last ?? 0)"
        let words = try XCTUnwrap(host.views(UIKitTextView.self).first { $0.attributedText?.string == top })
        if before.count == after.count {
            // Shown without a move, the page stands laid out as the slide begins, which carries it from its place.
            XCTAssertNotNil(words.window, "the page stands in the window as the slide begins", file: file, line: line)
            XCTAssertGreaterThan(words.bounds.width, 0, "the page is laid out as the slide begins",
                                 file: file, line: line)
        }
        var grown: [String] = []
        var each: UIView? = words
        while let view = each {
            // Grown from nothing: its size travels from a size as much smaller as it is - from zero.
            if let size = view.layer.animation(forKey: "bounds.size") as? CABasicAnimation, size.isAdditive,
               let from = (size.fromValue as? NSValue)?.cgSizeValue, view.bounds.width > 0,
               from.width == -view.bounds.width, from.height == -view.bounds.height {
                grown.append("\(type(of: view))")
            }
            each = view.superview
        }
        XCTAssertEqual(grown, [], "the page stands where it is laid out, from its first frame", file: file, line: line)

        host.settle { split.transitionCoordinator == nil && stack.transitionCoordinator == nil }
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.5))
        let page = try XCTUnwrap(stack.topViewController?.view)
        XCTAssertEqual(page.convert(page.bounds, to: stack.view), stack.view.bounds, "the page fills its column",
                       file: file, line: line)
    }

    /// A detail the tree replaces - a stack with pages pushed on it by tabs, the stack emptied in the same move, once
    /// the sidebar showed and hid - stands in the window in place of the one before.
    @MainActor
    func testADetailReplacedStandsInItsPlace() throws {
        let tabbed = State(wrappedValue: false)
        let path = State(wrappedValue: [1, 2])
        let menuOpen = State(wrappedValue: true)
        let host = UIKitRuntime.running(reducesMotion: true) {
            SidebarView { Text("Sidebar") } detail: {
                if tabbed.wrappedValue {
                    TabView([0, 1]) { tab in Text("Tab \(tab)") }
                } else {
                    NavigationStack(path.projectedValue) { Text("Stacked") }
                        destination: { number in Text("Pushed \(number)") }
                }
            }
            .showsSidebar(menuOpen.projectedValue)
        }
        defer { host.finish() }
        let stack = try XCTUnwrap(Self.controller(of: .navigationStack, in: host))
        host.settle { false }
        menuOpen.wrappedValue = false
        host.runtime.pump.turn()
        host.settle { stack.view.window != nil }
        XCTAssertNotNil(stack.view.window, "the stack stands first")

        tabbed.wrappedValue = true
        path.wrappedValue = []
        host.runtime.pump.turn()
        let tabs = try XCTUnwrap(Self.controller(of: .tabView, in: host))
        host.settle { tabs.view.window != nil }

        XCTAssertNotNil(tabs.view.window, "the tabs stand in the window")
        XCTAssertNil(stack.view.window, "the stack left it")
        XCTAssertFalse(menuOpen.wrappedValue, "the host's own move is not the user's: the sidebar stays hidden")
    }

    /// Tabs whose selected tab is a stack stand under that stack's bar alone: the bar of the stack UIKit stands them on
    /// hides over them, and shows again over the sidebar.
    @MainActor
    func testTabsOfStacksStandUnderOneBar() throws {
        let menuOpen = State(wrappedValue: true)
        let host = UIKitRuntime.running(reducesMotion: true) {
            SidebarView { Text("Sidebar") } detail: {
                TabView([0, 1]) { tab in
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) { Text("Tab \(tab)") }
                        destination: { number in Text("Pushed \(number)") }
                }
            }
            .showsSidebar(menuOpen.projectedValue)
        }
        defer { host.finish() }
        host.settle { false }
        menuOpen.wrappedValue = false
        host.runtime.pump.turn()
        let tabs = try XCTUnwrap(Self.controller(of: .tabView, in: host))
        host.settle { tabs.view.window != nil && tabs.navigationController?.isNavigationBarHidden != false }

        XCTAssertNotNil(tabs.view.window)
        XCTAssertNotEqual(tabs.navigationController?.isNavigationBarHidden, false, "no bar laid over the tabs")

        let sidebar = try XCTUnwrap(Self.controller(of: .page, in: host), "the sidebar's page, first in the tree")
        menuOpen.wrappedValue = true
        host.runtime.pump.turn()
        host.settle { sidebar.view.window != nil && sidebar.navigationController?.isNavigationBarHidden == false }
        XCTAssertEqual(sidebar.navigationController?.isNavigationBarHidden, false, "the sidebar's bar shows")
    }

    /// A STACK BESIDE A SIDEBAR STANDS UNDER ONE BAR, ITS OWN, WITH THE SIDEBAR'S BUTTON ON IT - bare, with an inset around
    /// it, and as its first inset comes: UIKit lays no second bar over it.
    @MainActor
    func testAStackBesideASidebarStandsUnderItsOneBar() throws {
        for around in [[], [SafeAreaEdge.top], [.bottom]] {
            let insets = State(wrappedValue: around)
            let host = UIKitRuntime.running(reducesMotion: true) {
                SidebarView { Text("Menu") } detail: { FramedStack(insets: insets.projectedValue) }
                .showsSidebar(State(wrappedValue: false).projectedValue)
            }
            defer { host.finish() }
            let stack = try XCTUnwrap(Self.controller(of: .navigationStack, in: host) as? UINavigationController)
            host.settle { stack.view.window != nil && stack.navigationBar.bounds.height > 0 }
            for step in ["as it comes", "a foot more"] {
                let window = try XCTUnwrap(stack.view.window)
                host.settle { Self.shownBars(in: window) == [stack.navigationBar] }
                XCTAssertEqual(Self.shownBars(in: window), [stack.navigationBar], "\(step), insets at \(around)")
                // The sidebar's button before the way back.
                XCTAssertEqual(
                    Self.controls(in: stack.navigationBar).filter { $0.minX < window.bounds.width / 3 }.count, 2,
                    "\(step), insets at \(around)")
                insets.wrappedValue = around + [.bottom]
                host.settle { stack.view.window != nil }
            }
        }
    }

    /// The navigation bars `view` shows, none in a view hidden.
    @MainActor
    private static func shownBars(in view: UIView) -> [UINavigationBar] {
        guard !view.isHidden, view.alpha > 0 else { return [] }
        if let bar = view as? UINavigationBar { return bar.convert(bar.bounds, to: nil).maxY > 0 ? [bar] : [] }
        return view.subviews.flatMap(shownBars)
    }

    /// Where the buttons a bar shows stand in its window, each once.
    @MainActor
    private static func controls(in view: UIView) -> [CGRect] {
        guard !view.isHidden, view.alpha > 0 else { return [] }
        if view is UIControl, view.bounds.width > 0 { return [view.convert(view.bounds, to: nil)] }
        return view.subviews.flatMap(controls)
    }

    /// The controller of the first element of `type` in the host's tree.
    @MainActor
    private static func controller(of type: NodeType, in host: UIKitRuntime) -> UIViewController? {
        func find(_ element: MountedElement) -> MountedElement? {
            element.type == type ? element : element.children.lazy.compactMap(find).first
        }
        return host.runtime.tree.root.flatMap(find).flatMap { ($0.native as? UIKitElement)?.controller }
    }

    /// TABS IN A COLUMN SHOW THE BAR AT THEIR PAGE'S FOOT as a page alone there does, and hide it with a page that has none.
    @MainActor
    func testTabsInAColumnShowTheirPagesFootBar() throws {
        let shows = State(wrappedValue: true)
        let host = UIKitRuntime.running(reducesMotion: true) {
            SidebarView { Text("Menu") } detail: {
                TabView([0, 1]) { tab in
                    Text("Tab \(tab)").pageTitle("Tab \(tab)")
                        .toolbar(.bottom) { if shows.wrappedValue { Button("Share") {} } }
                }
            }
            .showsSidebar(State(wrappedValue: false).projectedValue)
        }
        defer { host.finish() }
        let tabs = try XCTUnwrap(Self.controller(of: .tabView, in: host))
        host.settle { tabs.view.window != nil && tabs.navigationController?.isToolbarHidden == false }
        XCTAssertEqual(tabs.navigationController?.isToolbarHidden, false, "the foot's bar shown")
        shows.wrappedValue = false
        host.settle { tabs.navigationController?.isToolbarHidden == true }
        XCTAssertEqual(tabs.navigationController?.isToolbarHidden, true, "and gone with its items")
    }

    /// TABS IN A COLUMN SHOW ONE BAR AT THE FOOT, whichever tab shows: a stack's own over the tab holding one, the
    /// controller's around the tabs over a page in none, each empty while the other shows.
    func testTabsOfStacksInAColumnShowOneFootBar() throws {
        let (path, tab) = (State(wrappedValue: [Int]()), State(wrappedValue: 0))
        let host = UIKitRuntime.running(reducesMotion: true) {
            SidebarView { Text("Menu") } detail: {
                TabView([0, 1]) { which in
                    if which == 0 {
                        NavigationStack(path.projectedValue) {
                            Text("Notes").toolbar(.bottom) { Button("Share") {} }
                        } destination: { _ in Text("Next") }
                    } else {
                        Text("Plain").toolbar(.bottom) { Button("Pin") {} }
                    }
                }
                .selection(tab.projectedValue)
            }
            .showsSidebar(State(wrappedValue: false).projectedValue)
        }
        defer { host.finish() }
        let tabs = try XCTUnwrap(Self.controller(of: .tabView, in: host))
        let inner = try XCTUnwrap(Self.controller(of: .navigationStack, in: host) as? UINavigationController)
        let outer = try XCTUnwrap(tabs.navigationController)
        XCTAssertFalse(outer === inner)
        let words = { (items: [UIBarButtonItem]?) in (items ?? []).compactMap { $0.primaryAction?.title ?? $0.title }.filter { !$0.isEmpty } }
        for _ in 0..<2 {
            tab.wrappedValue = 0
            host.settle { inner.view.window != nil && !inner.isToolbarHidden && outer.isToolbarHidden }
            XCTAssertFalse(inner.isToolbarHidden)
            XCTAssertTrue(outer.isToolbarHidden, "the shown stack owns the bar at the foot")
            XCTAssertEqual(words(outer.topViewController?.toolbarItems), [], "no second copy of it")
            tab.wrappedValue = 1
            host.settle { !outer.isToolbarHidden }
            XCTAssertFalse(outer.isToolbarHidden, "the page in no stack shows its own")
            XCTAssertEqual(words(outer.topViewController?.toolbarItems), ["Pin"])
        }
    }

    private static func scrollers(in view: UIView) -> [UIScrollView] {
        ((view as? UIScrollView).map { [$0] } ?? []) + view.subviews.flatMap(scrollers)
    }
}

/// A stack with a page pushed, and an inset around it at each of `insets`' edges.
private struct FramedStack: View {
    @Binding var insets: [SafeAreaEdge]

    var body: some View {
        var stack = NavigationStack(State(wrappedValue: [1]).projectedValue) {
            Text("Root").pageTitle("Root")
        } destination: { number in
            Text("Pushed \(number)").pageTitle("Pushed")
        }
        for edge in insets { stack = stack.safeAreaInset(edge: edge) { Text("Around").height(40) } }
        return stack
    }
}
