// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// Where the application, its scenes and its windows stand as a toolkit tells what each window does, and what each
/// hears of it.
@MainActor
final class SessionPhasesTests: XCTestCase {
    /// A window's state is the application's phase - activated in use, deactivated behind another, minimized seen
    /// nowhere - told to the scene, then to the window; a window shown again is active or inactive again, no phase of
    /// its own; a state told again tells nothing.
    func testAWindowsStateIsTheApplicationsPhase() throws {
        let (runtime, lifecycle) = Self.application([("1", [Self.window("window 1")])])
        let window = try Self.window("window 1", in: "1", of: runtime)

        lifecycle.report(window, inBackground: false, activated: true)
        var changes = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertEqual(changes.phase, .active)
        XCTAssertEqual(Self.names(changes.heard), ["1 activated", "1/window 1 activated"])
        XCTAssertTrue(lifecycle.settle(windows: runtime.tree.root!.windows).heard.isEmpty, "told again, nothing")

        lifecycle.report(window, inBackground: false, activated: false)
        changes = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertEqual(changes.phase, .inactive)
        XCTAssertEqual(Self.names(changes.heard), ["1 deactivated", "1/window 1 deactivated"])

        lifecycle.report(window, inBackground: true, activated: true)
        changes = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertEqual(changes.phase, .background, "minimized, whatever its activation")
        XCTAssertEqual(Self.names(changes.heard), ["1 stopped", "1/window 1 stopped"])

        lifecycle.report(window, inBackground: false, activated: false)
        changes = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertEqual(changes.phase, .inactive)
        XCTAssertEqual(Self.names(changes.heard), ["1 deactivated", "1/window 1 deactivated"],
            "shown again: behind another")

        lifecycle.report(window, inBackground: false, activated: true)
        XCTAssertEqual(Self.names(lifecycle.settle(windows: runtime.tree.root!.windows).heard),
                       ["1 activated", "1/window 1 activated"])
    }

    /// One window deactivated as another of the application is activated is one move: the application stays in use,
    /// the scene hears nothing, and what leaves hears it before what is activated.
    func testMovingBetweenTheApplicationsWindowsKeepsItInUse() throws {
        let (runtime, lifecycle) = Self.application([("1", [Self.window("window 1"), Self.window("tool 2", kind: "tool")])])
        let window = try Self.window("window 1", in: "1", of: runtime)
        let tool = try Self.window("tool 2", in: "1", of: runtime)
        lifecycle.report(window, inBackground: false, activated: true)
        _ = lifecycle.settle(windows: runtime.tree.root!.windows)

        lifecycle.report(window, inBackground: false, activated: false)
        lifecycle.report(tool, inBackground: false, activated: true)
        let changes = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertNil(changes.phase, "still in use")
        XCTAssertEqual(Self.names(changes.heard), ["1/window 1 deactivated", "1/tool 2 activated"])
    }

    /// The window a user comes back to is the one activated last among those asked: a window told again later, but
    /// not activated, keeps its place; a window never activated is none.
    func testTheWindowActivatedLastIsTheOneComeBackTo() throws {
        let (runtime, lifecycle) = Self.application([
            ("1", [Self.window("window 1")]), ("2", [Self.window("window 1")]), ("3", [Self.window("window 1")]),
        ])
        let (first, second, third) = (
            try Self.window("window 1", in: "1", of: runtime), try Self.window("window 1", in: "2", of: runtime),
            try Self.window("window 1", in: "3", of: runtime))

        lifecycle.report(first, inBackground: false, activated: true)
        lifecycle.report(second, inBackground: false, activated: true)
        lifecycle.report(first, inBackground: false, activated: false)
        lifecycle.report(third, inBackground: false, activated: true)

        XCTAssertTrue(lifecycle.activatedLast(among: [first, second]) === second)
        XCTAssertTrue(lifecycle.activatedLast(among: [first, second, third]) === third)
        lifecycle.report(first, inBackground: false, activated: true)
        XCTAssertTrue(lifecycle.activatedLast(among: [first, second]) === first)
        XCTAssertNil(lifecycle.activatedLast(among: []))
    }

    /// The display's frames come from a window the screen shows: the one the user is in, else the first on the screen
    /// - one minimized, or hidden by its scene, draws no frame - else the first.
    func testTheFramesComeFromAWindowTheScreenShows() throws {
        let (runtime, lifecycle) = Self.application([
            ("1", [Self.window("window 1", [.hidesWhenInactive: .bool(true)])]), ("2", [Self.window("window 1")]),
        ])
        let first = try Self.window("window 1", in: "1", of: runtime)
        let second = try Self.window("window 1", in: "2", of: runtime)
        let windows = [first, second]
        XCTAssertTrue(lifecycle.framesWindow(among: windows) === first, "none told: the first")

        lifecycle.report(second, inBackground: false, activated: true)
        _ = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertTrue(lifecycle.framesWindow(among: windows) === second, "the one the user is in")
        XCTAssertTrue(lifecycle.isHiddenByScene(first))

        lifecycle.report(second, inBackground: true, activated: false)
        _ = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertTrue(lifecycle.framesWindow(among: windows) === first, "every window off the screen: the first")

        lifecycle.report(first, inBackground: false, activated: true)
        _ = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertTrue(lifecycle.framesWindow(among: windows) === first, "back on the screen, the user in it")
        lifecycle.report(first, inBackground: true, activated: false)
        lifecycle.report(second, inBackground: false, activated: false)
        _ = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertTrue(lifecycle.framesWindow(among: windows) === second, "the first minimized: the next on the screen")
    }

    /// The application gone behind another, the frames stay with the window the user was in last while the screen
    /// shows it - not the first of its windows.
    func testTheFramesStayWithTheWindowTheUserLeft() throws {
        let (runtime, lifecycle) = Self.application([("1", [Self.window("window 1")]), ("2", [Self.window("window 1")])])
        let windows = [try Self.window("window 1", in: "1", of: runtime), try Self.window("window 1", in: "2", of: runtime)]
        lifecycle.report(windows[1], inBackground: false, activated: true)
        _ = lifecycle.settle(windows: runtime.tree.root!.windows)

        lifecycle.report(windows[1], inBackground: false, activated: false)
        XCTAssertEqual(lifecycle.settle(windows: runtime.tree.root!.windows).phase, .inactive)
        XCTAssertTrue(lifecycle.framesWindow(among: windows) === windows[1])
    }

    /// A window moved to another scene: everything leaving hears it before anything activated, whichever scene stands
    /// first in the tree.
    func testAMoveToAnotherSceneSaysWhatLeavesFirst() throws {
        let (runtime, lifecycle) = Self.application([("destination", [Self.window("window 1")]), ("source", [Self.window("window 1")])])
        let old = try Self.window("window 1", in: "source", of: runtime)
        let new = try Self.window("window 1", in: "destination", of: runtime)
        lifecycle.report(old, inBackground: false, activated: true)
        _ = lifecycle.settle(windows: runtime.tree.root!.windows)

        lifecycle.report(old, inBackground: false, activated: false)
        lifecycle.report(new, inBackground: false, activated: true)
        let changes = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertNil(changes.phase)
        XCTAssertEqual(Self.names(changes.heard), [
            "source deactivated", "source/window 1 deactivated", "destination activated", "destination/window 1 activated",
        ])
    }

    /// The scene in front is the one whose window was activated last: the application going behind another moves it
    /// nowhere, another scene's window activated moves it there - and that scene hears it.
    func testOnlyAnotherScenesWindowMovesTheSceneInFront() throws {
        let (runtime, lifecycle) = Self.application([("1", [Self.window("window 1")]), ("2", [Self.window("window 1")])])
        let first = try Self.window("window 1", in: "1", of: runtime)
        let second = try Self.window("window 1", in: "2", of: runtime)
        let scene1 = try XCTUnwrap(first.enclosing(type: .scene))

        lifecycle.report(first, inBackground: false, activated: true)
        _ = lifecycle.settle(windows: runtime.tree.root!.windows)
        lifecycle.report(first, inBackground: false, activated: false)
        XCTAssertEqual(lifecycle.settle(windows: runtime.tree.root!.windows).phase, .inactive)
        XCTAssertTrue(lifecycle.front === scene1, "the application behind another moves no scene")

        lifecycle.report(second, inBackground: false, activated: true)
        let changes = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertTrue(lifecycle.front === second.enclosing(type: .scene))
        XCTAssertTrue(changes.standing, "the scene in front moved")
        XCTAssertEqual(Self.names(changes.heard), ["2 activated", "2/window 1 activated"])
    }

    /// A window that hides while another scene is in front stands hidden, and stopped, while one is; it stands again
    /// as its scene comes to the front. Before any scene came to the front, none hides.
    func testAWindowHidesWhileAnotherSceneIsInFront() throws {
        let (runtime, lifecycle) = Self.application([
            ("1", [Self.window("window 1"), Self.window("tool 2", kind: "tool", [.hidesWhenInactive: .bool(true)])]),
            ("2", [Self.window("window 1")]),
        ])
        let first = try Self.window("window 1", in: "1", of: runtime)
        let tool = try Self.window("tool 2", in: "1", of: runtime)
        let second = try Self.window("window 1", in: "2", of: runtime)
        XCTAssertFalse(lifecycle.isHiddenByScene(tool), "no scene in front yet")

        lifecycle.report(first, inBackground: false, activated: true)
        _ = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertFalse(lifecycle.isHiddenByScene(tool))

        lifecycle.report(first, inBackground: false, activated: false)
        lifecycle.report(second, inBackground: false, activated: true)
        var changes = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertTrue(lifecycle.isHiddenByScene(tool))
        XCTAssertFalse(lifecycle.isHiddenByScene(second), "a window that does not hide")
        XCTAssertTrue(Self.names(changes.heard).contains("1/tool 2 stopped"))

        lifecycle.report(second, inBackground: false, activated: false)
        lifecycle.report(first, inBackground: false, activated: true)
        changes = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertFalse(lifecycle.isHiddenByScene(tool))
        XCTAssertEqual(Self.names(changes.heard).filter { $0.hasPrefix("1/tool 2") }, ["1/tool 2 deactivated"])
    }

    /// A window that floats does so while the application is in front - and before it is told it is not - and
    /// sinks with it while another application is in use.
    func testAWindowFloatsWhileTheApplicationIsInFront() throws {
        let (runtime, lifecycle) = Self.application([
            ("1", [Self.window("window 1"), Self.window("tool 2", kind: "tool", [.floatsOnTop: .bool(true)])]),
        ])
        let window = try Self.window("window 1", in: "1", of: runtime)
        let tool = try Self.window("tool 2", in: "1", of: runtime)
        XCTAssertTrue(lifecycle.floats(tool))
        XCTAssertFalse(lifecycle.floats(window), "a window that does not say so")

        lifecycle.report(window, inBackground: false, activated: true)
        _ = lifecycle.settle(windows: runtime.tree.root!.windows)
        lifecycle.report(window, inBackground: false, activated: false)
        let changes = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertFalse(lifecycle.floats(tool))
        XCTAssertTrue(changes.standing, "the floating windows sink")
        XCTAssertEqual(WindowTraits(of: tool, in: lifecycle).floatsOnTop, false)
    }

    /// A scene is stopped while every window of it is out of sight, and not while one of them stands on the screen;
    /// a hidden application stops everything, whatever its windows do.
    func testASceneIsStoppedWhileEveryWindowOfItIsOutOfSight() throws {
        let (runtime, lifecycle) = Self.application([("1", [Self.window("window 1"), Self.window("tool 2", kind: "tool")])])
        let window = try Self.window("window 1", in: "1", of: runtime)
        let tool = try Self.window("tool 2", in: "1", of: runtime)

        lifecycle.report(window, inBackground: true, activated: false)
        var changes = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertEqual(changes.phase, .inactive, "a window of it still stands on the screen")
        XCTAssertEqual(Self.names(changes.heard), ["1 deactivated", "1/window 1 stopped", "1/tool 2 deactivated"])

        lifecycle.report(tool, inBackground: true, activated: false)
        changes = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertEqual(Self.names(changes.heard), ["1 stopped", "1/tool 2 stopped"])

        lifecycle.report(tool, inBackground: false, activated: true)
        changes = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertEqual(Self.names(changes.heard), ["1 activated", "1/tool 2 activated"])

        lifecycle.isHidden = true
        changes = lifecycle.settle(windows: runtime.tree.root!.windows)
        XCTAssertEqual(changes.phase, .background)
        XCTAssertEqual(Self.names(changes.heard), ["1 stopped", "1/tool 2 stopped"])
    }

    /// As the application ends, each window hears that it is going; a scene ends with its windows.
    func testTheEndingTellsEveryWindow() {
        let (runtime, _) = Self.application([
            ("1", [Self.window("window 1"), Self.window("tool 2", kind: "tool")]),
            ("2", [Self.window("about 1", kind: "about")]),
        ])

        XCTAssertEqual(Self.names(SessionPhases.ending(windows: runtime.tree.root!.windows)), [
            "1/window 1 destroying", "1/tool 2 destroying", "2/about 1 destroying",
        ])
    }

    /// The core hears the phase the runtime settles, and the window's session moves with it.
    func testTheCoreAndTheWindowHearThePhase() throws {
        PhasesApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        defer { HostBoundary.setApplicationPhase(.active) }
        let window = try XCTUnwrap(OpenScenes.shared.list.first).windowSession(StructuralKey.window(kind: nil, serial: 1))
        let element = try XCTUnwrap(runtime.tree.root?.windows.first)

        runtime.windowStateChanged(element, inBackground: true, activated: false)
        runtime.settlePhases()
        XCTAssertEqual(StandardEnvironment.application.phase, .background)
        XCTAssertEqual(window.phase, .background)

        runtime.windowStateChanged(element, inBackground: false, activated: true)
        runtime.settlePhases()
        XCTAssertEqual(StandardEnvironment.application.phase, .active)
        XCTAssertEqual(window.phase, .active)
    }

    /// The application back at the front from out of sight reads its environment again - the zone and the languages
    /// a platform tells no change of - and its first activation, or a move between its windows, does not.
    func testTheEnvironmentIsReadAgainBackAtTheFront() throws {
        PhasesApplication.register()
        let runtime = HostRuntime.still()
        let toolkit = ReadingAgain()
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        defer { HostBoundary.setApplicationPhase(.active) }
        let element = try XCTUnwrap(runtime.tree.root?.windows.first)

        runtime.windowStateChanged(element, inBackground: false, activated: true)
        runtime.settlePhases()
        XCTAssertEqual(toolkit.read, 0, "the first activation reads what the host reported as it started")

        runtime.windowStateChanged(element, inBackground: true, activated: false)
        runtime.settlePhases()
        XCTAssertEqual(toolkit.read, 0, "out of sight")

        runtime.windowStateChanged(element, inBackground: false, activated: true)
        runtime.settlePhases()
        XCTAssertEqual(toolkit.read, 1, "back at the front")

        runtime.settlePhases()
        XCTAssertEqual(toolkit.read, 1, "a settling that moves nothing reads nothing")
    }

    /// A phase settled in the middle of the user's transaction - as a toolkit tells one while the host shows a
    /// window - is heard once it is over.
    func testAPhaseSettledInsideATransactionWaitsForItsEnd() throws {
        PhasesApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        defer { HostBoundary.setApplicationPhase(.active) }
        let window = try XCTUnwrap(OpenScenes.shared.list.first).windowSession(StructuralKey.window(kind: nil, serial: 1))
        let element = try XCTUnwrap(runtime.tree.root?.windows.first)
        runtime.windowStateChanged(element, inBackground: false, activated: true)
        runtime.settlePhases()
        XCTAssertEqual(window.phase, .active, "in front before the transaction")

        runtime.pump.performUserTransaction {
            runtime.windowStateChanged(element, inBackground: true, activated: false)
            runtime.settlePhases()
            XCTAssertNotEqual(window.phase, .background, "heard in the middle of the transaction")
        }
        XCTAssertEqual(window.phase, .background)
    }

    /// An application of `scenes`, each its windows, and the lifecycle a runtime holds for it.
    private static func application(_ scenes: [(String, [HostPatch])]) -> (HostRuntime, SessionPhases) {
        let runtime = HostRuntime.still()
        var root = HostPatch(id: .named("application"), type: .application)
        root.children = .arranged(scenes.map { name, windows in
            var scene = HostPatch(id: .named(name), type: .scene)
            scene.children = .arranged(windows)
            return scene
        })
        runtime.tree.apply(root, complete: true)
        return (runtime, runtime.sessionPhases)
    }

    /// A window element named `name`, of `kind` where it is not of the group with no name, saying `properties`.
    private static func window(_ name: String, kind: String? = nil, _ properties: [PropertyKey: MemberValue] = [:]) -> HostPatch {
        var window = HostPatch(id: .named(name), type: .window)
        window.properties = properties
        if let kind { window.properties[.windowKind] = .name(kind) }
        return window
    }

    /// The window `name` of scene `scene`.
    private static func window(_ name: String, in scene: String, of runtime: HostRuntime) throws -> MountedElement {
        try XCTUnwrap(runtime.tree.root?.first(id: .named(scene))?.first(id: .named(name)))
    }

    /// What was heard, as "scene event" and "scene/window event", each event by its own name.
    private static func names(_ heard: [SessionPhases.Heard]) -> [String] {
        heard.map { each in
            let name = { (element: MountedElement?) in
                guard case .named(let name)? = element?.id else { return "?" }
                return name
            }
            let scene = each.element.enclosing(type: .scene)
            let path = each.element.type == .scene ? name(scene) : "\(name(scene))/\(name(each.element))"
            return "\(path) \(each.event.memberName)"
        }
    }
}

private struct PhasesApplication: Application {
    var body: some Scene { WindowGroup { Text("phases") } }
}

/// A toolkit counting how often the environment is read again.
@MainActor
private final class ReadingAgain: RuntimeToolkit {
    private(set) var read = 0

    func presentRendered(touchedChrome: Bool) {}
    func presentFrame(movedChrome: Bool) {}
    func perform(_ call: HostActCall) {}
    func open(link address: String) {}
    func turn(_ toggle: MountedElement) {}
    func focus(_ element: MountedElement) {}
    func readEnvironmentAgain() { read += 1 }
}
