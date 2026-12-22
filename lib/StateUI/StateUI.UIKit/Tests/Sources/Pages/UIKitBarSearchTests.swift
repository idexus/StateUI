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
        XCTAssertEqual(page.navigationItem.searchController === search.controller, isPhone)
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

    /// A SEARCH FOLDED ON AN IPAD'S FOOT AND MOVED TO THE TOP BAR STANDS IN SIGHT, dressed as the system's own.
    func testASearchLeavingItsToolbarStandsInSightOnTheTopBar() throws {
        try XCTSkipIf(isPhone, "a phone's foot stands the system's own")
        let (query, edge) = (query, State(wrappedValue: ToolbarEdge.bottom))
        let host = UIKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Notes").toolbar(edge.wrappedValue) {
                    Button("Add") {}
                    SearchField(query.projectedValue).collapses(.always).id("search")
                }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        host.settle { self.search(in: host)?.isHidden == true }
        let search = try XCTUnwrap(search(in: host))
        XCTAssertTrue(search.isHidden, "folded at the foot")
        edge.wrappedValue = .top
        host.settle { self.controller(in: host)?.navigationItem.searchController === search.controller }
        XCTAssertFalse(search.isHidden, "in sight on the top bar")
        XCTAssertEqual(search.searchBarStyle, .default)
    }
}
