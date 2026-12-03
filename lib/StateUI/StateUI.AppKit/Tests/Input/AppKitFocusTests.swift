// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// The focus is the platform's, and a view that watches it hears every move -
/// an act's, the user's, the window's own.
@MainActor
final class AppKitFocusTests: XCTestCase {
    /// Pumps until `done` holds: a focus move is reported once it has settled,
    /// and the binding it writes renders on the next pump.
    @MainActor
    private func settle(_ host: AppKitRuntime, until done: () -> Bool) {
        for _ in 0..<150 {
            guard !done() else { break }
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
            host.runtime.pump.turn()
        }
    }

    /// A field bound with `isFocused` reports the focus whatever moved it: an
    /// act, and the window's first responder changed by hand.
    @MainActor
    func testAFieldReportsTheFocusWhateverMovesIt() throws {
        let host = AppKitRuntime.running { Watching() }
        defer { host.finish() }
        let buttons = host.nativeViews(AppKitButtonView.self)
        let field = try XCTUnwrap(host.nativeViews(NSTextField.self).first { $0.isEditable })
        let window = try XCTUnwrap(field.window)
        let shown = { host.nativeViews(AppKitTextView.self).last?.textForTesting.string }
        XCTAssertEqual(shown(), "idle")

        buttons[0].clickForTesting()
        settle(host) { shown() == "editing" }
        XCTAssertEqual(shown(), "editing", "an act's focus is reported")

        buttons[1].clickForTesting()
        settle(host) { shown() == "idle" }
        XCTAssertEqual(shown(), "idle")

        window.makeFirstResponder(field)
        settle(host) { shown() == "editing" }
        XCTAssertEqual(shown(), "editing", "so is the window's own")

        window.makeFirstResponder(nil)
        settle(host) { shown() == "idle" }
        XCTAssertEqual(shown(), "idle")
    }

    /// Tab moves the focus from a field to the next one down, and Shift-Tab back: the window's own key view loop,
    /// worked out from where its views stand - on a window's page and on a sheet alike.
    @MainActor
    func testTabMovesTheFocusToTheNextField() throws {
        for (place, host) in [
            ("a window's page", AppKitRuntime.running { TwoFields() }),
            ("a sheet", AppKitRuntime.running {
                Text("Under").sheet(isPresented: State(wrappedValue: true).projectedValue) { TwoFields() }
            }),
        ] {
            defer { host.finish() }
            let shown = {
                let window = host.windowsForTesting.first
                let content = (window?.modals.last?.window ?? window?.window)?.contentView
                return content.map { AppKitRuntime.views(NSTextField.self, in: $0) }?.filter(\.isEditable) ?? []
            }
            settle(host) { shown().count == 2 }
            let fields = shown()
                .sorted { $0.convert($0.bounds, to: nil).maxY > $1.convert($1.bounds, to: nil).maxY }
            let window = try XCTUnwrap(fields.first?.window, place)
            XCTAssertEqual(fields.count, 2, place)
            window.makeFirstResponder(fields[0])

            // What the Tab key does in a field: its editor asks the window for the next key view.
            (window.firstResponder as? NSTextView)?.insertTab(nil)
            XCTAssertTrue(Self.edits(fields[1], in: window), "Tab goes to the field below, on \(place)")

            (window.firstResponder as? NSTextView)?.insertBacktab(nil)
            XCTAssertTrue(Self.edits(fields[0], in: window), "Shift-Tab comes back, on \(place)")
        }
    }

    /// Whether `field` is being edited in `window`: the window's field editor works for it.
    @MainActor
    private static func edits(_ field: NSTextField, in window: NSWindow) -> Bool {
        (window.firstResponder as? NSText)?.delegate === field
    }
}

/// Two fields one under the other, as a sign-in has them.
private struct TwoFields: View {
    @State private var code = ""
    @State private var password = ""

    var body: some View {
        VStack {
            TextField($code).placeholder("Code")
            TextField($password).placeholder("Password").isPassword(true)
        }
    }
}

/// A field that says whether it has the focus, and two buttons that move it.
private struct Watching: View {
    @State private var name = ""
    @State private var editing = false
    @State private var field = Control<TextField>()

    var body: some View {
        VStack {
            TextField($name).control(field).isFocused(into: $editing)
            Button("Focus").onClicked(policy: .ignoreWhileRunning) { try await field.focus() }
            Button("Unfocus").onClicked(policy: .ignoreWhileRunning) { try await field.unfocus() }
            Text(editing ? "editing" : "idle")
        }
    }
}
#endif
