// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
import StateUI
import StateUITesting

@MainActor final class WindowKeyPressTests: XCTestCase {
    func testOneSaveShortcutFollowsThePanelWithFocus() async throws {
        let focused = State(wrappedValue: "")
        let blocked = State(wrappedValue: false)
        var saves: [String] = []
        let window = try await TestWindow {
            VStack {
                HStack { TextField("").accessibilityIdentifier("left") }
                    .onFocusWithinChanged { if $0 { focused.wrappedValue = "left" } }
                HStack { TextField("").accessibilityIdentifier("right") }
                    .onFocusWithinChanged { if $0 { focused.wrappedValue = "right" } }
                Button("Save") { saves.append(focused.wrappedValue) }
                    .isEnabled(!blocked.wrappedValue).keyboardShortcut("s")
            }
        }
        let save = KeyPress("s", modifiers: .primary)
        for side in ["left", "right"] {
            try await window.element(side).perform(.focus)
            try await window.perform(save)
        }
        blocked.wrappedValue = true
        try await window.flush()
        XCTAssertThrowsError(try window.send(save))
        XCTAssertEqual(saves, ["left", "right"])
        try await window.close()
    }

    /// A Save in each panel: the panel holding the keyboard saves, a context menu's entry nearer still only shows
    /// the key, a bare key is the field's, and a sheet over them takes the key for its own.
    func testASaveInEachPanelFollowsTheKeyboard() async throws {
        var saves: [String] = []
        let open = State(wrappedValue: false)
        let window = try await TestWindow(motionLaw: .none) {
            HStack {
                VStack {
                    TextField("").accessibilityIdentifier("left")
                    Button("Save") { saves.append("left") }.keyboardShortcut("s")
                    Button("One") { saves.append("one") }.keyboardShortcut("1", modifiers: [])
                }
                VStack {
                    TextField("").accessibilityIdentifier("right")
                        .contextMenu { Button("Save") { saves.append("menu") }.keyboardShortcut("s") }
                    Button("Save") { saves.append("right") }.keyboardShortcut("s")
                    Button("One") { saves.append("one") }.keyboardShortcut("1", modifiers: [])
                }
            }
            .sheet(isPresented: open.projectedValue) {
                VStack {
                    TextField("").accessibilityIdentifier("sheet")
                    Button("Save") { saves.append("sheet") }.keyboardShortcut("s")
                }
            }
        }
        let save = KeyPress("s", modifiers: .primary)
        for side in ["left", "right"] {
            try await window.element(side).perform(.focus)
            try await window.perform(save)
        }
        XCTAssertThrowsError(try window.send(KeyPress("1")), "the bare key is the field's")
        open.wrappedValue = true
        try await window.flush()
        try await window.element("sheet").perform(.focus)
        try await window.perform(save)
        XCTAssertEqual(saves, ["left", "right", "sheet"])
        try await window.close()
    }

    func testShortcutTypingAndSheet() async throws {
        var seen: [String] = []
        let open = State(wrappedValue: false)
        let window = try await TestWindow(motionLaw: .none) {
            VStack {
                TextField("").onKeyPressed([.escape]) { _ in seen.append("escape") }.accessibilityIdentifier("field")
                Button("Save") { seen.append("main") }.keyboardShortcut("s")
                Button("Type") { seen.append("letter") }.keyboardShortcut("x", modifiers: [])
                Button("Disabled") {}.keyboardShortcut("d").isEnabled(false)
            }
            .sheet(isPresented: open.projectedValue) {
                Button("Sheet") { seen.append("sheet") }.keyboardShortcut("s")
            }
        }
        try await window.element("field").perform(.focus)
        XCTAssertThrowsError(try window.send(KeyPress("x")))
        XCTAssertThrowsError(try window.send(KeyPress("d", modifiers: .primary)))
        try await window.perform(KeyPress(.escape))
        let save = KeyPress("s", modifiers: .primary)
        try await window.perform(save)
        open.wrappedValue = true
        try await window.flush()
        try await window.perform(save)
        XCTAssertEqual(seen, ["escape", "main", "sheet"])
        try await window.close()
    }

    func testAKeyOnAManualClockReportsTheHandlersFailureOnce() async throws {
        struct Refused: Error {}
        let window = try await TestWindow(clock: TestClock()) {
            Button("Fail") { throw Refused() }.keyboardShortcut("f")
        }
        try window.send(KeyPress("f", modifiers: .primary))
        do { try await window.flush(); XCTFail() }
        catch let failure as TestFailure { XCTAssertEqual(failure.code, .handlerFailed) }
        try await window.flush()
        try await window.close()
    }

    /// A popover closed offers none of its shortcuts, before it opened and after it went; open, it does.
    func testAClosedPopoverOffersNoShortcut() async throws {
        let open = State(wrappedValue: false)
        var saved = 0
        let window = try await TestWindow(motionLaw: .none) {
            Button("Options") { open.wrappedValue = true }
                .popover(isPresented: open.projectedValue) {
                    Button("Save") { saved += 1 }
                        .keyboardShortcut("s")
                }
        }
        let save = KeyPress("s", modifiers: .primary)

        XCTAssertThrowsError(try window.send(save),
                             "a closed popover took Save")
        try await window.flush()
        XCTAssertEqual(saved, 0)

        open.wrappedValue = true
        try await window.flush()
        try await window.perform(save)
        XCTAssertEqual(saved, 1)

        open.wrappedValue = false
        try await window.flush()
        XCTAssertThrowsError(try window.send(save),
                             "the dismissed popover still took Save")
        try await window.flush()
        XCTAssertEqual(saved, 1)

        try await window.close()
    }
}
