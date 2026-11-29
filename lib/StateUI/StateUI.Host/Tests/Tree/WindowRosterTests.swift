// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// The windows a tree holds, as a host keeps them.
@MainActor
final class WindowRosterTests: XCTestCase {
    /// Each window element has a controller, in the tree's order: one the tree keeps keeps its controller, one it
    /// no longer holds is closed, and the first window is said where it is another - come, or the next standing in
    /// for one gone.
    func testAWindowKeepsItsControllerWhileTheTreeHoldsIt() throws {
        final class Controller {
            let name: String
            init(_ name: String) { self.name = name }
        }
        let runtime = HostRuntime.still()
        func scene(_ windows: [String]) {
            var scene = HostPatch(id: .named("scene"), type: .scene)
            scene.children = .arranged(windows.map { HostPatch(id: .named($0), type: .window) })
            runtime.tree.apply(scene, complete: false)
        }
        let roster = WindowRoster<Controller>()
        var made: [String] = []
        var closed: [String] = []
        func update() -> Bool {
            roster.update(
                root: runtime.tree.root,
                make: { element in
                    guard case .named(let name) = element.id else { return Controller("?") }
                    made.append(name)
                    return Controller(name)
                },
                close: { closed.append($0.name) })
        }

        scene(["main", "note"])
        XCTAssertTrue(update(), "the first window came")
        XCTAssertEqual(roster.controllers.map(\.name), ["main", "note"])
        let note = try XCTUnwrap(runtime.tree.root?.first(id: .named("note")))
        XCTAssertEqual(roster.controller(of: note)?.name, "note")

        scene(["main", "note"])
        XCTAssertFalse(update())
        XCTAssertEqual(made, ["main", "note"], "the windows kept keep their controllers")

        scene(["main"])
        XCTAssertFalse(update(), "the first window stands")
        XCTAssertEqual(closed, ["note"])
        XCTAssertEqual(roster.controllers.map(\.name), ["main"])

        scene(["main", "note"])
        XCTAssertFalse(update(), "a window after the first")
        scene(["note"])
        XCTAssertTrue(update(), "the next window is the first now")
        scene(["main", "note"])
        XCTAssertTrue(update(), "a window come before the first")

        scene(["main", "note", "fonts"])
        _ = update()
        closed = []
        scene([])
        _ = update()
        XCTAssertEqual(closed, ["fonts", "note", "main"], "the last first: a window before the one it belongs to")
    }

    /// A window's traits are said the first time and where they change; what it leaves unsaid of its buttons is
    /// the toolkit's.
    func testAWindowsTraitsAreSaidWhereTheyChange() throws {
        let runtime = HostRuntime.still()
        var window = HostPatch(id: .named("window"), type: .window)
        window.properties = [.isMinimizable: .bool(false), .floatsOnTop: .bool(true)]
        runtime.tree.apply(window, complete: true)
        let shownWindow = ShownWindow()
        let root = try XCTUnwrap(runtime.tree.root)

        let traits = try XCTUnwrap(shownWindow.show(root, in: runtime.sessionPhases).traits)
        XCTAssertNil(traits.isMaximizable, "unsaid: the toolkit's own")
        XCTAssertEqual(traits.isMinimizable, false)
        XCTAssertTrue(traits.floatsOnTop)
        XCTAssertNil(shownWindow.show(root, in: runtime.sessionPhases).traits, "said once until they change")
    }

    /// Scenes put in another order, each window keeps its controller - windows of one name in two scenes told apart -
    /// and the first window is said to be another; a scene gone closes its window alone.
    func testScenesReorderedKeepEachWindowsController() throws {
        final class Controller {}
        let runtime = HostRuntime.still()
        let roster = WindowRoster<Controller>()
        var closed: [Controller] = []
        func update(_ scenes: [String]) -> Bool {
            var root = HostPatch(id: .named("app"), type: .application)
            root.children = .arranged(scenes.map { name in
                var window = HostPatch(id: .named("document"), type: .window)
                window.children = .arranged([HostPatch(id: .named("page"), type: .text)])
                var scene = HostPatch(id: .named(name), type: .scene)
                scene.children = .arranged([window])
                return scene
            })
            runtime.tree.apply(root, complete: false)
            return roster.update(root: runtime.tree.root, make: { _ in Controller() }, close: { closed.append($0) })
        }

        XCTAssertTrue(update(["draft", "reference"]))
        let (draft, reference) = (try XCTUnwrap(roster.controllers.first), try XCTUnwrap(roster.controllers.last))
        XCTAssertFalse(draft === reference)
        XCTAssertTrue(update(["reference", "draft"]))
        XCTAssertEqual(roster.controllers.map(ObjectIdentifier.init), [reference, draft].map(ObjectIdentifier.init))
        let page = try XCTUnwrap(runtime.tree.root?.first(id: .named("reference"))?.first(id: .named("page")))
        XCTAssertTrue(roster.controller(of: page) === reference)
        XCTAssertTrue(closed.isEmpty)

        XCTAssertFalse(update(["reference"]))
        XCTAssertEqual(closed.map(ObjectIdentifier.init), [ObjectIdentifier(draft)])
        XCTAssertTrue(roster.controller(of: page) === reference)
    }
}
