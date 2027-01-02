// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

/// A view springing to no width at all between two others: what stands after it closes up once and stays.
/// Design: docs/design/host/layout.md#a-length-below-nothing
@MainActor
final class SpringingLengthTests: XCTestCase {
    /// THE ROOM A VIEW LEAVES STAYS LEFT: its width passes nothing on the spring's way, where it is none - read as
    /// unsaid, it would stand at its words' own width again, a blank opening in the row until the spring comes back.
    func testARowClosesOnceOverAWidthThatSpringsToNothing() async throws {
        let open = State(wrappedValue: true)
        var places: [Double] = []
        let clock = TestClock()
        let room = TestLayout(size: Size(width: 300, height: 40))
        let window = try await TestWindow(configuration: .init(layout: room), clock: clock) {
            HStack {
                ZStack { Rectangle().width(30).height(20) }
                    .width(open.wrappedValue ? 40 : 0)
                    .motionLaw(.spring(response: .milliseconds(420), damping: 0.8))
                Text("level")
                    .samples(\.layoutFrame[in: .global]) { places.append($0.x) }
            }
            .motionLaw(.none)
            .alignment(horizontal: .start)
        }
        open.wrappedValue = false
        try await window.flush()
        for _ in 0..<80 { try await clock.advance(by: .milliseconds(16), step: .milliseconds(16)) }

        let closed = try XCTUnwrap(places.firstIndex { $0 < 0.5 }, "the row never closed: \(places)")
        XCTAssertLessThan(try XCTUnwrap(places[closed...].max()), 1, "the row opened again: \(places)")
        try await window.close()
    }
}
