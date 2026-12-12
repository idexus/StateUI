// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import XCTest


/// A field whose view stands hidden once a pass is laid out gives up the keyboard - its tab replaced, its pane shown
/// nowhere, its own visibility taken away - while one a pass hides and the next shows again keeps it.
@MainActor
final class UIKitHiddenFieldTests: XCTestCase {
    /// Runs passes of the main run loop until `done`, at most two seconds.
    private func spin(until done: () -> Bool) {
        for _ in 0..<40 {
            guard !done() else { break }
            RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.05))
        }
    }

    private func field(_ id: String, in host: UIKitRuntime) throws -> UIView {
        try XCTUnwrap((host.runtime.tree.root?.first(id: .named(id))?.native as? UIKitElement)?.view)
    }


    /// The platform may lay out a hidden field before the render showing it again lands.
    func testAFieldShownAgainBeforeResigningKeepsTheKeyboard() throws {
        let showing = State(wrappedValue: true), typed = State(wrappedValue: "")
        let host = UIKitRuntime.running(reducesMotion: true) {
            ZStack { TextField(typed.projectedValue).id("field") }.isVisible(showing.wrappedValue)
        }
        defer { host.finish() }
        host.startTurns()
        let field = try field("field", in: host)
        XCTAssertTrue(field.becomeFirstResponder())
        showing.wrappedValue = false
        host.runtime.pump.turn()
        host.layOut()
        XCTAssertTrue(hiddenAbove(field))
        showing.wrappedValue = true
        host.runtime.pump.turn()
        host.layOut()
        spin { false }
        XCTAssertTrue(field.isFirstResponder)
    }

    /// A field whose own visibility is taken away gives up the keyboard once the pass is laid out.
    func testAFieldMadeInvisibleGivesUpTheKeyboard() throws {
        let shown = State(wrappedValue: true)
        let typed = State(wrappedValue: "")
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack { TextField(typed.projectedValue).isVisible(shown.wrappedValue).id("field") }
        }
        defer { host.finish() }
        host.startTurns()
        let field = try field("field", in: host)
        XCTAssertTrue(field.becomeFirstResponder(), "the field takes the keyboard")

        shown.wrappedValue = false
        spin { !field.isFirstResponder }
        XCTAssertFalse(field.isFirstResponder, "hidden, it gives the keyboard up")
    }

    private func hiddenAbove(_ view: UIView) -> Bool {
        var current = view.superview
        while let above = current {
            if above.isHidden { return true }
            current = above.superview
        }
        return false
    }
}
