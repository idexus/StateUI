// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// Two windows showing one page: a handle is pinned where its field stands, its window included, and a window
/// that closes takes its own pins alone.
/// Design: docs/design/core/acts.md#a-handle-in-each-window
@MainActor
final class ControlWindowsTests: XCTestCase {
    /// A toolkit that finds each focus act's view as a host does, and answers that the view took the keyboard.
    private final class Performing: RuntimeToolkit {
        unowned let runtime: HostRuntime
        var reached: [MountedElement] = []

        init(_ runtime: HostRuntime) { self.runtime = runtime }

        func presentRendered(touchedChrome: Bool) {}
        func presentFrame(movedChrome: Bool) {}
        func open(link address: String) {}
        func turn(_ toggle: MountedElement) {}
        func focus(_ element: MountedElement) {}

        func perform(_ call: HostActCall) {
            guard call.act == .focus else { return }
            do {
                reached.append(try runtime.tree.element(for: call))
                runtime.core.reply(call, [.bool(true)])
            } catch {
                runtime.core.fail(call, error.reason, log: { _ in })
            }
        }
    }

    /// What an application keeps outside its views: the handle of each window's field, by the window.
    @MainActor
    private final class EditorActions {
        enum Failure: Error { case noEditor }

        private(set) var fields: [ObjectIdentifier: Control<TextField>] = [:]
        private(set) var windows: [WindowSession] = []

        func attach(_ field: Control<TextField>, to window: WindowSession) {
            if fields[ObjectIdentifier(window)] == nil { windows.append(window) }
            fields[ObjectIdentifier(window)] = field
        }

        func detach(_ field: Control<TextField>, from window: WindowSession) {
            guard fields[ObjectIdentifier(window)] === field else { return }
            fields.removeValue(forKey: ObjectIdentifier(window))
            windows.removeAll { $0 === window }
        }

        func focusEditor(in window: WindowSession) async throws -> Bool {
            guard let field = fields[ObjectIdentifier(window)] else { throw Failure.noEditor }
            return try await field.focus()
        }
    }

    /// A window's page: one field named as every window's is, wearing the window's own handle - or the one handle
    /// every window was handed.
    private struct WindowEditor: View {
        let actions: EditorActions
        let shared: Control<TextField>?
        @Environment(\.window) private var window
        @State private var draft = ""
        @State private var editor = Control<TextField>()

        var body: some View {
            VStack {
                TextField($draft)
                    .id("editor")
                    .control(shared ?? editor)
                    .onCreated { [editor, window] in actions.attach(editor, to: window) }
                    .onDestroying { [editor, window] in actions.detach(editor, from: window) }
            }
        }
    }

    private var time = 0.0

    /// Turns until nothing is left to run; a test that reads what an act's caller wrote waits until it is
    /// `answered` - the main actor runs the caller a moment later, on a busy machine after any count of turns.
    private func turn(_ runtime: HostRuntime, until answered: () -> Bool = { true }) async {
        for _ in 0..<6 {
            runtime.pump.turn()
            runtime.displayCycle.frame(now: time)
            time += 16
            await Task.yield()
        }
        for _ in 0..<20_000 {
            guard !answered() else { break }
            try? await Task.sleep(nanoseconds: 200_000)
        }
    }

    private func open(
        windows count: Int, sharing shared: Control<TextField>? = nil
    ) async -> (HostRuntime, Performing, EditorActions) {
        let actions = EditorActions()
        Renderer.shared.setApplication(OneWindowApplication { WindowEditor(actions: actions, shared: shared) })
        let runtime = HostRuntime.still()
        let toolkit = Performing(runtime)
        runtime.toolkit = toolkit
        for _ in 0..<count { runtime.connectWindow() }
        await turn(runtime)
        return (runtime, toolkit, actions)
    }

    /// What an act said once the runtime had turned: that the view took it, or what it threw.
    @MainActor
    private final class Said {
        var words = "unanswered"
    }

    private func answer(_ runtime: HostRuntime, to act: @escaping @MainActor () async throws -> Bool) async -> String {
        let said = Said()
        _ = Task.immediate { @MainActor in
            do {
                said.words = try await act() ? "took" : "declined"
            } catch {
                said.words = "\(error)"
            }
        }
        await turn(runtime) { said.words != "unanswered" }
        return said.words
    }

    /// Each window keeps a handle of its own, pinned where its own field stands - its window first - and an act
    /// through it reaches that window's field.
    func testEachWindowsHandleReachesItsOwnField() async throws {
        let (runtime, toolkit, actions) = await open(windows: 2)
        let windows = try XCTUnwrap(runtime.tree.root?.windows)
        XCTAssertEqual(windows.count, 2)
        XCTAssertEqual(actions.windows.count, 2, "each window's field reached the model as it was made")

        for (index, session) in actions.windows.enumerated() {
            let handle = try XCTUnwrap(actions.fields[ObjectIdentifier(session)])
            let place = try XCTUnwrap(handle.places.first)
            XCTAssertEqual(handle.places.count, 1)
            XCTAssertTrue(place.contains(windows[index].id), "the place says its window: \(place)")
            XCTAssertFalse(place.contains(windows[1 - index].id), "and no other: \(place)")

            let said = await answer(runtime) { try await actions.focusEditor(in: session) }
            XCTAssertEqual(said, "took")
            XCTAssertTrue(toolkit.reached.last?.enclosing(type: .window) === windows[index])
        }
        XCTAssertFalse(toolkit.reached[0] === toolkit.reached[1], "two fields, one in each window")
    }

    /// A window the user closes takes its field with it: the handle it kept is on no view, an act through it throws
    /// with nothing sent, and the other window's handle reaches its own field as before.
    func testAClosedWindowLeavesItsHandleOnNoView() async throws {
        for closing in [0, 1] {
            let (runtime, toolkit, actions) = await open(windows: 2)
            let sessions = actions.windows
            let windows = try XCTUnwrap(runtime.tree.root?.windows)
            let closed = try XCTUnwrap(actions.fields[ObjectIdentifier(sessions[closing])])
            let standing = try XCTUnwrap(windows[1 - closing].first(id: .named("editor")))

            runtime.userClosed(windows[closing])
            await turn(runtime)
            XCTAssertEqual(runtime.tree.root?.windows.count, 1)
            XCTAssertTrue(closed.places.isEmpty, "the window that closed took its pin: \(closed.places)")

            var said = await answer(runtime) { try await closed.focus() }
            XCTAssertEqual(said, "\(StateUIError.controlOnNoView)")
            XCTAssertTrue(toolkit.reached.isEmpty, "nothing was sent")

            XCTAssertEqual(actions.windows.count, 1, "the field that left took its entry, and only its own")
            said = await answer(runtime) { try await actions.focusEditor(in: sessions[closing]) }
            XCTAssertEqual(said, "\(EditorActions.Failure.noEditor)")
            said = await answer(runtime) { try await actions.focusEditor(in: sessions[1 - closing]) }
            XCTAssertEqual(said, "took", "closing window \(closing)")
            XCTAssertTrue(toolkit.reached.last === standing, "the field that stood all along")
        }
    }

    /// One handle worn by a field in each of two windows is on several views; the window that closes takes its own
    /// pin alone, so the handle answers for the field left standing, and a window opened again makes it several.
    func testAHandleInTwoWindowsAnswersForTheOneLeftOpen() async throws {
        for closing in [0, 1] {
            let shared = Control<TextField>()
            let (runtime, toolkit, _) = await open(windows: 2, sharing: shared)
            let windows = try XCTUnwrap(runtime.tree.root?.windows)
            XCTAssertEqual(shared.places.count, 2)
            var said = await answer(runtime) { try await shared.focus() }
            XCTAssertEqual(said, "\(StateUIError.controlOnSeveralViews)")
            XCTAssertTrue(toolkit.reached.isEmpty, "nothing was sent")

            runtime.userClosed(windows[closing])
            await turn(runtime)
            XCTAssertEqual(shared.places.count, 1, "closing window \(closing): \(shared.places)")
            said = await answer(runtime) { try await shared.focus() }
            XCTAssertEqual(said, "took", "closing window \(closing)")
            XCTAssertTrue(toolkit.reached.last?.enclosing(type: .window) === windows[1 - closing])

            runtime.connectWindow()
            await turn(runtime)
            said = await answer(runtime) { try await shared.focus() }
            XCTAssertEqual(said, "\(StateUIError.controlOnSeveralViews)")
        }
    }
}
