// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit

/// An inset chain on UIKit's ZStack holders: each view at the place the host layer's one operation gives it.
@MainActor
final class UIKitInsetChainTests: XCTestCase {
    /// AN INSET CHAIN STANDS ITS VIEWS AT EXACT PLACES IN A PANEL: a heading 20 tall over the whole top, a rail 100
    /// wide under it, the content beside the rail - by the panel's own origin, the panel below another view, left to
    /// right and right to left.
    func testAnInsetChainStandsItsViewsAtExactPlaces() throws {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let host = UIKitRuntime.running(reducesMotion: true) {
                VStack {
                    Text("Above").height(30)
                    Rectangle().fill(.red).id("content")
                        .safeAreaInset(edge: .start, spacing: 0) { Rectangle().fill(.green).width(100).id("rail") }
                        .safeAreaInset(edge: .top, spacing: 0) { Rectangle().fill(.blue).height(20).id("heading") }
                        .width(300).height(180).id("panel").layoutDirection(direction)
                }
            }
            defer { host.finish() }
            func view(_ id: String) -> UIView? {
                func find(_ element: MountedElement) -> MountedElement? {
                    element.id == .named(id) ? element : element.children.lazy.compactMap(find).first
                }
                return host.runtime.tree.root.flatMap(find).flatMap { ($0.native as? UIKitElement)?.view }
            }
            host.settle { host.frame(); return (view("rail")?.frame.width ?? 0) > 0 }
            func place(_ id: String) throws -> CGRect {
                let shown = try XCTUnwrap(view(id))
                return shown.convert(shown.bounds, to: try XCTUnwrap(view("panel")))
            }
            let rightToLeft = direction == .rightToLeft
            XCTAssertEqual(try place("heading"), CGRect(x: 0, y: 0, width: 300, height: 20), "\(direction)")
            XCTAssertEqual(try place("rail"), CGRect(x: rightToLeft ? 200 : 0, y: 20, width: 100, height: 160), "\(direction)")
            XCTAssertEqual(try place("content"), CGRect(x: rightToLeft ? 0 : 100, y: 20, width: 200, height: 160),
                           "\(direction)")
        }
    }
}
