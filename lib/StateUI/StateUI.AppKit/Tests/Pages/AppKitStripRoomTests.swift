// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import AppKit
@_spi(Host) import StateUI
@testable import StateUIAppKit
import XCTest

/// Room on the strip at a page's foot: flexible room takes the strip's free room, fixed room its width.
@MainActor
final class AppKitStripRoomTests: XCTestCase {
    /// FLEXIBLE ROOM BETWEEN TWO ACTIONS PARTS THEM ACROSS THE STRIP: Clear stands near the strip's start, Save at its
    /// end; without the room both stand together at the end.
    func testFlexibleRoomPartsItsNeighborsAcrossTheStrip() throws {
        let spaced = try places { Button("Clear") {}; Spacer(); Button("Save") {} }
        let packed = try places { Button("Clear") {}; Button("Save") {} }

        XCTAssertLessThan(spaced.clear, spaced.width / 2, "Clear near the start")
        XCTAssertGreaterThan(spaced.save, spaced.width / 2, "Save at the end")
        XCTAssertGreaterThan(packed.clear, packed.width / 2, "together at the end with no room")
    }

    /// Where the strip stands Clear and Save, and how wide it is.
    private func places(
        @ToolbarBuilder _ items: @escaping () -> ToolbarContent
    ) throws -> (clear: Double, save: Double, width: Double) {
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").toolbar(.bottom, items)
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        window.layoutIfNeeded()
        let strip = try XCTUnwrap(window.contentView.flatMap(Self.strip))
        strip.layoutSubtreeIfNeeded()
        let x = { (title: String) throws -> Double in
            let button = try XCTUnwrap(Self.button(titled: title, in: strip), title)
            return Double(button.convert(button.bounds, to: strip).minX)
        }
        return (try x("Clear"), try x("Save"), Double(strip.bounds.width))
    }

    private static func strip(_ view: NSView) -> AppKitBottomToolbar? {
        if let bar = view as? AppKitBottomView, bar.showsAnything { return bar.toolbar }
        return view.subviews.lazy.compactMap(strip).first
    }

    private static func button(titled title: String, in view: NSView) -> NSButton? {
        if let button = view as? NSButton, button.title == title { return button }
        return view.subviews.lazy.compactMap { button(titled: title, in: $0) }.first
    }
}
