// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// Undo in a field and an editor takes back what the user typed and nothing the application wrote, each its own. An
/// undo reaching the text's state is walked out of process: in a test the text view tells no undo's change.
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

        /// Types `words` at `place`, else at the end, as the keyboard does, a step of its own.
        func type(_ words: String, into editor: NSTextView, at place: Int? = nil) {
            // A field's editor holds the keyboard for its field already; made the responder itself, it ends the editing.
            if editor.window?.firstResponder !== editor { _ = editor.window?.makeFirstResponder(editor) }
            editor.setSelectedRange(NSRange(location: place ?? (editor.string as NSString).length, length: 0))
            editor.insertText(words, replacementRange: editor.selectedRange())
            // The event ends, and with it the undo group its typing opened.
            RunLoop.current.run(until: Date())
            settle()
        }

        /// The first editor's undo, which ⌘Z reaches while the editor holds the keyboard; an empty one where it keeps
        /// none.
        var undo: UndoManager { Self.undo(of: editor("first")) }

        static func undo(of editor: NSTextView) -> UndoManager { editor.undoManager ?? UndoManager() }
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

    /// A write after an undo leaves nothing to redo: the step undone was taken on words the program replaced.
    func testAWriteAfterAnUndoLeavesNothingToRedo() {
        let page = Page()
        defer { page.host.finish() }
        let editor = page.editor("first")
        page.type("g", into: editor)
        page.undo.undo()
        XCTAssertTrue(page.undo.canRedo)
        page.first.wrappedValue = "PROGRAM"
        page.settle()
        XCTAssertFalse(page.undo.canRedo, "nothing to redo over the program's words")
        page.undo.redo()
        XCTAssertEqual(editor.string, "PROGRAM")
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

    /// Undo with the keyboard in one editor takes back that editor's typing alone: it never reaches words another
    /// editor took, whose state would not hear it.
    func testUndoInOneEditorLeavesAnothersTyping() {
        let page = Page()
        defer { page.host.finish() }
        let first = page.editor("first"), second = page.editor("second")
        page.type("g", into: first)
        _ = second.window?.makeFirstResponder(second)
        let undo = second.undoManager
        XCTAssertFalse(undo?.canUndo ?? false, "nothing typed in the second")
        undo?.undo()
        XCTAssertEqual(first.string, "abcdefg", "the first's typing stands")
        XCTAssertEqual(page.first.wrappedValue, "abcdefg")
    }

    func testAWriteToOneEditorKeepsTheOthersSteps() {
        let page = Page()
        defer { page.host.finish() }
        let first = page.editor("first"), second = page.editor("second")
        page.type("x", into: second)
        page.type("g", into: first)
        page.first.wrappedValue = "PROGRAM"
        page.settle()
        XCTAssertFalse(page.undo.canUndo, "the first's step went with its words")
        let other = second.undoManager
        XCTAssertTrue(other?.canUndo ?? false, "the second's step stays")
        other?.undo()
        XCTAssertEqual(second.string, "uvw")
        XCTAssertEqual(first.string, "PROGRAM")
    }

    /// Typing the editor cuts to its bound leaves an undo nothing to take back - the step AppKit takes for it, after
    /// the editor hears it, changes nothing.
    func testTypingCutToItsBoundLeavesNothingToUndo() {
        let page = Page(bound: 4)
        defer { page.host.finish() }
        let second = page.editor("second")
        let undo = Page.undo(of: second)
        page.type("x", into: second)
        page.type("y", into: second)
        let kept = page.second.wrappedValue
        XCTAssertEqual(second.string, kept, "cut to its bound")
        undo.undo()
        XCTAssertEqual(second.string, kept)
        undo.undo()
        XCTAssertEqual(second.string, kept)
    }

    /// Typing at the start of a full editor, cut to its bound, leaves an undo nothing to take back either.
    func testTypingAtTheStartCutToItsBoundLeavesNothingToUndo() {
        let page = Page(bound: 3)
        defer { page.host.finish() }
        let second = page.editor("second")
        let undo = Page.undo(of: second)
        page.type("a", into: second, at: 0)
        let kept = page.second.wrappedValue
        XCTAssertEqual(second.string, kept, "cut to its bound")
        undo.undo()
        XCTAssertEqual(second.string, kept)
    }

    func testTypingACaseChangesIsUndone() {
        let page = Page(textCase: .uppercase)
        defer { page.host.finish() }
        let second = page.editor("second")
        let undo = Page.undo(of: second)
        page.type("x", into: second)
        XCTAssertEqual(page.second.wrappedValue, "UVWX")
        XCTAssertTrue(undo.canUndo, "a case changed keeps the step's places")
        undo.undo()
        XCTAssertEqual(second.string, "UVW")
    }

    /// An editor that leaves takes its steps with it - its own undo - and its view goes.
    func testAnEditorThatLeavesTakesItsStepsWithIt() throws {
        let shows = State(wrappedValue: true)
        let text = State(wrappedValue: "abc")
        // AppKit autoreleases what it hands back: each pool drained here, as the leave tests count.
        let runtime = autoreleasepool {
            AppKitRuntime.running {
                VStack {
                    if shows.wrappedValue { TextEditor(text.projectedValue).id("leaving") }
                    TextEditor("stays").id("stays")
                }
            }
        }
        defer { runtime.finish() }
        weak var undo: UndoManager?
        try autoreleasepool {
            let editor = try XCTUnwrap(runtime.viewForTesting(id: .named("leaving")) as? AppKitTextEditorView).textView
            _ = editor.window?.makeFirstResponder(editor)
            editor.setSelectedRange(NSRange(location: 3, length: 0))
            editor.insertText("d", replacementRange: editor.selectedRange())
            RunLoop.current.run(until: Date())
            runtime.runtime.pump.turn()
            undo = editor.undoManager
            XCTAssertTrue(undo?.canUndo ?? false)
        }
        let before = AppKitElement.liveViewCount
        autoreleasepool {
            shows.wrappedValue = false
            runtime.runtime.pump.turn()
        }
        XCTAssertNil(undo, "its steps left with it")
        XCTAssertEqual(AppKitElement.liveViewCount, before - 1, "the editor's view outlived its element")
    }

    /// An editor carried to another place in its window keeps what the user can undo there.
    func testAnEditorCarriedKeepsItsSteps() throws {
        let left = State(wrappedValue: true)
        let text = State(wrappedValue: "abc")
        let host = AppKitRuntime.running {
            SplitView(.horizontal) {
                SplitView(.vertical) {
                    if left.wrappedValue { VStack { TextEditor(text.projectedValue).id("carried") }.id("opening") }
                }
                SplitView(.vertical) {
                    if !left.wrappedValue { VStack { TextEditor(text.projectedValue).id("carried") }.id("opening") }
                }
            }
            .identityScope(keeping: ["opening"])
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let editor = try XCTUnwrap(host.viewForTesting(id: .named("carried")) as? AppKitTextEditorView).textView
        _ = editor.window?.makeFirstResponder(editor)
        editor.setSelectedRange(NSRange(location: 3, length: 0))
        editor.insertText("d", replacementRange: editor.selectedRange())
        RunLoop.current.run(until: Date())
        host.runtime.pump.turn()
        left.wrappedValue = false
        host.runtime.pump.turn()
        XCTAssertIdentical((host.viewForTesting(id: .named("carried")) as? AppKitTextEditorView)?.textView, editor)
        let undo = try XCTUnwrap(editor.undoManager)
        XCTAssertTrue(undo.canUndo, "its step came with it")
        undo.undo()
        XCTAssertEqual(editor.string, "abc")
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
