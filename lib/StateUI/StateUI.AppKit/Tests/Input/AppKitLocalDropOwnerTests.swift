// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

@MainActor
final class AppKitLocalDropOwnerTests: XCTestCase {
    func testAnInnerDragDoesNotBelongToAnOuterSurface() throws {
        let outer = LocalDrag<Int>(), inner = LocalDrag<Int>()
        let host = AppKitRuntime.running {
            ZStack {
                ZStack {
                    Surface().dragValue(1, in: inner).id("source")
                        .area(.absolute(Rect(x: 5, y: 5, width: 30, height: 30)))
                }
                .onLocalDropUpdated(in: inner) { _ in }.id("inner")
                .area(.absolute(Rect(x: 10, y: 10, width: 80, height: 80)))
            }
            .onLocalDropUpdated(in: outer) { _ in }.width(240).height(150).id("outer")
        }
        let previous = AppKitDragSource.windowInFront
        defer {
            AppKitDragSource.windowInFront = previous
            host.finish()
        }
        host.runtime.pump.turn()
        let outside = try XCTUnwrap(host.viewForTesting(id: .named("outer")) as? AppKitZStackView)
        let inside = try XCTUnwrap(host.viewForTesting(id: .named("inner")) as? AppKitZStackView)
        let window = try XCTUnwrap(outside.window)
        window.contentView?.layoutSubtreeIfNeeded()
        let source = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("source")))
        let native = try XCTUnwrap((source.native as? AppKitElement)?.dragSource)
        XCTAssertEqual(source.localDropTarget?.id, .named("inner"))
        XCTAssertEqual(inside.dropAnswer(for: native), .move)
        XCTAssertTrue(outside.dropAnswer(for: native).isEmpty, "Only the nearest local surface owns the source")
        AppKitDragSource.windowInFront = { _ in window.windowNumber }
        let point = outside.convert(NSPoint(x: 180, y: 60), to: nil)
        XCTAssertFalse(inside.bounds.contains(inside.convert(point, from: nil)))
        XCTAssertFalse(native.isOverItsSurface(window.convertPoint(toScreen: point), in: window))
    }
}
