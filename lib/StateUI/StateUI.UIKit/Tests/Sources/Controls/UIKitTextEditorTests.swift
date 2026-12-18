// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit

/// An editor's own measure, as UIKit fits it.
@MainActor
final class UIKitTextEditorTests: XCTestCase {
    /// An editor that does not grow, in a row with no width of its own, asks for none - never the width of an offer
    /// with no bound - and stands a line tall.
    func testAnEditorInARowAsksForNoWidthOfAnOfferWithNoBound() throws {
        let text = State(wrappedValue: "Words")
        let host = UIKitRuntime.running(reducesMotion: true) {
            HStack {
                TextEditor(text.projectedValue)
                Text("Beside")
            }
        }
        defer { host.finish() }
        let editor = try XCTUnwrap(host.views(UIKitTextEditorView.self).first)
        host.settle { editor.window != nil }
        let asked = editor.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude))
        XCTAssertEqual(asked.width, 0, "no width of its own")
        XCTAssertLessThan(editor.frame.width, 10_000, "\(editor.frame)")
    }
}
