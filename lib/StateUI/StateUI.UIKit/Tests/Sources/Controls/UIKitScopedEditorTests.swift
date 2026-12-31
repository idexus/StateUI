// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit

/// An editor a split view's identity scope keeps, standing in one panel or the other.
@MainActor
final class UIKitScopedEditorTests: XCTestCase {
    /// An editor under a panel's words stands shown in the panel naming it - in a window, with room - and the same
    /// editor stands in the other panel once that one names it.
    func testAScopedEditorStandsShownInThePanelNamingIt() throws {
        let left = State(wrappedValue: true)
        let text = State(wrappedValue: "Select a word and move the editor.")
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                SplitView(.horizontal) {
                    VStack {
                        Text("Original")
                        if left.wrappedValue { TextEditor(text.projectedValue).id("draft") }
                    }
                    VStack {
                        Text("Review")
                        if !left.wrappedValue { TextEditor(text.projectedValue).id("draft") }
                    }
                }
                .identityScope(keeping: ["draft"])
                .height(180)
            }
        }
        defer { host.finish() }
        host.layOut()
        let editor = try XCTUnwrap(host.views(UIKitTextEditorView.self).first, "an editor stands")
        for side in [true, false, true] {
            left.wrappedValue = side
            let panel = side ? "Original" : "Review"
            @MainActor func standsInItsPanel() -> Bool {
                guard let caption = caption(panel, among: host.views(UIKitTextView.self)),
                      let holder = nearest(UIScrollView.self, holding: editor) else { return false }
                return caption.isDescendant(of: holder)
            }
            host.settle { standsInItsPanel() && editor.window != nil && editor.bounds.height > 0 }
            XCTAssertTrue(standsInItsPanel(), "in the panel named \(panel)")
            XCTAssertIdentical(host.views(UIKitTextEditorView.self).first, editor, "the same editor")
            XCTAssertNotNil(editor.window, "in a window")
            let shown = editor.convert(editor.bounds, to: nil)
            XCTAssertGreaterThan(shown.width, 0, "with room across, in the \(side ? "left" : "right") panel")
            XCTAssertGreaterThan(shown.height, 0, "with room down, in the \(side ? "left" : "right") panel")
            XCTAssertFalse(editor.isHidden || editor.alpha == 0, "shown")
            XCTAssertEqual(text.wrappedValue, editor.text, "holding its words")
        }
    }

    /// An editor its layout gives no height for a moment stays first responder once it has room again.
    func testAnEditorSqueezedToNothingForAMomentStaysFirstResponder() throws {
        let height = State(wrappedValue: 80.0)
        let text = State(wrappedValue: "AB")
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                Button("First") {}
                TextEditor(text.projectedValue).height(height.wrappedValue)
            }
        }
        defer { host.finish() }
        host.layOut()
        let editor = try XCTUnwrap(host.views(UIKitTextEditorView.self).first)
        host.settle { editor.window != nil && editor.bounds.height > 0 }
        XCTAssertTrue(editor.becomeFirstResponder())
        height.wrappedValue = 0
        host.settle { editor.bounds.height == 0 }
        height.wrappedValue = 80
        host.settle { editor.bounds.height > 0 }
        XCTAssertTrue(editor.isFirstResponder)
    }

    /// An input method's composition stays open through its own report, the state's patch and the editor's move into
    /// another split - its ancestors new: no selection told while the words stay marked - the state bound to it keeps
    /// the caret it had - and once committed the composed words stand once and the caret after them is told once, the
    /// editor still first responder. Committed as they stand, no words change and the caret is told all the same.
    func testACompositionUnderWaySurvivesItsReportAndTheEditorsMove() throws {
        for commit in ["漢", ""] { try composeMoveAndCommit(commit) }
    }

    private func composeMoveAndCommit(_ commit: String) throws {
        let left = State(wrappedValue: true)
        let text = State(wrappedValue: "AB")
        let range = State(wrappedValue: TextSelection())
        var texts: [String] = []
        var selections: [TextSelection] = []
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                if left.wrappedValue {
                    SplitView(.horizontal) {
                        VStack {
                            TextEditor(text.projectedValue).selection(range.projectedValue).id("draft")
                                .onTextChanged { texts.append($0) }.onSelectionChanged { selections.append($0) }
                        }
                        VStack { Text("Review") }
                    }
                    .height(180)
                } else {
                    SplitView(.vertical) {
                        VStack { Text("Original") }
                        VStack {
                            TextEditor(text.projectedValue).selection(range.projectedValue).id("draft")
                                .onTextChanged { texts.append($0) }.onSelectionChanged { selections.append($0) }
                        }
                    }
                    .height(180)
                }
            }
            .identityScope(keeping: ["draft"])
        }
        defer { host.finish() }
        host.layOut()
        let editor = try XCTUnwrap(host.views(UIKitTextEditorView.self).first, "an editor stands")
        host.settle { editor.window != nil && editor.bounds.height > 0 }
        XCTAssertTrue(editor.becomeFirstResponder())
        editor.selectedRange = NSRange(location: 1, length: 0)
        host.settle { !selections.isEmpty }
        XCTAssertEqual(range.wrappedValue, TextSelection(start: 1))
        texts.removeAll()
        selections.removeAll()
        editor.setMarkedText("か", selectedRange: NSRange(location: 1, length: 0))
        // Marked words set this way may tell no change; the change a toolkit tells while they stay marked is told here.
        editor.delegate?.textViewDidChange?(editor)
        host.settle { text.wrappedValue == "AかB" }
        XCTAssertNotNil(editor.markedTextRange, "the report's round trip leaves the composition open")
        XCTAssertEqual(selections, [], "no caret told inside marked words")
        XCTAssertEqual(range.wrappedValue, TextSelection(start: 1), "the state keeps the caret it had")
        for side in [false, true] {
            left.wrappedValue = side
            let destination = side ? "Review" : "Original"
            @MainActor func standsInItsSplit() -> Bool {
                guard let caption = caption(destination, among: host.views(UIKitTextView.self)),
                      let split = nearest(UIKitSplitView.self, holding: editor) else { return false }
                return caption.isDescendant(of: split)
            }
            host.settle { standsInItsSplit() && editor.window != nil && editor.bounds.height > 0 }
            XCTAssertTrue(standsInItsSplit(), "moved into the split showing \(destination)")
            XCTAssertIdentical(host.views(UIKitTextEditorView.self).first, editor, "the same editor")
            XCTAssertTrue(editor.isFirstResponder, "moved \(side ? "back" : "across")")
            XCTAssertEqual(editor.text, "AかB", "moved \(side ? "back" : "across")")
            XCTAssertNotNil(editor.markedTextRange, "moved \(side ? "back" : "across")")
            XCTAssertEqual(selections, [], "moved \(side ? "back" : "across")")
        }
        if commit.isEmpty { editor.unmarkText() } else { editor.insertText(commit) }
        let words = commit.isEmpty ? "AかB" : "A\(commit)B"
        host.settle { text.wrappedValue == words && range.wrappedValue == TextSelection(start: 2) }
        XCTAssertNil(editor.markedTextRange)
        XCTAssertEqual(editor.text, words)
        XCTAssertEqual(texts.last, words)
        XCTAssertEqual(selections, [TextSelection(start: 2)], "committed \(words): the caret after them, once")
        XCTAssertEqual(range.wrappedValue, TextSelection(start: 2))
        XCTAssertEqual(editor.selectedRange, NSRange(location: 2, length: 0))
        XCTAssertTrue(editor.isFirstResponder)
    }

    /// The caption reading `words` that stands in a window.
    private func caption(_ words: String, among captions: [UIKitTextView]) -> UIKitTextView? {
        captions.first { $0.text == words && $0.window != nil }
    }

    /// The nearest view of `type` holding `view`.
    private func nearest<Holder: UIView>(_ type: Holder.Type, holding view: UIView) -> Holder? {
        var next = view.superview
        while let candidate = next {
            if let holder = candidate as? Holder { return holder }
            next = candidate.superview
        }
        return nil
    }
}
