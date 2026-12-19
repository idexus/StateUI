// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import XCTest

@MainActor
final class UIKitLocalDropOwnerTests: XCTestCase {
    func testAnInnerDragIsForbiddenOnTheOuterSurface() throws {
        let outer = LocalDrag<Int>(), inner = LocalDrag<Int>()
        let host = UIKitRuntime.running(reducesMotion: true) {
            ZStack {
                ZStack {
                    Rectangle().width(30).height(30).dragValue(1, in: inner).id("source")
                }
                .width(100).height(80).onLocalDropUpdated(in: inner) { _ in }.id("inner")
            }
            .width(200).height(160).onLocalDropUpdated(in: outer) { _ in }.id("outer")
        }
        defer { host.finish() }
        host.layOut()
        let root = try XCTUnwrap(host.runtime.tree.root)
        let source = try XCTUnwrap(root.first(id: .named("source")))
        let view = try XCTUnwrap((source.native as? UIKitElement)?.view)
        let inside = try XCTUnwrap((root.first(id: .named("inner"))?.native as? UIKitElement)?.view as? UIKitZStackView)
        let outside = try XCTUnwrap((root.first(id: .named("outer"))?.native as? UIKitElement)?.view as? UIKitZStackView)
        XCTAssertEqual(source.localDropTarget?.id, .named("inner"))
        XCTAssertEqual(inside.localDropTarget.operation(carrying: view), .move)
        XCTAssertEqual(outside.localDropTarget.operation(carrying: view), .forbidden)
    }
}
