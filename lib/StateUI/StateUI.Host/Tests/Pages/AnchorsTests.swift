// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A composed view's anchor, the same on every host: no view of its own, what it holds standing in its place - in a
/// layout, as a window's arrangement, as a tab - and what it presents standing by the view it shows.
@MainActor
final class AnchorsTests: XCTestCase {
    private func node(
        _ id: String, _ type: NodeType, _ children: [HostPatch] = [], _ properties: [PropertyKey: MemberValue] = [:]
    ) -> HostPatch {
        var patch = HostPatch(id: .named(id), type: type)
        patch.properties = properties
        patch.children = .arranged(children)
        return patch
    }

    private func mounted(_ root: HostPatch) throws -> (HostRuntime, MountedElement) {
        let runtime = HostRuntime.still()
        runtime.tree.apply(root, complete: true)
        return (runtime, try XCTUnwrap(runtime.tree.root))
    }

    /// A layout places what an anchor holds in the anchor's place, and nothing it presents.
    func testALayoutPlacesWhatAnAnchorHoldsInItsPlace() throws {
        let (_, window) = try mounted(node("window", .window, [node("page", .page, [
            node("stack", .stack, [
                node("before", .text),
                node("anchor", .anchor, [node("shown", .text), node("sheet", .sheet)]),
                node("after", .text),
            ]),
        ])]))
        let stack = try XCTUnwrap(window.first(id: .named("stack")))

        XCTAssertEqual(stack.arrangedChildren.map(\.id), [.named("before"), .named("shown"), .named("after")])
        XCTAssertTrue(try XCTUnwrap(window.first(id: .named("anchor"))).isViewless)
        XCTAssertEqual(try XCTUnwrap(window.first(id: .named("shown"))).placingParent?.id, .named("stack"))
    }

    /// An arrangement an anchor holds is the window's: the window shows it, and its chrome is the arrangement's.
    func testAnArrangementAnAnchorHoldsIsTheWindows() throws {
        let (runtime, window) = try mounted(node("window", .window, [
            node("anchor", .anchor, [
                node("split", .sidebarView, [node("sidebar", .page), node("detail", .page, [], [PageElementContract.title.token: .string("Inbox")])]),
            ]),
        ]))

        let shown = ShownWindow().show(window, in: runtime.sessionPhases)
        XCTAssertEqual(shown.arrangement?.shown?.id, .named("split"))
        let chrome = WindowChrome(window: window, arrangement: shown.arrangement?.shown)
        XCTAssertEqual(chrome.title, "Inbox")
        XCTAssertEqual(chrome.sidebarView?.id, .named("split"))
        XCTAssertTrue(chrome.showsSidebarToggle)
    }

    /// A tab an anchor holds is the tab: selected, its stack's top page is the page shown.
    func testATabAnAnchorHoldsIsTheTab() throws {
        let (_, window) = try mounted(node("window", .window, [
            node("tabs", .tabView, [
                node("anchor", .anchor, [node("stack", .navigationStack, [node("root", .page)])]),
                node("other", .page),
            ]),
        ]))
        let tabs = try XCTUnwrap(window.first(id: .named("tabs")))

        XCTAssertEqual(tabs.selectedTab?.id, .named("stack"))
        XCTAssertEqual(tabs.visiblePage?.id, .named("root"))
    }

    /// Tabs an anchor holds are among the tabs an arrangement shows.
    func testTabsAnAnchorHoldsAreShown() throws {
        let (_, window) = try mounted(node("window", .window, [
            node("split", .sidebarView, [
                node("sidebar", .page), node("anchor", .anchor, [node("tabs", .tabView, [node("first", .page)])]),
            ]),
        ]))

        XCTAssertEqual(try XCTUnwrap(window.first(id: .named("split"))).tabViewsShown.map(\.id), [.named("tabs")])
    }

    /// A sidebar an anchor holds is the sidebar: its bar is the sidebar's part.
    func testASidebarAnAnchorHoldsIsTheSidebar() throws {
        let (_, window) = try mounted(node("window", .window, [
            node("split", .sidebarView, [node("anchor", .anchor, [node("sidebar", .page)]), node("detail", .page)]),
        ]))

        XCTAssertEqual(try XCTUnwrap(window.first(id: .named("sidebar"))).splitBarPane?.pane, .sidebar)
        XCTAssertEqual(try XCTUnwrap(window.first(id: .named("detail"))).splitBarPane?.pane, .detail)
    }

    /// What stands on a selected tab an anchor holds stands in sight: its shortcut acts.
    func testWhatStandsOnASelectedTabAnAnchorHoldsIsInSight() throws {
        let save = node("save", .button, [], [.keyboardShortcut: KeyboardShortcut("s", modifiers: [.primary]).memberValue])
        let (_, window) = try mounted(node("window", .window, [
            node("tabs", .tabView, [node("anchor", .anchor, [node("first", .page, [save])]), node("second", .page)]),
        ]))

        XCTAssertTrue(try XCTUnwrap(window.first(id: .named("save"))).standsInSight)
        XCTAssertEqual(
            KeyboardShortcuts.target(of: KeyboardShortcut("s", modifiers: [.primary]), under: window)?.id, .named("save"))
    }

    /// A stack's page an anchor holds names the way back from the page above it with its own words.
    func testAPageAnAnchorHoldsNamesTheWayBackAboveIt() throws {
        let (runtime, window) = try mounted(node("window", .window, [
            node("stack", .navigationStack, [
                node("anchor", .anchor, [
                    node("inbox", .page, [], [.backButtonTitle: .string("Inbox")]), node("sheet", .sheet),
                ]),
                node("message", .page),
            ]),
        ]))

        let shown = ShownWindow().show(window, in: runtime.sessionPhases)
        let chrome = WindowChrome(window: window, arrangement: shown.arrangement?.shown)
        XCTAssertEqual(chrome.back?.stack.id, .named("stack"))
        XCTAssertEqual(chrome.back?.title, "Inbox")
    }

    /// A popover shown on an anchor whose view is made anew - a branch flipped - is tried again after the render, to
    /// stand by the new view.
    func testAPopoverShownOnAnAnchorWhoseViewFlipsIsTriedAgain() throws {
        func tree(_ shown: String) -> HostPatch {
            node("window", .window, [node("page", .page, [
                node("anchor", .anchor, [node(shown, .button), node("popover", .popover, [], [.isPresented: .bool(true)])]),
            ])])
        }
        let (runtime, window) = try mounted(tree("narrow"))
        _ = runtime.tree.takeWaitingPopovers()

        runtime.tree.apply(tree("wide"), complete: true)

        let popover = try XCTUnwrap(window.first(id: .named("popover")))
        XCTAssertTrue(popover.isMoving, "on its way to the new view")
        popover.reportDismissed(in: runtime)
        XCTAssertTrue(popover.asksToShow, "its old view's closing heard by nobody")

        XCTAssertEqual(runtime.tree.takeWaitingPopovers().map(\.id), [.named("popover")])
        XCTAssertFalse(popover.isMoving, "taken again to stand by the new view")
        XCTAssertEqual(popover.presenter?.id, .named("wide"))
    }

    /// A popover an anchor holds, asking to show as it is made, is tried again after the render: its view stood
    /// nowhere while the anchor's children were being made.
    func testAPopoverMadeWithItsAnchorIsTriedOnceItsViewStands() throws {
        let (runtime, window) = try mounted(node("window", .window, [node("page", .page, [
            node("anchor", .anchor, [node("button", .button), node("popover", .popover, [], [.isPresented: .bool(true)])]),
        ])]))

        XCTAssertEqual(runtime.tree.takeWaitingPopovers().map(\.id), [.named("popover")])
        XCTAssertEqual(try XCTUnwrap(window.first(id: .named("popover"))).presenter?.id, .named("button"))
    }

    /// A popover written on a composed view stands by the view the view's anchor shows.
    func testAPopoverOnAnAnchorStandsByTheViewItShows() throws {
        let (_, window) = try mounted(node("window", .window, [node("page", .page, [
            node("anchor", .anchor, [node("button", .button), node("popover", .popover)]),
        ])]))

        XCTAssertEqual(try XCTUnwrap(window.first(id: .named("popover"))).presenter?.id, .named("button"))
    }

    /// A POPOVER GOES WITH THE VIEW PRESENTING IT, an anchor holding the two beside each other.
    func testAPopoversShortcutFollowsTheViewItsAnchorShows() throws {
        let save = KeyboardShortcut("s")
        func tree(_ visible: Bool) -> HostPatch {
            node("window", .window, [
                node("page", .page, [
                    node("anchor", .anchor, [
                        node("presenter", .button, [],
                             [.isVisible: .bool(visible)]),
                        node("popover", .popover, [
                            node("save", .button, [],
                                 [.keyboardShortcut: save.memberValue])
                        ], [.isPresented: .bool(true)])
                    ])
                ])
            ])
        }

        let (runtime, window) = try mounted(tree(true))
        let popover = try XCTUnwrap(window.first(id: .named("popover")))
        XCTAssertEqual(KeyboardShortcuts.target(of: save, under: window)?.id,
                       .named("save"))

        runtime.tree.apply(tree(false), complete: true)
        XCTAssertEqual(popover.presenter?.standsInSight, false)
        XCTAssertNil(KeyboardShortcuts.target(of: save, under: window),
                     "the hidden presenter's popover still took Save")
    }
}
