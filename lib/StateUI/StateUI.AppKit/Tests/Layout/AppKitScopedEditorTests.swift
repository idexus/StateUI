// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAppKit

@MainActor
final class AppKitScopedEditorTests: XCTestCase {
    func testAnEditorKeepsItsSelectionAndFirstResponderBetweenSplitPanes() throws {
        let left = State(wrappedValue: true)
        let text = State(wrappedValue: String(repeating: "A line of text\n", count: 100))
        let host = AppKitRuntime.running {
            SplitView(.horizontal) {
                SplitView(.vertical) {
                    if left.wrappedValue {
                        VStack { TextEditor(text.projectedValue).id("native-editor") }.id("opening")
                    }
                }
                SplitView(.vertical) {
                    if !left.wrappedValue {
                        VStack { TextEditor(text.projectedValue).id("native-editor") }.id("opening")
                    }
                }
            }
            .identityScope(keeping: ["opening"])
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let editor = try XCTUnwrap(host.viewForTesting(id: .named("native-editor")) as? AppKitTextEditorView)
        let window = try XCTUnwrap(editor.window)
        window.contentView?.layoutSubtreeIfNeeded()
        XCTAssertTrue(window.makeFirstResponder(editor.textView))
        let range = NSRange(location: 12, length: 5)
        editor.textView.setSelectedRange(range)
        for side in [false, true] {
            left.wrappedValue = side
            host.runtime.pump.turn()
            window.contentView?.layoutSubtreeIfNeeded()
            XCTAssertIdentical(host.viewForTesting(id: .named("native-editor")), editor)
            XCTAssertIdentical(window.firstResponder, editor.textView)
            XCTAssertEqual(editor.textView.selectedRange(), range)
        }
    }

    /// An editor its layout gives no height for a moment stays first responder once it has room again.
    func testAnEditorSqueezedToNothingForAMomentStaysFirstResponder() throws {
        let height = State(wrappedValue: 80.0)
        let text = State(wrappedValue: "AB")
        let host = AppKitRuntime.running {
            VStack {
                Button("First") {}
                TextEditor(text.projectedValue).height(height.wrappedValue).id("native-editor")
            }
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let editor = try XCTUnwrap(host.viewForTesting(id: .named("native-editor")) as? AppKitTextEditorView)
        let window = try XCTUnwrap(editor.window)
        window.contentView?.layoutSubtreeIfNeeded()
        XCTAssertTrue(window.makeFirstResponder(editor.textView))
        for room in [0.0, 80.0] {
            height.wrappedValue = room
            host.runtime.pump.turn()
            window.contentView?.layoutSubtreeIfNeeded()
        }
        XCTAssertIdentical(window.firstResponder, editor.textView)
    }

    /// An editor moved to a panel of another split - its whole column of ancestors new, as one arrangement turns
    /// into another - keeps the first responder it was.
    func testAnEditorMovedIntoAnotherSplitStaysFirstResponder() throws {
        let left = State(wrappedValue: true)
        let text = State(wrappedValue: "AB")
        let host = AppKitRuntime.running {
            VStack {
                Button("First") {}
                if left.wrappedValue {
                    SplitView(.horizontal) {
                        VStack { TextEditor(text.projectedValue).id("native-editor") }.id("opening")
                        VStack { Text("Beside") }
                    }
                } else {
                    SplitView(.vertical) {
                        VStack { Text("Above") }
                        VStack { TextEditor(text.projectedValue).id("native-editor") }.id("opening")
                    }
                }
            }
            .identityScope(keeping: ["opening"])
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let editor = try XCTUnwrap(host.viewForTesting(id: .named("native-editor")) as? AppKitTextEditorView)
        let window = try XCTUnwrap(editor.window)
        window.contentView?.layoutSubtreeIfNeeded()
        XCTAssertTrue(window.makeFirstResponder(editor.textView))
        for side in [false, true] {
            left.wrappedValue = side
            host.runtime.pump.turn()
            window.contentView?.layoutSubtreeIfNeeded()
            XCTAssertIdentical(host.viewForTesting(id: .named("native-editor")), editor)
            XCTAssertIdentical(window.firstResponder, editor.textView, "moved \(side ? "back" : "across")")
        }
    }

    /// An input method's composition stays open through its own report, the state's patch and the editor's move
    /// between panes: one text change for each, no selection told while the words stay marked - the state bound to it
    /// keeps the caret it had, and handed back writes nothing into them - and once committed the composed words stand
    /// once and the caret after them is told once, the editor still first responder. Committed as they stand, no
    /// words change and the caret is told all the same.
    func testACompositionUnderWaySurvivesItsReportAndTheEditorsMove() throws {
        for commit in ["漢", ""] {
            try composeMoveAndCommit(commit)
        }
    }

    private func composeMoveAndCommit(_ commit: String) throws {
        let left = State(wrappedValue: true)
        let text = State(wrappedValue: "AB")
        let range = State(wrappedValue: TextSelection())
        var texts: [String] = []
        var selections: [TextSelection] = []
        let host = AppKitRuntime.running {
            SplitView(.horizontal) {
                SplitView(.vertical) {
                    if left.wrappedValue {
                        VStack {
                            TextEditor(text.projectedValue).selection(range.projectedValue).id("native-editor")
                                .onTextChanged { texts.append($0) }.onSelectionChanged { selections.append($0) }
                        }.id("opening")
                    }
                }
                SplitView(.vertical) {
                    if !left.wrappedValue {
                        VStack {
                            TextEditor(text.projectedValue).selection(range.projectedValue).id("native-editor")
                                .onTextChanged { texts.append($0) }.onSelectionChanged { selections.append($0) }
                        }.id("opening")
                    }
                }
            }
            .identityScope(keeping: ["opening"])
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let editor = try XCTUnwrap(host.viewForTesting(id: .named("native-editor")) as? AppKitTextEditorView)
        let window = try XCTUnwrap(editor.window)
        window.contentView?.layoutSubtreeIfNeeded()
        XCTAssertTrue(window.makeFirstResponder(editor.textView))
        editor.textView.setSelectedRange(NSRange(location: 1, length: 0))
        host.runtime.pump.turn()
        XCTAssertEqual(range.wrappedValue, TextSelection(start: 1))
        texts.removeAll()
        selections.removeAll()
        editor.textView.setMarkedText("か", selectedRange: NSRange(location: 1, length: 0),
                                      replacementRange: NSRange(location: NSNotFound, length: 0))
        // Marked words set this way tell no change; the change a toolkit may tell while they stay marked is told here.
        editor.textView.didChangeText()
        host.runtime.pump.turn()
        XCTAssertTrue(editor.textView.hasMarkedText(), "the report's round trip leaves the composition open")
        XCTAssertEqual(editor.textView.string, "AかB")
        XCTAssertEqual(texts, ["AかB"])
        XCTAssertEqual(selections, [], "no caret told inside marked words")
        XCTAssertEqual(range.wrappedValue, TextSelection(start: 1), "the state keeps the caret it had")
        for side in [false, true] {
            let moved = side ? "back" : "across"
            left.wrappedValue = side
            host.runtime.pump.turn()
            window.contentView?.layoutSubtreeIfNeeded()
            XCTAssertIdentical(host.viewForTesting(id: .named("native-editor")), editor)
            XCTAssertIdentical(window.firstResponder, editor.textView)
            XCTAssertEqual(editor.textView.string, "AかB", "moved \(moved)")
            XCTAssertTrue(editor.textView.hasMarkedText(), "moved \(moved)")
            XCTAssertEqual(selections, [], "moved \(moved)")
        }
        if commit.isEmpty {
            editor.textView.unmarkText()
        } else {
            editor.textView.insertText(commit, replacementRange: NSRange(location: NSNotFound, length: 0))
        }
        host.runtime.pump.turn()
        let words = commit.isEmpty ? "AかB" : "A\(commit)B"
        XCTAssertFalse(editor.textView.hasMarkedText())
        XCTAssertEqual(editor.textView.string, words)
        XCTAssertEqual(text.wrappedValue, words)
        XCTAssertEqual(texts.last, words)
        XCTAssertEqual(selections, [TextSelection(start: 2)], "committed \(words): the caret after them, once")
        XCTAssertEqual(range.wrappedValue, TextSelection(start: 2))
        XCTAssertEqual(editor.textView.selectedRange(), NSRange(location: 2, length: 0))
        XCTAssertIdentical(window.firstResponder, editor.textView)
    }
}
#endif
