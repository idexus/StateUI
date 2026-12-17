// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// Undo in a field and an editor takes back what the user typed and nothing the application wrote. An undo reaching
/// the text's state is walked out of process: a test's window is never key, and the text view tells no change there.
/// Design: docs/design/platforms/appkit/registrations.md#an-editors-undo
@MainActor
final class AppKitTextUndoTests: XCTestCase {
    /// Two editors and a field over their states, in a shown window.
    @MainActor
    private struct Page {
        let host: AppKitRuntime
        let first = State(wrappedValue: "abcdef")
        let second = State(wrappedValue: "uvw")
        let field = State(wrappedValue: "field")

        init(bound: Int = 100, textCase: TextCase? = nil) {
            let (first, second, field) = (first, second, field)
            Renderer.shared.setApplication(OneWindowApplication(page: {
                VStack {
                    TextEditor(first.projectedValue).id("first")
                    if let textCase {
                        TextEditor(second.projectedValue).maximumLength(bound).textCase(textCase).id("second")
                    } else {
                        TextEditor(second.projectedValue).maximumLength(bound).id("second")
                    }
                    TextField(field.projectedValue).id("field")
                }
            }))
            host = testRuntime(resourceDirectory: nil, presentsWindows: true)
            host.startForTesting()
            settle()
        }

        func settle() { for _ in 0..<3 { host.runtime.pump.turn() } }

        func editor(_ id: String) -> NSTextView {
            (host.viewForTesting(id: .named(id)) as! AppKitTextEditorView).textView
        }

        /// The field's editor while it holds the keyboard.
        func fieldEditor() -> NSTextView {
            let field = (host.viewForTesting(id: .named("field")) as! AppKitTextFieldView).textField
            _ = field.window?.makeFirstResponder(field)
            return field.currentEditor() as! NSTextView
        }

        /// Types `words` at the end, as the keyboard does, a step of its own.
        func type(_ words: String, into editor: NSTextView) {
            // A field's editor holds the keyboard for its field already; made the responder itself, it ends the editing.
            if editor.window?.firstResponder !== editor { _ = editor.window?.makeFirstResponder(editor) }
            editor.setSelectedRange(NSRange(location: (editor.string as NSString).length, length: 0))
            editor.insertText(words, replacementRange: editor.selectedRange())
            // The event ends, and with it the undo group its typing opened.
            RunLoop.current.run(until: Date())
            settle()
        }

        /// The window's undo, which its fields and editors share.
        var undo: UndoManager { editor("first").window!.undoManager! }
    }

    func testTypingInAnEditorIsUndone() {
        let page = Page()
        defer { page.host.finish() }
        let editor = page.editor("first")
        page.type("g", into: editor)
        XCTAssertEqual(page.first.wrappedValue, "abcdefg")
        XCTAssertTrue(page.undo.canUndo, "typing leaves a step")
        page.undo.undo()
        XCTAssertEqual(editor.string, "abcdef")
    }

    func testAWriteLeavesTheEditorNothingToUndo() {
        let page = Page()
        defer { page.host.finish() }
        let editor = page.editor("first")
        page.type("g", into: editor)
        page.first.wrappedValue = "PROGRAM"
        page.settle()
        XCTAssertEqual(editor.string, "PROGRAM")
        XCTAssertFalse(page.undo.canUndo, "the user's step went with the words it was taken on")
        page.undo.undo()
        XCTAssertEqual(editor.string, "PROGRAM")
        XCTAssertEqual(page.first.wrappedValue, "PROGRAM")
    }

    func testTypingAfterAWriteIsUndoneToTheWrite() {
        let page = Page()
        defer { page.host.finish() }
        let editor = page.editor("first")
        page.type("g", into: editor)
        page.first.wrappedValue = "PROGRAM"
        page.settle()
        page.type("!", into: editor)
        page.undo.undo()
        XCTAssertEqual(editor.string, "PROGRAM")
        XCTAssertFalse(page.undo.canUndo, "nothing before the write")
    }

    func testTheEchoOfTypingKeepsItsSteps() {
        let page = Page()
        defer { page.host.finish() }
        let editor = page.editor("first")
        page.type("g", into: editor)
        page.type("h", into: editor)
        XCTAssertEqual(page.first.wrappedValue, "abcdefgh", "the state took the typing back")
        // Typing on is one step, as the Mac takes it; an echo clearing steps would leave the last letter's alone.
        page.undo.undo()
        XCTAssertEqual(editor.string, "abcdef")
    }

    func testAWriteToOneEditorKeepsTheOthersSteps() {
        let page = Page()
        defer { page.host.finish() }
        let first = page.editor("first"), second = page.editor("second")
        page.type("x", into: second)
        page.type("g", into: first)
        page.first.wrappedValue = "PROGRAM"
        page.settle()
        XCTAssertTrue(page.undo.canUndo, "the other editor's step stays")
        page.undo.undo()
        XCTAssertEqual(second.string, "uvw")
        XCTAssertEqual(first.string, "PROGRAM")
    }

    /// Typing the editor cuts to its bound leaves an undo nothing to take back - the step AppKit takes for it, after
    /// the editor hears it, changes nothing.
    func testTypingCutToItsBoundLeavesNothingToUndo() {
        let page = Page(bound: 4)
        defer { page.host.finish() }
        let second = page.editor("second")
        page.type("x", into: second)
        page.type("y", into: second)
        let kept = page.second.wrappedValue
        XCTAssertEqual(second.string, kept, "cut to its bound")
        page.undo.undo()
        XCTAssertEqual(second.string, kept)
        page.undo.undo()
        XCTAssertEqual(second.string, kept)
    }

    func testTypingACaseChangesIsUndone() {
        let page = Page(textCase: .uppercase)
        defer { page.host.finish() }
        let second = page.editor("second")
        page.type("x", into: second)
        XCTAssertEqual(page.second.wrappedValue, "UVWX")
        XCTAssertTrue(page.undo.canUndo, "a case changed keeps the step's places")
        page.undo.undo()
        XCTAssertEqual(second.string, "UVW")
    }

    func testAWriteLeavesTheFieldNothingToUndo() {
        let page = Page()
        defer { page.host.finish() }
        let editor = page.fieldEditor()
        // A field's editor keeps an undo of its own, not the window's.
        let undo = editor.undoManager!
        page.type("!", into: editor)
        XCTAssertEqual(page.field.wrappedValue, "field!")
        XCTAssertTrue(undo.canUndo, "typing in a field leaves a step")
        page.field.wrappedValue = "PROGRAM"
        page.settle()
        XCTAssertFalse(undo.canUndo, "its step went with the words it was taken on")
    }
}
#endif
