// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A view a layout only measures is out of every reach the host layer decides, as a hidden one is: no shortcut
/// reaches it, no field hands it the keyboard, no act lands on it - and all come back once it stands chosen.
@MainActor
final class MeasureOnlyTests: XCTestCase {
    private let save = KeyboardShortcut("s")

    func testAViewOnlyMeasuredIsOutOfEveryReach() throws {
        let runtime = HostRuntime.still()
        var first = HostPatch(id: .named("first"), type: .textField)
        first.properties[.submitLabel] = SubmitLabel.next.memberValue
        var go = HostPatch(id: .named("go"), type: .button)
        go.properties[.keyboardShortcut] = save.memberValue
        let next = HostPatch(id: .named("next"), type: .textField)
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged([first, go, next])
        runtime.tree.apply(root, complete: true)
        let tree = try XCTUnwrap(runtime.tree.root)
        let (field, button, measured) = (
            try XCTUnwrap(tree.first(id: .named("first"))), try XCTUnwrap(tree.first(id: .named("go"))),
            try XCTUnwrap(tree.first(id: .named("next"))))

        button.measuringOnly = true
        measured.measuringOnly = true
        XCTAssertNil(KeyboardShortcuts.target(of: save, under: tree), "no shortcut reaches a view only measured")
        XCTAssertNil(NextField.after(field), "no field hands it the keyboard")
        XCTAssertFalse(button.acceptsAction, "no act lands on it")
        XCTAssertFalse(measured.standsInSight)

        button.measuringOnly = false
        measured.measuringOnly = false
        XCTAssertIdentical(KeyboardShortcuts.target(of: save, under: tree), button, "chosen, its shortcut reaches it")
        XCTAssertIdentical(NextField.after(field), measured, "and the field before hands it the keyboard")
        XCTAssertTrue(button.acceptsAction)
        XCTAssertTrue(measured.standsInSight)
    }
}
