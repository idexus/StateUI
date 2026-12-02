// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import XCTest

private enum Note: SplitItem, Hashable {
    case one, two
}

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

    /// A workspace of one group holding two tabs, each a field, its turns taken after every pass.
    private func workspace(_ layout: State<SplitLayout<Note>>) -> UIKitRuntime {
        let typed = State(wrappedValue: "")
        let host = UIKitRuntime.running(reducesMotion: true) {
            SplitWorkspace(layout.projectedValue) { tab in
                SplitTab("\(tab.item)") { TextField(typed.projectedValue).id("field-\(tab.item)") }
            }
        }
        host.startTurns()
        return host
    }

    /// A field whose tab another replaces stands hidden with its pane, and gives up the keyboard once the pass is
    /// laid out.
    func testAFieldWhoseTabIsReplacedGivesUpTheKeyboard() throws {
        let layout = State(wrappedValue: SplitLayout<Note>(.group([.one, .two])))
        let host = workspace(layout)
        defer { host.finish() }
        let field = try field("field-one", in: host)
        XCTAssertTrue(field.becomeFirstResponder(), "the field takes the keyboard")
        let tabs = layout.wrappedValue.openTabs.map(\.id)

        try layout.wrappedValue.select(tabs[1])
        spin { !field.isFirstResponder }
        XCTAssertFalse(field.isFirstResponder, "hidden with its tab, it gives the keyboard up")
    }

    /// A pass that hides a field before the change showing it again has landed - a layout the keyboard forces ahead
    /// of the turn - takes nothing from it: what stands hidden is decided after the pass is laid out.
    func testAFieldOnePassHidesAndTheNextShowsKeepsTheKeyboard() throws {
        let layout = State(wrappedValue: SplitLayout<Note>(.group([.one, .two])))
        let host = workspace(layout)
        defer { host.finish() }
        let field = try field("field-one", in: host)
        XCTAssertTrue(field.becomeFirstResponder(), "the field takes the keyboard")
        let tabs = layout.wrappedValue.openTabs.map(\.id)

        try layout.wrappedValue.select(tabs[1])
        host.runtime.pump.turn()
        host.layOut()
        XCTAssertTrue(field.superview?.isHidden == true || field.isHidden || hiddenAbove(field), "the pass hid it")
        try layout.wrappedValue.select(tabs[0])
        host.runtime.pump.turn()
        host.layOut()
        spin { false }
        XCTAssertTrue(field.isFirstResponder, "shown once the pass is laid out, it keeps the keyboard")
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
