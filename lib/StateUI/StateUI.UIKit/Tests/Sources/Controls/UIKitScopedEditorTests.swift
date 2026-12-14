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
            host.settle { editor.window != nil && editor.bounds.height > 0 }
            XCTAssertIdentical(host.views(UIKitTextEditorView.self).first, editor, "the same editor")
            XCTAssertNotNil(editor.window, "in a window")
            let shown = editor.convert(editor.bounds, to: nil)
            XCTAssertGreaterThan(shown.width, 0, "with room across, in the \(side ? "left" : "right") panel")
            XCTAssertGreaterThan(shown.height, 0, "with room down, in the \(side ? "left" : "right") panel")
            XCTAssertFalse(editor.isHidden || editor.alpha == 0, "shown")
            XCTAssertEqual(text.wrappedValue, editor.text, "holding its words")
        }
    }
}
