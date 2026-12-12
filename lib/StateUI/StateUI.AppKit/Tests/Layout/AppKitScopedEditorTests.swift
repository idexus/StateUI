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
}
#endif
