// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

/// A field of a point, a rectangle or insets is the state's own number: what moves `$place.x` and what samples
/// `$place` stand at one place on every frame.
/// Design: docs/design/core/state.md#a-field-that-is-an-axis
@MainActor
final class GeometryFieldTests: XCTestCase {
    /// A HAND ON A POINT'S FIELD CARRIES THE WHOLE POINT'S SAMPLE, and the other field stays where it is.
    func testAHandOnAPointsFieldCarriesTheWholeSample() async throws {
        let place = State(wrappedValue: Point(x: 0, y: 7))
        var whole: [Point] = []
        var field: [Double] = []
        let clock = TestClock()
        let layout = TestLayout(size: Size(width: 400, height: 400))
        let window = try await TestWindow(configuration: .init(layout: layout), clock: clock) {
            ZStack { Text("plate") }
                .width(300)
                .height(300)
                .interaction(.value(place.projectedValue.x, gesture: .translation(.horizontal)))
                .engine(sampling: place.projectedValue, place.projectedValue.x) { _, place, x in
                    whole.append(place.value)
                    field.append(x.value)
                    return .wait
                }
                .accessibilityIdentifier("plate")
        }
        let plate = try window.element("plate")

        try plate.send(.pressDown(at: Point(x: 50, y: 50)))
        for step in 1...6 {
            try await clock.advance(by: .milliseconds(10))
            try plate.send(.drag(to: Point(x: 50 + Double(step) * 12, y: 50)))
        }
        try await clock.advance(by: .milliseconds(10))

        XCTAssertEqual(place.wrappedValue, Point(x: 72, y: 7))
        XCTAssertEqual(whole.last, Point(x: 72, y: 7), "the whole point's sample fell behind the hand")
        XCTAssertEqual(whole.map(\.x), field, "the two samples of one number parted")
        try await window.close()
    }

    /// A WRITE OF ONE FIELD TRAVELS UNDER THAT FIELD'S LAW, seen by the whole's sample on the same frame.
    func testAFieldTravelsInTheWholeValue() async throws {
        let room = State(wrappedValue: Rect(x: 1, y: 2, width: 100, height: 4))
        let edges = State(wrappedValue: Insets(start: 1, top: 2, end: 3, bottom: 4))
        var rooms: [Rect] = []
        var insets: [Insets] = []
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) {
            Text("room")
                .motionLaw(.eased(.milliseconds(100), curve: .linear), for: room.projectedValue.width)
                .motionLaw(.eased(.milliseconds(100), curve: .linear), for: edges.projectedValue.end)
                .engine(sampling: room.projectedValue, edges.projectedValue) { _, room, edges in
                    rooms.append(room.value)
                    insets.append(edges.value)
                    return .wait
                }
        }
        room.wrappedValue.width = 200
        edges.wrappedValue.end = 13
        try await window.flush()
        try await clock.advance(by: .milliseconds(50), step: .milliseconds(10))

        XCTAssertEqual(try XCTUnwrap(rooms.last).width, 150, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(insets.last).end, 8, accuracy: 0.001)
        XCTAssertEqual(rooms.last.map { [$0.x, $0.y, $0.height] }, [1, 2, 4])
        XCTAssertEqual(insets.last.map { [$0.start, $0.top, $0.bottom] }, [1, 2, 4])
        try await window.close()
    }
}
