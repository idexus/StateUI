// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What a Window puts on the host boundary.
//
// A window declares its page; what it is
// called, where it stands, how big it is and where it is in its life are its
// SESSION's - state a view in it writes and reads - carried on the window node
// under StateUI's property names and units. Everything here is about the
// shape that arrives; a native host suite verifies how it is presented.

import Foundation
import XCTest
@_spi(Host) @testable import StateUI

/// A page and nothing else - what its window is told, a title bar included, being the window session's.
private struct Home: View {
    var body: some View { AnyView(node: label("home")) }
}

/// A page laying a banner over its window while a state says so, and a field under it always.
private struct Noticed: View {
    let banner: State<Bool>

    var body: some View {
        let banner = banner
        return AnyView(node: label("home")).overlays {
            if banner.wrappedValue { AnyView(node: label("banner")) }
            TextField("toast")
        }
    }
}

/// A desktop-sized window session used to verify the complete authored shape.
@MainActor
private func desktop() -> WindowSession {
    let session = WindowSession()
    session.title = "My Application"
    session.width = 1200
    session.height = 800
    session.minimumWidth = 600
    session.minimumHeight = 400
    session.x = 100
    session.y = 100
    return session
}

@MainActor
final class WindowTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
    }

    /// Every authored session property keeps its StateUI spelling and value.
    func testAWindowCarriesItsSessionProperties() {
        let node = Node.window(Home(), session: desktop()).built

        XCTAssertEqual(node.type, "Window")
        XCTAssertEqual(node.properties["Window.title"], .string("My Application"))
        XCTAssertEqual(node.properties["Window.width"], .number(1200))
        XCTAssertEqual(node.properties["Window.height"], .number(800))
        XCTAssertEqual(node.properties["Window.minimumWidth"], .number(600))
        XCTAssertEqual(node.properties["Window.minimumHeight"], .number(400))
        XCTAssertEqual(node.properties["x"], .number(100))
        XCTAssertEqual(node.properties["y"], .number(100))
    }

    /// The bar's look is values an arrangement declares on itself - no child of the window and nothing in its
    /// session.
    func testAnArrangementDeclaresItsBarAsValues() {
        let node = SidebarView {
            AnyView(node: label("menu"))
        } detail: {
            AnyView(node: label("detail"))
        }
        .showsSidebar(State(wrappedValue: true).projectedValue)
        .barBackground(.steelBlue)
        .barForegroundColor(.white)
        .node

        XCTAssertNotNil(node.properties["barBackground"])
        XCTAssertNotNil(node.properties["barForegroundColor"])
        XCTAssertEqual(node.children.count, 2, "its two pages alone: values, not declarations")
    }

    /// What a view lays over its window is one declaration after its own children: an overlay holding one ZStack
    /// of the views in the order written, letting a click beside them through. A window lays none of its own until
    /// its scene's inspector docks in it.
    func testAViewDeclaresItsOverlaysInOneStack() throws {
        XCTAssertFalse(Node.window(Home(), session: WindowSession()).built.children.contains { $0.type == .overlay })

        let node = AnyView(node: label("home")).overlays {
            AnyView(node: label("banner"))
            AnyView(node: label("toast"))
        }.node

        let overlay = try XCTUnwrap(node.children.last)
        XCTAssertEqual(overlay.type, .overlay)
        let layers = try XCTUnwrap(overlay.children.first)
        XCTAssertEqual(layers.type, .zStack)
        XCTAssertEqual(layers.properties["letsInputThrough"], .bool(true))
        XCTAssertEqual(layers.children.map { $0.properties["text"] }, [.string("banner"), .string("toast")])
    }

    /// An overlay keeps its element as another comes and goes: the one standing second stays itself as the first is
    /// taken away.
    func testAnOverlayKeepsItsElementAsAnotherGoes() {
        let banner = State(wrappedValue: true)
        let renders = Renders()

        let both = entry(in: renders.render(Noticed(banner: banner).node))

        banner.wrappedValue = false
        let alone = entry(in: renders.render(Noticed(banner: banner).node, changed: Renderer.shared.pendingChanges))

        XCTAssertNotNil(both)
        XCTAssertEqual(both, alone)
    }

    /// A declaration takes a BUILDER, so the two branches of an `if` inside one are two elements - the same rule
    /// that holds inside a `VStack`. A plain `() -> Element` would give nothing inside a branch key, and the user's
    /// focus and caret would live on in a control the author had switched away from.
    func testTheTwoBranchesOfAnIfInADeclarationAreDifferentElements() {
        func tree(editing: Bool) -> Node {
            AnyView(node: label("home"))
                .titleView {
                    if editing {
                        TextField("name")
                    } else {
                        TextField("nickname")
                    }
                }
                .node
        }

        let renders = Renders()

        let name = entry(in: renders.render(tree(editing: true)))
        let nickname = entry(in: renders.render(
            tree(editing: false), changed: Renderer.shared.pendingChanges))

        XCTAssertNotNil(name)
        XCTAssertNotNil(nickname)
        XCTAssertNotEqual(name, nickname, "both branches were given one control to share")
    }

    /// The identity of the first TextField a patch mentions, at any depth.
    private func entry(in patch: HostPatch) -> ElementID? {
        if patch.type == "TextField" { return patch.id }

        for child in patch.children {
            if let hit = entry(in: child) { return hit }
        }

        return nil
    }

    /// The maximum has to be there as well: a window has both ends, and a
    /// property missing from one of them is a gap somebody has to work around.
    func testAWindowCanBeGivenAMaximumToo() {
        let session = WindowSession()
        session.maximumWidth = 1600
        session.maximumHeight = 1200

        let node = Node.window(Home(), session: session).built

        XCTAssertEqual(node.properties["Window.maximumWidth"], .number(1600))
        XCTAssertEqual(node.properties["Window.maximumHeight"], .number(1200))
    }

    /// A window whose session says nothing about its size sends nothing about
    /// its size, which is what leaves the platform's own default in place -
    /// and, on a phone, what keeps a desktop property from arriving where it
    /// means nothing.
    func testAWindowSendsOnlyWhatItsSessionWasGiven() {
        let session = WindowSession()
        session.title = "Plain"

        let node = Node.window(Home(), session: session).built

        XCTAssertEqual(node.propertyKeys, ["Window.title"])
    }

    /// The page is still the child, whatever else the window carries - the
    /// window's own properties change the window, never what is in it.
    func testThePropertiesLeaveThePageAlone() throws {
        let node = Node.window(Home(), session: desktop()).built

        XCTAssertEqual(node.children.count, 1)
        XCTAssertEqual(try XCTUnwrap(node.children.first).type, "Page")
    }

    /// The size a session says is the window's own properties, exactly the
    /// numbers written.
    func testTheSessionsSizeIsTheWindowsProperties() {
        let patch = Renders().render(Node.window(Home(), session: desktop()))

        XCTAssertEqual(patch.properties["Window.width"], .number(1200))
        XCTAssertEqual(patch.properties["Window.minimumHeight"], .number(400))
    }

    /// A window resized through its session is a property change like any
    /// other: the window is the reader of what it was told, so the message
    /// names the window and the one property, not the page under it.
    func testResizingTheWindowSendsOnlyTheWindow() {
        let session = WindowSession()
        session.width = 1200

        let renders = Renders()
        renders.render(Node.window(Home(), session: session))

        session.width = 1400

        let patch = renders.render(
            Node.window(Home(), session: session),
            changed: Renderer.shared.pendingChanges)

        XCTAssertEqual(patch.propertyKeys, ["Window.width"])
        XCTAssertEqual(patch.children.count, 0)
    }

    /// The window node carries the five moments of its life as its events, so
    /// the host's window reports with them.
    func testAWindowsLifetimeRidesAsItsEvents() {
        let patch = Renders().render(Node.window(Home(), session: WindowSession()))

        XCTAssertEqual(
            patch.events.map { Set($0.keys) },
            ["activated", "created", "deactivated", "destroying", "stopped"])
    }

    /// A moment the platform reports moves the session's phase: out of sight before the platform made it, showing
    /// once made, in front activated, behind deactivated, out of sight stopped or going away.
    func testAMomentTheWindowReportsMovesItsPhase() throws {
        let session = WindowSession()
        let renders = Renders()

        let patch = renders.render(Node.window(Home(), session: session))
        let events = try XCTUnwrap(patch.events)
        XCTAssertEqual(session.phase, .background)

        var phases: [SessionPhase] = []
        let moments: [EventKey] = [.created, .activated, .deactivated, .stopped, .activated, .destroying]
        for moment in moments {
            XCTAssertTrue(renders.fire(try XCTUnwrap(events[moment])))
            phases.append(session.phase)
        }
        XCTAssertEqual(phases, [.inactive, .active, .inactive, .background, .active, .background])
    }
}

private extension Node {
    /// The property names this node carries, sorted - the same convenience the
    /// patches have.
    var propertyKeys: [String] { properties.keys.map(\.name).sorted() }
}
