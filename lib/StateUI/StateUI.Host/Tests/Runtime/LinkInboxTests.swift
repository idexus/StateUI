// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A link the application is asked to open, given to one window by one rule on every host, and held until a window
/// that hears links stands.
@MainActor
final class LinkInboxTests: XCTestCase {
    /// A link goes to the window the platform names where a view of it hears links, else to the window activated
    /// last where one does, else to the first; a window none of whose views hears links is never given one.
    func testALinkGoesToTheWindowTheRuleChooses() throws {
        let runtime = Self.windows(["deaf": false, "first": true, "second": true])
        let windows = runtime.tree.root?.windows ?? []
        let (deaf, first, second) = try (
            Self.window("deaf window", runtime), Self.window("first window", runtime), Self.window("second window", runtime))
        var inbox = LinkInbox()

        inbox.opened("notes://1", in: second)
        XCTAssertEqual(Self.names(inbox.deliver(to: windows, activatedLast: { _ in first })), ["second notes://1"])

        inbox.opened("notes://2", in: deaf)
        XCTAssertEqual(Self.names(inbox.deliver(to: windows, activatedLast: { _ in second })), ["second notes://2"],
                       "the window activated last that hears, where the one named hears none")

        inbox.opened("notes://3", in: nil)
        XCTAssertEqual(Self.names(inbox.deliver(to: windows, activatedLast: { _ in nil })), ["first notes://3"],
                       "the first that hears, where none was activated")
        XCTAssertFalse(inbox.isWaiting)
    }

    /// A link no window can hear yet waits, in order with any after it, until one stands - a start a link made.
    func testALinkWaitsForAWindowThatHearsIt() throws {
        let runtime = Self.windows(["deaf": false])
        var inbox = LinkInbox()

        inbox.opened("notes://1", in: nil)
        inbox.opened("notes://2", in: nil)
        XCTAssertTrue(inbox.deliver(to: runtime.tree.root?.windows ?? [], activatedLast: { _ in nil }).isEmpty)
        XCTAssertTrue(inbox.isWaiting)

        let later = Self.windows(["deaf": false, "first": true])
        XCTAssertEqual(Self.names(inbox.deliver(to: later.tree.root?.windows ?? [], activatedLast: { _ in nil })),
                       ["first notes://1", "first notes://2"])
    }

    /// On a host: a link opened before the first window stands reaches the window's handler once it does, with
    /// the scene's state; one opened after, at once.
    func testALinkOpenedBeforeTheFirstWindowReachesIt() async throws {
        heard = []
        LinkedApplication.register()
        let runtime = HostRuntime.still()
        runtime.openLink("notes://note/7")
        XCTAssertEqual(heard, [], "no window yet")

        runtime.connectWindow()
        for _ in 0..<5 {
            runtime.pump.turn()
            await Task.yield()
        }
        XCTAssertEqual(heard, ["notes://note/7"])

        runtime.openLink("notes://note/8")
        for _ in 0..<5 {
            runtime.pump.turn()
            await Task.yield()
        }
        XCTAssertEqual(heard, ["notes://note/7", "notes://note/8"])
    }

    /// Every view of the window given a link that hears links hears it, the outermost first.
    func testEveryViewOfTheWindowThatHearsLinksHearsIt() throws {
        let runtime = HostRuntime.still()
        var root = HostPatch(id: .named("application"), type: .application)
        var scene = HostPatch(id: .scene("1"), type: .scene)
        var window = HostPatch(id: .named("window"), type: .window)
        var outer = HostPatch(id: .named("outer"), type: .stack)
        outer.events = .replace([.linkOpened: 1])
        var plain = HostPatch(id: .named("plain"), type: .text)
        plain.properties = [.text: .string("plain")]
        var inner = HostPatch(id: .named("inner"), type: .text)
        inner.events = .replace([.linkOpened: 2])
        outer.children = .arranged([plain, inner])
        window.children = .arranged([outer])
        scene.children = .arranged([window])
        root.children = .arranged([scene])
        runtime.tree.apply(root, complete: true)

        var inbox = LinkInbox()
        inbox.opened("notes://1", in: nil)
        XCTAssertEqual(Self.names(inbox.deliver(to: runtime.tree.root?.windows ?? [], activatedLast: { _ in nil })),
                       ["outer notes://1", "inner notes://1"])
    }

    /// An application of one scene whose windows each show a view that hears links or not, by name - the window's
    /// view named for it.
    private static func windows(_ hearing: KeyValuePairs<String, Bool>) -> HostRuntime {
        let runtime = HostRuntime.still()
        var root = HostPatch(id: .named("application"), type: .application)
        var scene = HostPatch(id: .scene("1"), type: .scene)
        scene.children = .arranged(hearing.enumerated().map { place, each in
            var window = HostPatch(id: .named("\(each.key) window"), type: .window)
            var view = HostPatch(id: .named(each.key), type: .stack)
            if each.value { view.events = .replace([.linkOpened: Int32(place + 1)]) }
            window.children = .arranged([view])
            return window
        })
        root.children = .arranged([scene])
        runtime.tree.apply(root, complete: true)
        return runtime
    }

    private static func window(_ name: String, _ runtime: HostRuntime) throws -> MountedElement {
        try XCTUnwrap(runtime.tree.root?.first(id: .named(name)))
    }

    /// Each delivery as "view address".
    private static func names(_ delivered: [(view: MountedElement, address: String)]) -> [String] {
        delivered.map { each in
            guard case .named(let name) = each.view.id else { return "? \(each.address)" }
            return "\(name) \(each.address)"
        }
    }

    /// A sheet in an arrangement's slots hears its window's link, as a sheet on page content does.
    func testALinkReachesASheetDeclaredOnAnArrangement() throws {
        for owner in [NodeType.navigationStack, .tabView, .sidebarView] {
            let runtime = HostRuntime.still()
            var window = HostPatch(id: .named("window"), type: .window)
            var arrangement = HostPatch(id: .named("arrangement"), type: owner)
            var sheet = HostPatch(id: .named("sheet"), type: .sheet)
            var editing = HostPatch(id: .named("editing"), type: .page)
            editing.events = .replace([.linkOpened: 1])
            sheet.children = .arranged([editing])
            var pages = [HostPatch(id: .named("page"), type: .page)]
            if owner == .sidebarView {
                pages.append(HostPatch(id: .named("detail"), type: .page))
            }
            arrangement.children = .arranged(pages + [sheet])
            window.children = .arranged([arrangement])
            runtime.tree.apply(window, complete: true)
            let mounted = try XCTUnwrap(runtime.tree.root)
            XCTAssertEqual(runtime.tree.presentedSheets(in: mounted).count, 1)

            var inbox = LinkInbox()
            inbox.opened("notes://edit/7", in: mounted)
            XCTAssertEqual(Self.names(inbox.deliver(to: [mounted], activatedLast: { _ in nil })),
                           ["editing notes://edit/7"], "\(owner)")
            XCTAssertFalse(inbox.isWaiting)
        }
    }
}

/// The addresses the linked application's windows heard.
@MainActor private var heard: [String] = []

private struct LinkedApplication: Application {
    var body: some Scene {
        WindowGroup {
            Text("linked")
                .onLinkOpened { @MainActor in heard.append($0) }
        }
    }
}
