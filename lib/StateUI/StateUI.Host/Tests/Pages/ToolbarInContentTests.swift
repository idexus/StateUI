// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A toolbar standing in a page's content: its groups are its own - on no bar of the page, and no part of the
/// windows' chrome - and it says what it shows by the rules a page's bar is shown by.
/// Design: docs/design/host/pages.md#a-toolbar-standing-in-content
@MainActor
final class ToolbarInContentTests: XCTestCase {
    private let runtime = HostRuntime.still()

    override func setUp() async throws {
        runtime.tree.apply(Self.window(), complete: true)
        XCTAssertTrue(runtime.tree.takeChromeTouched(), "a first render makes the window")
    }

    /// ITS GROUPS STAND ON NO BAR OF ITS PAGE: neither the top one nor the foot's, though each says the foot's edge
    /// - while the page's own declared group stands on its foot still.
    func testItsGroupsStandOnNoBarOfItsPage() throws {
        let page = try XCTUnwrap(runtime.tree.root?.first(id: .named("page")))

        XCTAssertTrue(page.chromeActions.isEmpty, "none on the page's top bar")
        let foot = page.chromeBottomActions
        XCTAssertEqual((foot.start + foot.end).flatMap(\.items).map(\.id), [.named("page action")], "the page's own alone")
    }

    /// IT SAYS WHAT IT SHOWS BY A BAR'S RULES: its groups at their positions in reading order, the one behind the
    /// overflow a section of it.
    func testItSaysWhatItShowsByABarsRules() throws {
        let toolbar = try XCTUnwrap(runtime.tree.root?.first(id: .named("toolbar")))
        let actions = toolbar.toolbarActions

        XCTAssertEqual(actions.start.flatMap(\.items).map(\.id), [.named("bold")])
        XCTAssertEqual(actions.end.flatMap(\.items).map(\.id), [.named("share")])
        XCTAssertEqual(actions.overflowSections.map { $0.map(\.id) }, [[.named("clear")]])
        XCTAssertFalse(actions.isEmpty)
        XCTAssertTrue(try XCTUnwrap(runtime.tree.root?.first(id: .named("empty"))).toolbarActions.isEmpty)
    }

    /// A TOOLBAR HOLDING A SEARCH ALONE STANDS SHOWN: the search is what it shows.
    func testASearchAloneIsSomethingToShow() throws {
        var group = HostPatch(id: .named("find"), type: .toolbarGroup)
        group.children = .arranged([HostPatch(id: .named("search"), type: .toolbarSearchField)])
        var toolbar = HostPatch(id: .named("empty"), type: .toolbar)
        toolbar.children = .arranged([group])
        runtime.tree.apply(Self.holder(.changed([toolbar])), complete: true)
        let shown = try XCTUnwrap(runtime.tree.root?.first(id: .named("empty")))
        XCTAssertEqual(shown.toolbarActions.search?.id, .named("search"))
        XCTAssertFalse(shown.holdsNothingToShow)
    }

    /// WHAT CHANGES INSIDE IT TOUCHES NO CHROME: an item's words, its groups in a new order, the branch holding it
    /// turned disabled, the toolbar let go.
    func testWhatChangesInsideItTouchesNoChrome() {
        var words = HostPatch(id: .named("bold words"), type: .text)
        words.properties[.text] = .string("Heavy")
        var action = HostPatch(id: .named("bold"), type: .toolbarButton)
        action.children = .changed([words])
        var group = HostPatch(id: .named("start"), type: .toolbarGroup)
        group.children = .changed([action])
        var toolbar = HostPatch(id: .named("toolbar"), type: .toolbar)
        toolbar.children = .changed([group])
        XCTAssertFalse(touches(Self.holder(.changed([toolbar]))), "an item's words")

        var turned = HostPatch(id: .named("toolbar"), type: .toolbar)
        turned.children = .arranged(Self.groups().reversed())
        XCTAssertFalse(touches(Self.holder(.changed([turned]))), "its groups in a new order")

        var holder = HostPatch(id: .named("holder"), type: .stack)
        holder.properties[.isEnabled] = .bool(false)
        XCTAssertFalse(touches(Self.content(.changed([holder]))), "the branch holding it alone turned disabled")

        XCTAssertFalse(touches(Self.holder(.arranged([HostPatch(id: .named("empty"), type: .toolbar)]))), "let go")
    }

    /// WHAT CHANGES INSIDE IT IS THE TOOLBAR'S TO SHOW AGAIN, and no other's: an item's words, its groups in a new
    /// order, a group let go - each names the toolbar once; the page's words and the page's own bar name none.
    func testWhatChangesInsideItIsTheToolbarsToShowAgain() throws {
        _ = runtime.tree.takeTouchedToolbars()
        let toolbar = try XCTUnwrap(runtime.tree.root?.first(id: .named("toolbar")))
        func touched(_ patch: HostPatch) -> [ElementID] {
            runtime.tree.apply(patch, complete: false)
            return runtime.tree.takeTouchedToolbars().map(\.id)
        }

        var words = HostPatch(id: .named("bold words"), type: .text)
        words.properties[.text] = .string("Heavy")
        var action = HostPatch(id: .named("bold"), type: .toolbarButton)
        action.children = .changed([words])
        var group = HostPatch(id: .named("start"), type: .toolbarGroup)
        group.children = .changed([action])
        var changed = HostPatch(id: .named("toolbar"), type: .toolbar)
        changed.children = .changed([group])
        XCTAssertEqual(touched(Self.holder(.changed([changed]))), [toolbar.id], "an item's words")

        var turned = HostPatch(id: .named("toolbar"), type: .toolbar)
        turned.children = .arranged(Self.groups().reversed())
        XCTAssertEqual(touched(Self.holder(.changed([turned]))), [toolbar.id], "its groups in a new order")

        var fewer = HostPatch(id: .named("toolbar"), type: .toolbar)
        fewer.children = .arranged(Array(Self.groups().prefix(1)))
        XCTAssertEqual(touched(Self.holder(.changed([fewer]))), [toolbar.id], "groups let go")

        var pageWords = HostPatch(id: .named("foot"), type: .toolbarGroup)
        var pageAction = HostPatch(id: .named("page action"), type: .toolbarButton)
        var said = HostPatch(id: .named("page action words"), type: .text)
        said.properties[.text] = .string("Send")
        pageAction.children = .changed([said])
        pageWords.children = .changed([pageAction])
        XCTAssertEqual(touched(Self.content(.changed([pageWords]))), [], "the page's own bar is the chrome's")
    }

    /// A TOOLBAR MADE SHOWS WHAT IT HOLDS FROM ITS FIRST FRAME - one made holding nothing among them, which no group
    /// of its own would name: it is hidden before it is ever drawn.
    func testAToolbarMadeIsShownAsItHoldsFromItsFirstFrame() {
        let made = Set(runtime.tree.takeTouchedToolbars().map(\.id))

        XCTAssertEqual(made, [.named("toolbar"), .named("empty")])
    }

    /// HOLDING NOTHING IT STANDS NOT SHOWN, as a page's foot holding none stands nowhere - the one rule that shows
    /// any view hides it, so its layout gives it neither room nor spacing; holding an item it stands shown again;
    /// hidden by its owner it stays hidden whatever it holds.
    func testHoldingNothingItStandsNotShown() throws {
        let toolbar = try XCTUnwrap(runtime.tree.root?.first(id: .named("toolbar")))
        let empty = try XCTUnwrap(runtime.tree.root?.first(id: .named("empty")))
        XCTAssertTrue(toolbar.standsShown)
        XCTAssertFalse(empty.standsShown, "holding nothing")
        XCTAssertTrue(try XCTUnwrap(runtime.tree.root?.first(id: .named("holder"))).standsShown, "no toolbar: shown")

        var emptied = HostPatch(id: .named("toolbar"), type: .toolbar)
        emptied.children = .arranged([])
        runtime.tree.apply(Self.holder(.changed([emptied])), complete: false)
        XCTAssertFalse(toolbar.standsShown, "emptied")

        var refilled = HostPatch(id: .named("toolbar"), type: .toolbar)
        refilled.children = .arranged(Self.groups())
        refilled.properties[.isVisible] = .bool(false)
        runtime.tree.apply(Self.holder(.changed([refilled])), complete: false)
        XCTAssertFalse(toolbar.standsShown, "hidden by its owner, whatever it holds")

        var shown = HostPatch(id: .named("toolbar"), type: .toolbar)
        shown.properties[.isVisible] = .bool(true)
        runtime.tree.apply(Self.holder(.changed([shown])), complete: false)
        XCTAssertTrue(toolbar.standsShown, "shown by its owner and holding its groups")
    }

    /// A TOOLBAR ASKS THE WIDTH IT IS OFFERED BY ITS BAR'S OWN HEIGHT - what its items ask where none is offered.
    /// Holding nothing it is asked nothing: it stands not shown.
    func testAToolbarAsksItsRoomsWidthAndItsBarsHeight() {
        let natural = Size(width: 180, height: 28)
        XCTAssertEqual(ToolbarRoom.size(offered: 400, natural: natural), Size(width: 400, height: 28))
        XCTAssertEqual(ToolbarRoom.size(offered: nil, natural: natural), natural)
        XCTAssertEqual(ToolbarRoom.size(offered: 90, natural: natural), Size(width: 90, height: 28),
                       "narrower than its items ask: its bar fits what it can")
    }

    // MARK: - A window over a page

    private func touches(_ patch: HostPatch) -> Bool {
        runtime.tree.apply(patch, complete: false)
        return runtime.tree.takeChromeTouched()
    }

    /// The application's one window over a page: a stack holding the toolbar and an empty one, and beside it the
    /// page's own group for its foot.
    private static func window() -> HostPatch {
        var holder = HostPatch(id: .named("holder"), type: .stack)
        var toolbar = HostPatch(id: .named("toolbar"), type: .toolbar)
        toolbar.children = .arranged(groups())
        holder.children = .arranged([toolbar, HostPatch(id: .named("empty"), type: .toolbar)])
        var content = HostPatch(id: .named("content"), type: .stack)
        content.children = .arranged([holder, group("foot", [("page action", .toolbarButton)], position: .end)])
        var page = HostPatch(id: .named("page"), type: .page)
        page.children = .arranged([content])
        var window = HostPatch(id: .named("window"), type: .window)
        window.children = .arranged([page])
        var scene = HostPatch(id: .named("scene"), type: .scene)
        scene.children = .arranged([window])
        var application = HostPatch(id: .named("application"), type: .application)
        application.children = .arranged([scene])
        return application
    }

    /// The way down to the holder as `children` change it.
    private static func holder(_ children: HostChildrenUpdate) -> HostPatch {
        var holder = HostPatch(id: .named("holder"), type: .stack)
        holder.children = children
        return content(.changed([holder]))
    }

    private static func content(_ children: HostChildrenUpdate) -> HostPatch {
        var content = HostPatch(id: .named("content"), type: .stack)
        content.children = children
        var page = HostPatch(id: .named("page"), type: .page)
        page.children = .changed([content])
        var window = HostPatch(id: .named("window"), type: .window)
        window.children = .changed([page])
        var scene = HostPatch(id: .named("scene"), type: .scene)
        scene.children = .changed([window])
        var application = HostPatch(id: .named("application"), type: .application)
        application.children = .changed([scene])
        return application
    }

    /// The toolbar's groups: one at its start, one at its end, one behind its overflow.
    private static func groups() -> [HostPatch] {
        [
            group("start", [("bold", .toolbarButton)], position: .start),
            group("end", [("share", .toolbarButton)], position: .end),
            group("more", [("clear", .toolbarButton)], position: .overflow),
        ]
    }

    /// A group saying the foot's edge, holding `items`, each with its words.
    private static func group(_ id: String, _ items: [(String, NodeType)], position: ToolbarPosition) -> HostPatch {
        var group = HostPatch(id: .named(id), type: .toolbarGroup)
        group.properties[.barEdge] = ToolbarEdge.bottom.memberValue
        group.properties[.position] = position.memberValue
        group.children = .arranged(items.map { id, type in
            var item = HostPatch(id: .named(id), type: type)
            item.children = .arranged([HostPatch(id: .named("\(id) words"), type: .text)])
            return item
        })
        return group
    }
}
