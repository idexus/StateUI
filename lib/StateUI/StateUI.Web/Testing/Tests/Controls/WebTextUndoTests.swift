// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIWeb
import XCTest

/// An undo takes back what the user typed, never words the program wrote: the browser's steps of typing go with the
/// words they stood on, a field's and an editor's alike, and another field's stay. The browser holds the undo, so
/// the suite runs it in one (the stateui tool's `WebSuite.inBrowser`); an undo is the Edit menu's road,
/// `document.execCommand`.
@MainActor
final class WebTextUndoTests: XCTestCase {
    /// The field `e` is, or holds.
    private static let input = "(e.matches('input, textarea') ? e : e.querySelector('input, textarea'))"

    override func setUp() async throws {
        WebTestLoop.started
        WebRuntime.shared?.finish()
    }

    func testAWriteLeavesAFieldNothingOfTheTypingBeforeIt() throws {
        try writeAfterTyping { TextField($0) }
    }

    func testAWriteLeavesAnEditorNothingOfTheTypingBeforeIt() throws {
        try writeAfterTyping { TextEditor($0) }
    }

    /// Words emptied, then typed, then written by the program: the undo reaches neither step.
    private func writeAfterTyping<Field: View>(_ field: @escaping (Binding<String>) -> Field) throws {
        let words = State(wrappedValue: "Ada")
        let host = WebRuntime.running { field(words.projectedValue) }
        defer { host.finish() }
        host.step()
        let node = try XCTUnwrap(host.views(WebTextInputView.self).first).node
        XCTAssertTrue(try edit("delete", node, selectingAll: true, host))
        XCTAssertEqual(words.wrappedValue, "")
        try type("Grace", into: node, host)
        XCTAssertEqual(words.wrappedValue, "Grace")

        words.wrappedValue = "Linus"
        for _ in 0..<3 { host.step() }
        XCTAssertFalse(try canUndo(), "the typing's steps went with the words they stood on")
        _ = try edit("undo", node, host)
        _ = try edit("undo", node, host)
        XCTAssertEqual(try held(node), "Linus", "no step of the typing before the write replayed on its words")
        XCTAssertEqual(words.wrappedValue, "Linus")
    }

    /// A write to one field leaves another's typing to undo, whichever was typed last.
    func testAWriteKeepsAnotherFieldsTyping() throws {
        for writtenTypedLast in [false, true] {
            let written = State(wrappedValue: "Ada"), other = State(wrappedValue: "Bob")
            let host = WebRuntime.running {
                VStack {
                    TextField(written.projectedValue)
                    TextField(other.projectedValue)
                }
            }
            host.step()
            let fields = host.views(WebTextInputView.self).map(\.node)
            XCTAssertEqual(fields.count, 2)
            let order = writtenTypedLast ? [(fields[1], "Tom"), (fields[0], "Grace")] : [(fields[0], "Grace"), (fields[1], "Tom")]
            for (node, words) in order { try type(words, into: node, selectingAll: true, host) }
            XCTAssertEqual([written.wrappedValue, other.wrappedValue], ["Grace", "Tom"])

            written.wrappedValue = "Linus"
            for _ in 0..<3 { host.step() }
            _ = try edit("undo", fields[1], host)
            XCTAssertEqual(other.wrappedValue, "Bob", "the other field's typing taken back - typed last: \(writtenTypedLast)")
            _ = try edit("undo", fields[1], host)
            XCTAssertEqual(try held(fields[0]), "Linus", "nothing of the written field's typing - typed last: \(writtenTypedLast)")
            XCTAssertEqual(written.wrappedValue, "Linus")
            host.finish()
        }
    }

    /// Typing taken back, then words written: the redo has nothing to bring back.
    func testAWriteAfterAnUndoLeavesNothingToRedo() throws {
        let words = State(wrappedValue: "Ada")
        let host = WebRuntime.running { TextField(words.projectedValue) }
        defer { host.finish() }
        host.step()
        let node = try XCTUnwrap(host.views(WebTextInputView.self).first).node
        try type("Grace", into: node, selectingAll: true, host)
        XCTAssertTrue(try edit("undo", node, host))
        XCTAssertEqual(words.wrappedValue, "Ada")

        words.wrappedValue = "Linus"
        for _ in 0..<3 { host.step() }
        XCTAssertFalse(try canRedo(), "the undone typing's step went with the words")
        _ = try edit("redo", node, host)
        XCTAssertEqual(try held(node), "Linus")
        XCTAssertEqual(words.wrappedValue, "Linus")
    }

    /// The field holding the keyboard keeps it as its steps go: no focus moves, none is told.
    func testAWriteToTheFocusedFieldKeepsItsFocus() throws {
        let words = State(wrappedValue: "Ada"), focused = State(wrappedValue: false)
        var told: [Bool] = []
        let host = WebRuntime.running {
            VStack { TextField(words.projectedValue).isFocused(into: focused.projectedValue) }
                .onFocusWithinChanged { told.append($0) }
        }
        defer { host.finish() }
        host.step()
        let node = try XCTUnwrap(host.views(WebTextInputView.self).first).node
        try type("Grace", into: node, selectingAll: true, host)
        XCTAssertTrue(focused.wrappedValue)
        let heard = told

        words.wrappedValue = "Linus"
        try WebBrowser.run("window.stateuiFocusMoves = 0; \(Self.input).addEventListener('blur', () => stateuiFocusMoves++)", on: node)
        host.step()
        for _ in 0..<3 { host.step() }
        XCTAssertFalse(try canUndo(), "the steps went")
        XCTAssertTrue(try WebBrowser.truth("document.activeElement === \(Self.input)", on: node), "the keyboard kept")
        XCTAssertEqual(try WebBrowser.evaluate("String(window.stateuiFocusMoves)", on: node), "0", "no blur")
        XCTAssertTrue(focused.wrappedValue)
        XCTAssertEqual(told, heard, "no focus change told")
    }

    /// The tree's words the same as the user's - its echo of their typing - leave the typing to undo.
    func testTheUsersOwnWordsEchoedKeepTheirSteps() throws {
        let words = State(wrappedValue: "Ada")
        let host = WebRuntime.running { TextField(words.projectedValue) }
        defer { host.finish() }
        host.step()
        let node = try XCTUnwrap(host.views(WebTextInputView.self).first).node
        try type("Grace", into: node, selectingAll: true, host)
        XCTAssertEqual(words.wrappedValue, "Grace")
        for _ in 0..<3 { host.step() }

        XCTAssertTrue(try edit("undo", node, host))
        XCTAssertEqual(try held(node), "Ada", "the typing taken back")
        XCTAssertEqual(words.wrappedValue, "Ada")
    }

    /// Typing cut to the field's bound stands on words it was not taken on: nothing is left to undo.
    func testTypingCutToItsBoundLeavesNothingToUndo() throws {
        let words = State(wrappedValue: "")
        let host = WebRuntime.running { TextField(words.projectedValue).maximumLength(3) }
        defer { host.finish() }
        host.step()
        let node = try XCTUnwrap(host.views(WebTextInputView.self).first).node
        try type("Grace", into: node, host)
        XCTAssertEqual(try held(node), "Gra")

        XCTAssertFalse(try canUndo(), "the cut typing's step went")
        _ = try edit("undo", node, host)
        XCTAssertEqual(try held(node), "Gra")
        XCTAssertEqual(words.wrappedValue, "Gra")
    }

    /// Typing held in the field's case is words written over the typed ones: the browser's step stood on the words
    /// replaced, so nothing is left to undo - an undo replaying an earlier step on them would change them.
    func testTypingHeldInItsCaseLeavesNothingToUndo() throws {
        let words = State(wrappedValue: "")
        let host = WebRuntime.running { TextField(words.projectedValue).textCase(.uppercase) }
        defer { host.finish() }
        host.step()
        let node = try XCTUnwrap(host.views(WebTextInputView.self).first).node
        try type("ada ", into: node, host)
        try type("gra", into: node, host)
        XCTAssertEqual(try held(node), "ADA GRA")

        XCTAssertFalse(try canUndo(), "the typing's steps went with the words")
        _ = try edit("undo", node, host)
        _ = try edit("undo", node, host)
        XCTAssertEqual(try held(node), "ADA GRA")
        XCTAssertEqual(words.wrappedValue, "ADA GRA")
    }

    /// A stepper's words written as it steps leave none of what was typed into it to undo.
    func testAStepperStepLeavesNothingOfTheTypingBeforeIt() throws {
        let value = State(wrappedValue: 5.0)
        let host = WebRuntime.running { Stepper(value.projectedValue) }
        defer { host.finish() }
        host.step()
        let stepper = try XCTUnwrap(host.views(WebStepperView.self).first).node
        try type("12", into: stepper, selectingAll: true, host)
        try WebBrowser.run("\(Self.input).dispatchEvent(new Event('change'))", on: stepper)
        for _ in 0..<3 { host.step() }
        XCTAssertEqual(value.wrappedValue, 12)

        try WebBrowser.run("e.querySelector('button[aria-label]:last-of-type').click()", on: stepper)
        for _ in 0..<3 { host.step() }
        XCTAssertEqual(try held(stepper), "13")
        XCTAssertFalse(try canUndo(), "the typing's step went with the words")
        _ = try edit("undo", stepper, host)
        XCTAssertEqual(try held(stepper), "13")
    }

    // MARK: - The browser

    /// `words` typed into the field of `node`, as the keyboard leaves them: after what it holds, or over it all.
    private func type(_ words: String, into node: Int32, selectingAll: Bool = false, _ host: WebRuntime) throws {
        try WebBrowser.run("\(Self.input).focus()" + (selectingAll ? "; \(Self.input).select()" : ""), on: node)
        WebBrowser.ask([("insertText", .words(words))])
        for _ in 0..<3 { host.step() }
    }

    /// The Edit menu's `command` on the field of `node`, as the host's Edit road runs it; whether it acted.
    private func edit(_ command: String, _ node: Int32, selectingAll: Bool = false, _ host: WebRuntime) throws -> Bool {
        let select = selectingAll ? "\(Self.input).select(), " : ""
        let took = try WebBrowser.truth("(\(Self.input).focus(), \(select)document.execCommand('\(command)'))", on: node)
        for _ in 0..<3 { host.step() }
        return took
    }

    private func held(_ node: Int32) throws -> String? {
        try WebBrowser.evaluate("\(Self.input).value", on: node)
    }

    private func canUndo() throws -> Bool { try WebBrowser.truth("document.queryCommandEnabled('undo')", on: 0) }

    private func canRedo() throws -> Bool { try WebBrowser.truth("document.queryCommandEnabled('redo')", on: 0) }
}
