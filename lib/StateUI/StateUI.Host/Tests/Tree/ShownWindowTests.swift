// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// What a window asks its host to show, as it changes.
@MainActor
final class ShownWindowTests: XCTestCase {
    /// A window shows the first arrangement of pages among its children and its overlay, says each only when it
    /// changes, and is told it was made once.
    func testAWindowSaysWhatItShowsOnlyAsItChanges() throws {
        let runtime = HostRuntime.still()
        func window(_ children: [HostPatch]) -> HostPatch {
            var window = HostPatch(id: .named("window"), type: .window)
            window.events = .replace([.created: 5])
            window.children = .arranged(children)
            return window
        }
        runtime.tree.apply(window([HostPatch(id: .named("page"), type: .page)]), complete: true)
        var told: [Int32] = []
        runtime.tree.tellPhase = { told.append($0) }
        let shownWindow = ShownWindow()

        let first = shownWindow.show(try XCTUnwrap(runtime.tree.root), in: runtime.sessionPhases)
        XCTAssertEqual(first.arrangement?.shown?.id, .named("page"))
        XCTAssertNil(first.arrangement?.previous)
        XCTAssertEqual(told, [5])
        XCTAssertNil(first.overlays, "no overlay, before or now: nothing to say")

        let again = shownWindow.show(try XCTUnwrap(runtime.tree.root), in: runtime.sessionPhases)
        XCTAssertNil(again.arrangement)
        XCTAssertNil(again.overlays, "nothing new to lay over")
        XCTAssertEqual(told, [5], "told it was made once")
    }

    private func node(_ id: String, _ type: NodeType, _ children: [HostPatch] = []) -> HostPatch {
        var patch = HostPatch(id: .named(id), type: type)
        patch.children = .arranged(children)
        return patch
    }

    /// An overlay `id`, holding one layer.
    private func overlay(_ id: String) -> HostPatch {
        node(id, .overlay, [node("\(id).layer", .zStack)])
    }

    /// A sheet `id` presenting `page` while it shows; nothing where it does not.
    private func sheet(_ id: String, _ page: HostPatch, shows: Bool) -> HostPatch {
        node(id, .sheet, shows ? [page] : [])
    }

    /// The window's page is what it shows, the pages its views present the sheets over it, in the order they showed:
    /// one presented in a sheet over that one, one presented from beneath over the top one; a sheet closing takes the
    /// one in it away.
    func testTheSheetsAreThePagesItsViewsPresentInTheOrderTheyShowed() throws {
        let runtime = HostRuntime.still()
        func tree(_ shown: Set<String>) -> HostPatch {
            node("window", .window, [
                node("stack", .navigationStack, [node("home", .page, [node("content", .vStack, [
                    node("edit", .button, [sheet("editing", node("editor", .page, [
                        node("pick", .button, [sheet("picking", node("picker", .page), shows: shown.contains("picker"))]),
                    ]), shows: shown.contains("editor"))]),
                    node("share", .button, [sheet("sharing", node("sharer", .page), shows: shown.contains("sharer"))]),
                ])])]),
            ])
        }
        let shownWindow = ShownWindow()
        func show(_ shown: Set<String>) throws -> ShownWindow.Changes {
            runtime.tree.apply(tree(shown), complete: true)
            return shownWindow.show(try XCTUnwrap(runtime.tree.root), in: runtime.sessionPhases)
        }

        XCTAssertEqual(try show([]).arrangement?.shown?.id, .named("stack"))
        XCTAssertEqual(try show(["editor"]).sheets?.map(\.id), [.named("editor")])
        XCTAssertEqual(try show(["editor", "picker"]).sheets?.map(\.id), [.named("editor"), .named("picker")])
        XCTAssertEqual(try show(["editor", "picker", "sharer"]).sheets?.map(\.id),
                       [.named("editor"), .named("picker"), .named("sharer")], "from beneath, over the top one")
        XCTAssertEqual(try show(["sharer"]).sheets?.map(\.id), [.named("sharer")], "the editor took its picker away")
    }

    /// The overlays a window lays over its pages: those its shown path declares, the outer under the inner, then the
    /// library's own; a sheet lays its own over itself, apart; a page pushed over another takes that page's away.
    func testTheOverlaysOfAWindowStandInThePathsOrder() throws {
        let runtime = HostRuntime.still()
        func tree(pushed: Bool) -> HostPatch {
            node("window", .window, [
                node("stack", .navigationStack, [
                    node("home", .page, [node("content", .vStack, [
                        node("words", .text, [sheet("sheeting", node("sheet", .page, [overlay("sheet's")]), shows: true)]),
                        overlay("home's"),
                    ])]),
                ] + (pushed ? [node("detail", .page)] : []) + [overlay("stack's")]),
                overlay("inspector"),
            ])
        }
        runtime.tree.apply(tree(pushed: false), complete: true)
        let shownWindow = ShownWindow()
        let root = try XCTUnwrap(runtime.tree.root)

        let first = shownWindow.show(root, in: runtime.sessionPhases)
        XCTAssertEqual(first.overlays?.map(\.id), [.named("stack's"), .named("home's"), .named("inspector")],
                       "the window's, under its sheets")
        XCTAssertEqual(first.sheetOverlays?.map(\.sheet.id), [.named("sheet")])
        XCTAssertEqual(first.sheetOverlays?.map { $0.overlays.map(\.id) }, [[.named("sheet's")]], "the sheet's own, over it")

        runtime.tree.apply(tree(pushed: true), complete: true)
        let pushed = shownWindow.show(root, in: runtime.sessionPhases)
        XCTAssertEqual(pushed.overlays?.map(\.id), [.named("stack's"), .named("inspector")],
                       "the home page's went with it")
        XCTAssertNil(pushed.sheetOverlays, "the sheet's stand as they stood")
    }

    /// A window's place and size are four requests, each said alone where the tree changed it; one it keeps, or
    /// takes away, moves nothing.
    func testAWindowsFrameIsFourRequestsEachAlone() throws {
        let runtime = HostRuntime.still()
        var window = HostPatch(id: .named("window"), type: .window)
        window.properties = [.x: .number(40), WindowContract.width.token: .number(640)]
        runtime.tree.apply(window, complete: true)
        let shownWindow = ShownWindow()
        let root = try XCTUnwrap(runtime.tree.root)
        func change(_ properties: [PropertyKey: MemberValue],
            clearing cleared: [PropertyKey] = []) -> WindowFrameRequest? {
            var patch = HostPatch(id: .named("window"), type: .window)
            patch.properties = properties
            patch.clearedProperties = cleared
            runtime.tree.apply(patch, complete: false)
            return shownWindow.show(root, in: runtime.sessionPhases).frame
        }

        XCTAssertEqual(shownWindow.show(root, in: runtime.sessionPhases).frame, WindowFrameRequest(x: 40, width: 640))
        XCTAssertEqual(
            change([.x: .number(40), WindowContract.width.token: .number(800),
                WindowContract.height.token: .number(480)]), WindowFrameRequest(width: 800, height: 480))
        XCTAssertNil(change([:]), "nothing changed: the window stays where the user put it")
        XCTAssertNil(change([:], clearing: [.x]), "a request taken away moves nothing")
        XCTAssertEqual(change([.x: .number(40)]), WindowFrameRequest(x: 40), "asked again, it moves the window again")
        XCTAssertNil(change([WindowContract.width.token: .number(-1)]), "a size below nothing asks for none")
    }

    /// A window's bounds are said the first time and where they change; a greatest below the least is the least.
    func testAWindowsGreatestSizeNeverStandsBelowItsLeast() throws {
        let runtime = HostRuntime.still()
        var window = HostPatch(id: .named("window"), type: .window)
        window.properties = [WindowContract.minimumWidth.token: .number(400), WindowContract.maximumWidth.token: .number(300), WindowContract.maximumHeight.token: .number(900)]
        runtime.tree.apply(window, complete: true)
        let shownWindow = ShownWindow()
        let root = try XCTUnwrap(runtime.tree.root)

        let bounds = try XCTUnwrap(shownWindow.show(root, in: runtime.sessionPhases).sizeLimits)
        XCTAssertEqual(bounds.minimumWidth, 400)
        XCTAssertEqual(bounds.maximumWidth, 400, "the least wins")
        XCTAssertNil(bounds.minimumHeight, "unsaid: the toolkit's own")
        XCTAssertEqual(bounds.maximumHeight, 900)
        XCTAssertNil(shownWindow.show(root, in: runtime.sessionPhases).sizeLimits, "said once until they change")
    }
}
