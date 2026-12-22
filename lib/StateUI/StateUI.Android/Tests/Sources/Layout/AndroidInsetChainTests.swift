// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid

/// An inset chain on Android's ZStack holders: each view at the place the host layer's one operation gives it.
final class AndroidInsetChainTests: XCTestCase {
    static var allTests: [(String, (AndroidInsetChainTests) -> () throws -> Void)] {
        [("testAnInsetChainStandsItsViewsAtExactPlaces", testAnInsetChainStandsItsViewsAtExactPlaces)]
    }

    /// AN INSET CHAIN STANDS ITS VIEWS AT EXACT PLACES IN A PANEL: a heading 20 tall over the whole top, a rail 100
    /// wide under it, the content beside the rail - by the panel's own origin, the panel below another view, left to
    /// right and right to left.
    func testAnInsetChainStandsItsViewsAtExactPlaces() throws {
        try onMainActor {
            for direction in [LayoutDirection.leftToRight, .rightToLeft] {
                let host = AndroidRuntime.running {
                    VStack {
                        Text("Above").height(30)
                        Rectangle().fill(.red).id("content")
                            .safeAreaInset(edge: .start, spacing: 0) { Rectangle().fill(.green).width(100).id("rail") }
                            .safeAreaInset(edge: .top, spacing: 0) { Rectangle().fill(.blue).height(20).id("heading") }
                            .width(300).height(180).id("panel").layoutDirection(direction)
                    }
                }
                host.layOut()
                @MainActor func place(_ id: String) throws -> Rect {
                    var element = try XCTUnwrap(host.runtime.tree.root?.first(id: .named(id)))
                    var frame = try XCTUnwrap((element.native as? AndroidElement)?.view).placedFrame
                    while element.id != .named("panel"), let parent = element.parent {
                        element = parent
                        guard element.id != .named("panel"), let holder = (element.native as? AndroidElement)?.view else { continue }
                        frame.x += holder.placedFrame.x
                        frame.y += holder.placedFrame.y
                    }
                    return frame
                }
                let rightToLeft = direction == .rightToLeft
                XCTAssertEqual(try place("heading"), Rect(x: 0, y: 0, width: 300, height: 20), "\(direction)")
                XCTAssertEqual(try place("rail"), Rect(x: rightToLeft ? 200 : 0, y: 20, width: 100, height: 160),
                               "\(direction)")
                XCTAssertEqual(try place("content"), Rect(x: rightToLeft ? 0 : 100, y: 20, width: 200, height: 160),
                               "\(direction)")
            }
        }
    }
}
