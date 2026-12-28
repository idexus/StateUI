// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

@MainActor
final class AppKitSessionTests: XCTestCase {
    @MainActor
    func testApplicationScenesOwnAllOfTheirNativeWindows() {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        host.applyForTesting(tree(
            scene("1", windows: [window("window 1"), window("fonts 2", kind: "fonts")]),
            scene("2", windows: [window("window 1")])
        ))

        XCTAssertEqual(host.sceneCountForTesting, 2)
        XCTAssertEqual(host.windowsForTesting.count, 3)
        XCTAssertEqual(host.windowsForTesting.compactMap { $0.element?.enclosing(type: .scene)?.id }, [
            .named("1"), .named("1"), .named("2"),
        ])
        XCTAssertTrue(host.windowsForTesting.compactMap(\.window).allSatisfy(NSApp.windows.contains))
    }

    /// A window keeps nothing in the application's preferences: the system's restoration keeps a restored window's
    /// frame, and every window opened and moved would otherwise leave a key there for good.
    @MainActor
    func testAWindowLeavesNothingInThePreferences() {
        let kept = { UserDefaults.standard.dictionaryRepresentation().keys.filter { $0.hasPrefix("NSWindow Frame") } }
        let before = Set(kept())
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        host.applyForTesting(tree(scene("1", windows: [window("window 1"), window("fonts 2", kind: "fonts")])))
        for controller in host.windowsForTesting {
            controller.window?.setFrame(NSRect(x: 40, y: 40, width: 320, height: 240), display: false)
        }
        host.finish()

        XCTAssertEqual(Set(kept()).subtracting(before), [])
    }

    @MainActor
    func testRemovingOneWindowClosesOnlyThatNativeWindow() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        host.applyForTesting(tree(
            scene("1", windows: [window("window 1"), window("fonts 2", kind: "fonts")]),
            scene("2", windows: [window("window 1")])
        ))
        let first = try XCTUnwrap(host.windowsForTesting.first?.window)
        let tool = try XCTUnwrap(host.windowsForTesting.dropFirst().first?.window)
        let closing = ClosingWatch()
        defer { closing.stop() }

        host.applyForTesting(tree(
            scene("1", windows: [window("window 1")]),
            scene("2", windows: [window("window 1")])
        ))

        XCTAssertEqual(host.windowsForTesting.count, 2)
        XCTAssertTrue(host.windowsForTesting.first?.window === first)
        XCTAssertEqual(closing.closed, [ObjectIdentifier(tool)])
    }

    /// A window the system restored comes back as its kind, in that very window, carrying what its scene keeps -
    /// whatever order the system restores them in; one of a kind no scene declares is not restored.
    @MainActor
    func testAWindowTheSystemRestoredComesBackInThatVeryWindow() async throws {
        AppKitSessionApp.register()
        let firstHost = testRuntime(resourceDirectory: nil, presentsWindows: false)
        firstHost.startForTesting()
        try await StandardEnvironment.application.openWindow(.appKitTestTool)
        firstHost.runtime.pump.turn()
        firstHost.keepSceneValue(HostActCall(
            act: .persistSceneValue, arguments: [.name("1"), .name("shade"), .string("dusk")], completion: nil))
        let keptWindows = firstHost.windowsForTesting.map(\.keptWindowForTesting)
        firstHost.finish()
        XCTAssertEqual(keptWindows.map(\.kind), [nil, "appkit.test.tool"])

        AppKitSessionApp.register()
        let restoredHost = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { restoredHost.finish() }
        let tool = try XCTUnwrap(restoredHost.acceptRestoredWindow(keptWindows[1]))
        let window = try XCTUnwrap(restoredHost.acceptRestoredWindow(keptWindows[0]))
        XCTAssertNil(restoredHost.acceptRestoredWindow(KeptWindow(identifier: "gone", kind: "appkit.test.gone")))
        restoredHost.startForTesting()

        let controllers = restoredHost.windowsForTesting
        XCTAssertEqual(controllers.count, 2)
        XCTAssertEqual(restoredHost.sceneCountForTesting, 1)
        XCTAssertTrue(controllers[0].window === tool)
        XCTAssertTrue(controllers[1].window === window)
        XCTAssertEqual(controllers.map(\.keptWindowForTesting.identifier),
            [keptWindows[1].identifier, keptWindows[0].identifier])
        XCTAssertEqual(controllers.map(\.keptWindowForTesting.kept),
            [["shade": .string("dusk")], ["shade": .string("dusk")]])
    }

    @MainActor
    func testARestoredWindowKeepsItsFrameWhenNoGeometryIsRequested() throws {
        AppKitSessionApp.register()
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        let keptWindow = KeptWindow(identifier: UUID().uuidString)
        let restored = try XCTUnwrap(host.acceptRestoredWindow(keptWindow))
        restored.setFrame(
            NSRect(x: 137, y: 211, width: 733, height: 577),
            display: false)
        restored.contentMinSize = NSSize(width: 320, height: 240)
        restored.contentMaxSize = NSSize(width: 1_200, height: 900)
        restored.standardWindowButton(.zoomButton)?.isEnabled = false
        restored.styleMask.remove(.miniaturizable)
        let standing = restored.frame

        host.startForTesting()

        XCTAssertTrue(host.windowsForTesting.first?.window === restored)
        XCTAssertEqual(restored.frame, standing)
        XCTAssertEqual(restored.contentMinSize, NSSize(width: 320, height: 240))
        XCTAssertEqual(restored.contentMaxSize, NSSize(width: 1_200, height: 900))
        XCTAssertFalse(restored.standardWindowButton(.zoomButton)?.isEnabled ?? true)
        XCTAssertFalse(restored.styleMask.contains(.miniaturizable))
        XCTAssertFalse(
            restored.delegate?.windowShouldZoom?(restored, toFrame: restored.frame) ?? true)
    }

    @MainActor
    func testWindowGeometryRequestsDoNotReplayUnchangedAxes() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var initial = window("window 1")
        initial.properties[WindowContract.width.token] = .number(640)
        initial.properties[WindowContract.height.token] = .number(480)
        host.applyForTesting(tree(scene("1", windows: [initial])))

        let native = try XCTUnwrap(host.windowsForTesting.first?.window)
        native.setContentSize(NSSize(width: 700, height: 550))
        native.setFrameOrigin(NSPoint(x: 137, y: 211))

        var width = HostPatch(id: .named("window 1"), type: .window)
        width.properties[WindowContract.width.token] = .number(820)
        host.applyForTesting(tree(scene("1", windows: [width])))

        var contentSize = native.contentRect(forFrameRect: native.frame).size
        XCTAssertEqual(contentSize.width, 820, accuracy: 0.001)
        XCTAssertEqual(contentSize.height, 550, accuracy: 0.001)
        XCTAssertEqual(native.frame.minX, 137, accuracy: 0.001)

        var relinquishedWidth = HostPatch(id: .named("window 1"), type: .window)
        relinquishedWidth.clearedProperties = [WindowContract.width.token]
        native.setContentSize(NSSize(width: 910, height: 610))
        host.applyForTesting(tree(scene("1", windows: [relinquishedWidth])))

        contentSize = native.contentRect(forFrameRect: native.frame).size
        XCTAssertEqual(contentSize.width, 910, accuracy: 0.001)
        XCTAssertEqual(contentSize.height, 610, accuracy: 0.001)

        let x = native.frame.minX
        let screen = try XCTUnwrap(native.screen ?? NSScreen.main)
        var y = HostPatch(id: .named("window 1"), type: .window)
        y.properties[.y] = .number(73)
        host.applyForTesting(tree(scene("1", windows: [y])))

        XCTAssertEqual(native.frame.minX, x, accuracy: 0.001)
        XCTAssertEqual(native.frame.maxY, screen.visibleFrame.maxY - 73, accuracy: 0.001)
    }

    @MainActor
    func testWindowMapsAndClearsItsCompleteNativePropertyGroup() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var authored = window("window 1")
        authored.properties.merge([
            WindowContract.title.token: .string("Workspace"),
            .x: .number(137),
            .y: .number(73),
            WindowContract.width.token: .number(640),
            WindowContract.height.token: .number(480),
            WindowContract.minimumWidth.token: .number(320),
            WindowContract.minimumHeight.token: .number(240),
            WindowContract.maximumWidth.token: .number(1_200),
            WindowContract.maximumHeight.token: .number(900),
            .isMaximizable: .bool(false),
            .isMinimizable: .bool(false),
        ]) { _, authored in authored }
        host.applyForTesting(tree(scene("1", windows: [authored])))

        let controller = try XCTUnwrap(host.windowsForTesting.first)
        let native = try XCTUnwrap(controller.window)
        let screen = try XCTUnwrap(native.screen ?? NSScreen.main)
        // The content area is what the title bar and toolbar leave; AppKit's
        // content view reaches under them by this much.
        let contentSize = native.contentLayoutRect.size
        let chrome = native.frame.height - native.contentLayoutRect.height

        XCTAssertEqual(native.title, "Workspace")
        XCTAssertGreaterThan(chrome, 0)
        XCTAssertEqual(contentSize.width, 640, accuracy: 0.001)
        XCTAssertEqual(contentSize.height, 480, accuracy: 0.001)
        XCTAssertEqual(native.frame.minX, 137, accuracy: 0.001)
        XCTAssertEqual(native.frame.maxY, screen.visibleFrame.maxY - 73, accuracy: 0.001)
        XCTAssertEqual(native.contentMinSize, NSSize(width: 320, height: 240 + chrome))
        XCTAssertEqual(native.contentMaxSize, NSSize(width: 1_200, height: 900 + chrome))
        XCTAssertTrue(native.collectionBehavior.contains(.fullScreenNone), "a bounded window takes no full screen")
        XCTAssertFalse(try XCTUnwrap(native.standardWindowButton(.zoomButton)).isEnabled)
        XCTAssertFalse(native.styleMask.contains(.miniaturizable))
        XCTAssertFalse(
            native.delegate?.windowShouldZoom?(native, toFrame: native.frame) ?? true)

        let standingFrame = native.frame
        var cleared = HostPatch(id: .named("window 1"), type: .window)
        cleared.clearedProperties = [
            WindowContract.title.token, .x, .y, WindowContract.width.token, WindowContract.height.token,
            WindowContract.minimumWidth.token, WindowContract.minimumHeight.token, WindowContract.maximumWidth.token,
            WindowContract.maximumHeight.token, .isMaximizable, .isMinimizable,
        ]
        host.applyForTesting(tree(scene("1", windows: [cleared])))

        XCTAssertEqual(native.title, host.runtime.core.applicationName, "named by the application")
        XCTAssertEqual(native.frame, standingFrame)
        XCTAssertEqual(native.contentMinSize, .zero)
        let unbounded = CGFloat(Float.greatestFiniteMagnitude)
        XCTAssertEqual(native.contentMaxSize, NSSize(width: unbounded, height: unbounded))
        XCTAssertFalse(native.collectionBehavior.contains(.fullScreenNone), "unbounded, it takes the full screen again")
        XCTAssertTrue(try XCTUnwrap(native.standardWindowButton(.zoomButton)).isEnabled)
        XCTAssertTrue(native.styleMask.contains(.miniaturizable))
        XCTAssertTrue(native.delegate?.windowShouldZoom?(native, toFrame: native.frame) ?? true)
    }

    @MainActor
    func testWindowMinimumWinsAContradictoryMaximum() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var authored = window("window 1")
        authored.properties[WindowContract.minimumWidth.token] = .number(640)
        authored.properties[WindowContract.maximumWidth.token] = .number(320)
        host.applyForTesting(tree(scene("1", windows: [authored])))

        let native = try XCTUnwrap(host.windowsForTesting.first?.window)
        XCTAssertEqual(native.contentMinSize.width, 640)
        XCTAssertEqual(native.contentMaxSize.width, 640)
    }

    @MainActor
    func testAWindowOfAKindMapsAndClearsItsCompleteNativeMetadataGroup() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false)
        defer { host.finish() }

        var tool = window("tool", kind: "notes.inspector", eventBase: 300)
        tool.properties[.windowValue] = .string("selection-7")
        tool.properties[.hidesWhenInactive] = .bool(true)
        tool.properties[.floatsOnTop] = .bool(true)
        host.applyForTesting(tree(
            scene("1", windows: [window("window 1"), tool]),
            scene("2", windows: [window("window 1")])
        ))

        let controller = try XCTUnwrap(host.windowsForTesting.dropFirst().first)
        let native = try XCTUnwrap(controller.window)

        XCTAssertEqual(controller.keptWindowForTesting.kind, "notes.inspector")
        XCTAssertEqual(controller.keptWindowForTesting.value, "selection-7")
        XCTAssertEqual(native.level, .floating)

        var cleared = HostPatch(id: .named("tool"), type: .window)
        cleared.clearedProperties = [.windowValue, .hidesWhenInactive, .floatsOnTop]
        host.applyForTesting(tree(
            scene("1", windows: [window("window 1"), cleared]),
            scene("2", windows: [window("window 1")])
        ))

        XCTAssertEqual(controller.keptWindowForTesting.kind, "notes.inspector")
        XCTAssertNil(controller.keptWindowForTesting.value)
        XCTAssertEqual(native.level, .normal)
    }

    /// A value a scene keeps is written in the record of every window of it - whichever the system brings back first
    /// opens the scene with it - and of a window it opens later; another scene's windows keep their own.
    @MainActor
    func testASceneValueIsKeptInEveryWindowOfItsScene() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        host.applyForTesting(tree(
            scene("1", windows: [window("window 1"), window("fonts 2", kind: "fonts")]),
            scene("2", windows: [window("window 1")])
        ))

        host.keepSceneValue(HostActCall(
            act: .persistSceneValue,
            arguments: [.name("1"), .name("shade"), .string("dusk")],
            completion: nil))
        host.applyForTesting(tree(
            scene("1", windows: [window("window 1"), window("fonts 2", kind: "fonts"), window("window 3")]),
            scene("2", windows: [window("window 1")])
        ))

        XCTAssertEqual(host.windowsForTesting.map(\.keptWindowForTesting.kept), [
            ["shade": .string("dusk")], ["shade": .string("dusk")], ["shade": .string("dusk")], [:],
        ])
    }

    /// A window the system restored of another scene's kind takes the place of the window launch opens: what the
    /// system kept is what stands, in the very window it restored.
    @MainActor
    func testARestoredWindowOfAnotherSceneTakesTheLaunchWindowsPlace() throws {
        AppKitKindsApp.register()
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        let restored = host.acceptRestoredWindow(
            KeptWindow(identifier: "restored-editor", kind: "appkit.test.editor"))
        host.startForTesting()

        let controller = try XCTUnwrap(host.windowsForTesting.first)
        XCTAssertEqual(host.windowsForTesting.count, 1)
        XCTAssertTrue(controller.window === restored)
        XCTAssertEqual(controller.element?.value(.windowKind)?.name, "appkit.test.editor")
        XCTAssertEqual(controller.keptWindowForTesting.kind, "appkit.test.editor")
    }

    /// *File ▸ New Window* and `openWindow()` each open one more window of the group with no name, in the scene
    /// standing; a window another scene declares opens that scene.
    @MainActor
    func testNewWindowAndOpenWindowEachOpenOneMore() async throws {
        AppKitKindsApp.register()
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        host.startForTesting()
        XCTAssertEqual(host.windowsForTesting.count, 1)

        host.openNewWindow()
        try await StandardEnvironment.application.openWindow()
        host.runtime.pump.turn()
        XCTAssertEqual(host.windowsForTesting.count, 3)
        XCTAssertEqual(host.sceneCountForTesting, 1)

        try await StandardEnvironment.application.openWindow(.appKitTestEditor)
        host.runtime.pump.turn()
        XCTAssertEqual(host.windowsForTesting.count, 4)
        XCTAssertEqual(host.sceneCountForTesting, 2)
        XCTAssertEqual(StandardEnvironment.application.scenes.count, 2)
    }

    /// The user closing a window closes that one alone - its scene stands while a window of it does - and closing
    /// the last ends the scene.
    @MainActor
    func testClosingANativeWindowEndsItsSceneWithTheLast() async throws {
        AppKitSessionApp.register()
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        host.startForTesting()
        try await StandardEnvironment.application.openWindow(.appKitTestTool)
        host.runtime.pump.turn()
        let tool = try XCTUnwrap(host.windowsForTesting.last?.window)

        host.windowsForTesting[0].windowWillClose(Notification(name: NSWindow.willCloseNotification))

        XCTAssertEqual(host.sceneCountForTesting, 1)
        XCTAssertTrue(host.windowsForTesting.map(\.window) == [tool])

        host.windowsForTesting[0].windowWillClose(Notification(name: NSWindow.willCloseNotification))

        XCTAssertEqual(host.sceneCountForTesting, 0)
        XCTAssertTrue(StandardEnvironment.application.scenes.isEmpty)
    }

    /// A window the user closes lets go of everything it rendered: the core's elements of it and the host's views.
    @MainActor
    func testAWindowTheUserClosesLeavesNothingAlive() throws {
        AppKitSessionApp.register()
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        host.startForTesting()
        host.runtime.pump.turn()
        let (nodes, views) = (Renderer.shared.liveNodes, AppKitElement.liveViewCount)

        // Each step in a pool of its own, drained as the run loop drains one an event.
        autoreleasepool {
            host.openNewWindow()
            host.runtime.pump.turn()
        }
        XCTAssertEqual(host.windowsForTesting.count, 2)
        XCTAssertGreaterThan(Renderer.shared.liveNodes, nodes, "the second window rendered")
        try autoreleasepool {
            // As its close button does.
            try XCTUnwrap(host.windowsForTesting[1].window).performClose(nil)
            host.runtime.pump.turn()
        }

        XCTAssertEqual(host.windowsForTesting.count, 1)
        XCTAssertEqual(Renderer.shared.liveNodes, nodes, "the core's elements of the window it closed")
        XCTAssertEqual(AppKitElement.liveViewCount, views, "the host's views of it")
    }

    /// A scene's session closing it closes every native window of it.
    @MainActor
    func testClosingASceneClosesEveryNativeWindowOfIt() async throws {
        AppKitSessionApp.register()
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        host.startForTesting()
        try await StandardEnvironment.application.openWindow(.appKitTestTool)
        host.runtime.pump.turn()
        let natives = host.windowsForTesting.compactMap(\.window)
        XCTAssertEqual(natives.count, 2)
        let closing = ClosingWatch()
        defer { closing.stop() }

        try await XCTUnwrap(StandardEnvironment.application.scenes.first).close()
        host.runtime.pump.turn()

        XCTAssertTrue(host.windowsForTesting.isEmpty)
        XCTAssertEqual(host.sceneCountForTesting, 0)
        XCTAssertEqual(Set(closing.closed), Set(natives.map(ObjectIdentifier.init)))
    }

    @MainActor
    func testApplicationPersistenceUsesNativeUserDefaults() throws {
        let suite = "StateUIAppKitTests.\(UUID().uuidString)"
        let preferences = try XCTUnwrap(UserDefaults(suiteName: suite))
        PersistentStore.shared.forgetAll()
        defer {
            preferences.removePersistentDomain(forName: suite)
            PersistentStore.shared.forgetAll()
        }
        let key = PersistentKey<String>("theme")
        preferences.set("dark", forKey: key.name)
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            preferences: preferences)

        host.readKeptFromPreferences()
        XCTAssertEqual(State(wrappedValue: "light", persistentKey: key).wrappedValue, "dark")

        host.savePersistent(HostActCall(
            act: .persistValue,
            arguments: [.name(key.name), .string("graphite")],
            completion: nil))
        XCTAssertEqual(preferences.string(forKey: key.name), "graphite")

        let number = PersistentKey<Int>("large")
        host.savePersistent(HostActCall(act: .persistValue, arguments: [.name(number.name), Int.max.persistentValue],
                                         completion: nil))
        XCTAssertEqual(preferences.string(forKey: number.name), String(Int.max))
        XCTAssertEqual(State(wrappedValue: 0, persistentKey: number).wrappedValue, Int.max)

        let broken = PersistentKey<Int>("invalid")
        preferences.set("1.75", forKey: broken.name)
        let diagnostics = WindowDiagnostics()
        let count = diagnostics.observing { State(wrappedValue: 7, persistentKey: broken) }
        XCTAssertEqual(count.wrappedValue, 7)
        XCTAssertEqual(preferences.string(forKey: broken.name), "1.75")
        XCTAssertEqual(diagnostics.complaints.map(\.code), [.unreadableState])
    }

    @MainActor
    func testDisplayClockMovesToAnotherWindowWhenItsSourceCloses() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        host.applyForTesting(tree(
            scene("1", windows: [window("window 1")]),
            scene("2", windows: [window("window 1")])
        ))
        let first = try XCTUnwrap(host.windowsForTesting[0].window)
        let second = try XCTUnwrap(host.windowsForTesting[1].window)

        XCTAssertTrue(host.frameClockWindowForTesting === first)
        host.windowsForTesting[0].windowWillClose(
            Notification(name: NSWindow.willCloseNotification))

        XCTAssertTrue(host.frameClockWindowForTesting === second)
    }

    /// The display's frames come from a window the screen shows (`SessionPhases.framesWindow`): a window hidden
    /// by its scene, or minimized, hands them to one shown.
    @MainActor
    func testDisplayClockFollowsAWindowTheScreenShows() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var hiding = window("window 1")
        hiding.properties[.hidesWhenInactive] = .bool(true)
        host.applyForTesting(tree(scene("1", windows: [hiding]), scene("2", windows: [window("window 1")])))
        let (first, second) = (host.windowsForTesting[0], host.windowsForTesting[1])
        XCTAssertTrue(host.frameClockWindowForTesting === first.window)

        for (controller, main) in [(first, false), (second, true)] {
            host.runtime.windowStateChanged(try XCTUnwrap(controller.element), inBackground: false, activated: main)
        }
        host.runtime.settlePhases()
        XCTAssertTrue(host.frameClockWindowForTesting === second.window, "the first hidden by its scene")

        host.runtime.windowStateChanged(try XCTUnwrap(first.element), inBackground: false, activated: true)
        host.runtime.windowStateChanged(try XCTUnwrap(second.element), inBackground: true, activated: false)
        host.runtime.settlePhases()
        XCTAssertTrue(host.frameClockWindowForTesting === first.window, "the second minimized")
    }

    /// A sheet, an alert or a file panel takes the keyboard from its window, not the user: the window stays the
    /// one the user works in, and the application stays active.
    @MainActor
    func testASheetTakingTheKeyboardLeavesItsWindowActive() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        host.applyForTesting(tree(scene("1", windows: [window("main")])))
        let controller = try XCTUnwrap(host.windowsForTesting.first)
        let window = controller.window

        controller.windowDidBecomeMain(Notification(name: NSWindow.didBecomeMainNotification, object: window))
        controller.windowDidBecomeKey(Notification(name: NSWindow.didBecomeKeyNotification, object: window))
        host.runtime.settlePhases()
        XCTAssertEqual(StandardEnvironment.application.phase, .active)

        controller.windowDidResignKey(Notification(name: NSWindow.didResignKeyNotification, object: window))
        host.runtime.settlePhases()

        XCTAssertEqual(StandardEnvironment.application.phase, .active, "the sheet over it took the key, not the user")
    }

    @MainActor
    private func tree(_ scenes: HostPatch...) -> HostPatch {
        var application = HostPatch(id: .named("application"), type: .application)
        application.children = .arranged(scenes)
        return application
    }

    @MainActor
    private func scene(
        _ id: String,
        windows: [HostPatch],
        eventBase: Int32? = nil
    ) -> HostPatch {
        var scene = HostPatch(id: .named(id), type: .scene)
        if let eventBase {
            scene.events = .replace([
                .activated: eventBase,
                .deactivated: eventBase + 1,
                .stopped: eventBase + 2,
                .windowClosed: eventBase + 3,
            ])
        }
        scene.children = .arranged(windows)
        return scene
    }

    @MainActor
    private func window(
        _ id: String,
        kind: String? = nil,
        eventBase: Int32? = nil
    ) -> HostPatch {
        var label = HostPatch(id: .named("label-\(id)"), type: .text)
        label.properties[.text] = .string(id)

        var page = HostPatch(id: .named("page-\(id)"), type: .page)
        page.children = .arranged([label])

        var window = HostPatch(id: .named(id), type: .window)
        window.properties[WindowContract.title.token] = .string(id)
        if let kind { window.properties[.windowKind] = .name(kind) }
        if let eventBase {
            window.events = .replace([
                .created: eventBase,
                .activated: eventBase + 1,
                .deactivated: eventBase + 2,
                .stopped: eventBase + 3,
                .destroying: eventBase + 5,
            ])
        }
        window.children = .arranged([page])
        return window
    }
}

/// The native windows that close while it watches, by identity, in order.
@MainActor
private final class ClosingWatch {
    private(set) var closed: [ObjectIdentifier] = []
    private var token: (any NSObjectProtocol)?

    init() {
        token = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification, object: nil, queue: nil
        ) { [weak self] note in
            guard let window = (note.object as? NSWindow).map(ObjectIdentifier.init) else { return }
            MainActor.assumeIsolated { self?.closed.append(window) }
        }
    }

    func stop() {
        token.map(NotificationCenter.default.removeObserver)
    }
}

private extension WindowKind where Value == Void {
    static let appKitTestTool = WindowKind("appkit.test.tool")
}

private struct AppKitSessionPage: View {
    let caption: String
    var body: some View { Text(caption) }
}

private struct AppKitSessionScene: Scene {
    var body: some Scene {
        WindowGroup { AppKitSessionPage(caption: "Main") }
        Window(.appKitTestTool) { AppKitSessionPage(caption: "Tool") }
    }
}

private struct AppKitSessionApp: Application {
    var body: some Scene { AppKitSessionScene() }
}

private extension WindowKind where Value == Void {
    static let appKitTestEditor = WindowKind("appkit.test.editor")
}

/// An application of two scenes: the one with a tool window, and the editors.
private struct AppKitKindsApp: Application {
    var body: some Scene {
        AppKitSessionScene()
        WindowGroup(.appKitTestEditor) { AppKitSessionPage(caption: "Editor") }
    }
}

#endif
