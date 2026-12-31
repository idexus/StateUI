// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
@testable import StateUITesting
import XCTest

/// What a page reads of a child a change moved within its stack, in a test's window as on a host: a reader of the
/// presentation stage hears each place on the way and the last, one of the layout stage the destination, a frame set
/// and a drop decided over it the place it stands at once landed.
@MainActor
final class TravelingFramesTests: XCTestCase {
    private let room = TestLayout(size: Size(width: 200, height: 200))

    func testAReaderHearsAMovedChildOnItsWayAndWhereItLands() async throws {
        let order = State(wrappedValue: ["a", "b", "c"])
        let heard = HeardFrames()
        let clock = TestClock()
        let window = try await TestWindow(configuration: .init(layout: room), clock: clock) {
            ReadRows(order: order.wrappedValue, heard: heard)
        }
        XCTAssertEqual(heard.shown["c"]?.y, 80)
        order.wrappedValue = ["c", "a", "b"]
        try await window.flush()
        try await clock.advance(by: .milliseconds(50))
        let between = try XCTUnwrap(heard.shown["c"]).y
        XCTAssertTrue(between > 0 && between < 80, "\(between)")
        XCTAssertEqual(heard.laidOut["c"]?.y, 0, "the layout stage is told where it goes")
        try await clock.advance(by: .seconds(2))
        XCTAssertEqual(heard.shown["c"], Rect(x: 0, y: 0, width: 200, height: 40))
        XCTAssertEqual(heard.laidOut["c"], Rect(x: 0, y: 0, width: 200, height: 40))
        try await window.close()
    }

    /// An act performed runs its frames out, and the last place a reader hears is where the child landed.
    func testAReaderHearsWhereAPerformedMoveLands() async throws {
        let order = State(wrappedValue: ["a", "b", "c"])
        let heard = HeardFrames()
        let window = try await TestWindow(configuration: .init(layout: room)) {
            VStack {
                Button("Turn") { order.wrappedValue = ["c", "a", "b"] }.height(40).accessibilityIdentifier("turn")
                ReadRows(order: order.wrappedValue, heard: heard)
            }
        }
        XCTAssertEqual(heard.shown["c"]?.y, 120)
        try await window.element("turn").perform(.activate)
        XCTAssertEqual(heard.shown["c"]?.y, 40)
        XCTAssertEqual(heard.laidOut["c"]?.y, 40)
        try await window.close()
    }

    /// A frame read in its parent's space is its place in the view holding it, as on a host; in the window's, where
    /// it stands in the window.
    func testAFrameInItsParentsSpaceIsItsPlaceInItsHolder() async throws {
        let heard = HeardFrames()
        let window = try await TestWindow(configuration: .init(layout: room), motionLaw: .none) {
            VStack {
                Text("Top").width(200).height(40)
                VStack {
                    Text("Held").width(40).height(40).accessibilityIdentifier("held")
                        .samples(\.layoutFrame[in: .parent]) { heard.laidOut["parent"] = $0 }
                        .samples(\.layoutFrame[in: .global]) { heard.laidOut["global"] = $0 }
                }
                .width(200).height(40)
            }
        }
        XCTAssertEqual(heard.laidOut["parent"], Rect(x: 80, y: 0, width: 40, height: 40))
        XCTAssertEqual(heard.laidOut["global"], Rect(x: 80, y: 40, width: 40, height: 40))
        XCTAssertEqual(try window.element("held").frame(), Rect(x: 80, y: 40, width: 40, height: 40))
        try await window.close()
    }

    /// Targets a change reordered, the clock run out: a drag over the place the moved target landed at is decided
    /// for that target, as the frames a page collects say where it stands.
    func testADropOverAMovedTargetIsDecidedWhereItLanded() async throws {
        for law in [MotionLaw.none, .standard] { try await dropOverAMovedTarget(law) }
    }

    private func dropOverAMovedTarget(_ law: MotionLaw) async throws {
        let area = LocalDrag<Int>()
        let preview = State<String?>(wrappedValue: nil)
        let targets = State(wrappedValue: ["A", "B"])
        let clock = TestClock()
        var frames: FrameSet<String>?
        var performed: [String] = []
        let window = try await TestWindow(configuration: .init(layout: room), motionLaw: law, clock: clock) {
            ZStack {
                VStack {
                    Button("Token") {}.dragValue(1, in: area).width(80).height(40).accessibilityIdentifier("token")
                    ForEach(targets.wrappedValue, id: \.self) { name in
                        Text(name).frameKey(name).width(80).height(40).accessibilityIdentifier("target.\(name)")
                    }
                }
            }
            .onFramesChanged(for: String.self) { frames = $0 }
            .onLocalDrop(in: area, proposing: { update in
                targets.wrappedValue.first { frames?.contains(update.at, in: $0) == true }
            }, preview: preview.projectedValue) { performed.append($0) }
        }
        targets.wrappedValue = ["B", "A"]
        try await window.flush()
        try await clock.advance(by: .seconds(2))
        XCTAssertEqual(try window.element("target.B").frame().y, 40)
        let token = try window.element("token")
        // The points are the token's own: the drag ends 40 points right of its corner, 60 below, over B.
        try token.send(.pressDown(at: Point(x: 10, y: 10)))
        try token.send(.drag(to: Point(x: 40, y: 60)))
        try await window.flush()
        XCTAssertEqual(preview.wrappedValue, "B", "over the target that moved up, \(law)")
        try token.send(.lift)
        try await window.flush()
        XCTAssertEqual(performed, ["B"], "\(law)")
        try await window.close()
    }
}

/// The frames rows told their readers, by the row's name.
@MainActor
private final class HeardFrames {
    var shown: [String: Rect] = [:]
    var laidOut: [String: Rect] = [:]
}

/// Rows 200 points wide in `order`, each telling `heard` where it stands in the window, at both stages.
private struct ReadRows: View {
    let order: [String]
    let heard: HeardFrames

    var body: some View {
        VStack {
            ForEach(order, id: \.self) { name in
                Text(name).width(200).height(40).accessibilityIdentifier(name)
                    .samples(\.presentationFrame[in: .global]) { heard.shown[name] = $0 }
                    .samples(\.layoutFrame[in: .global]) { heard.laidOut[name] = $0 }
            }
        }
    }
}
