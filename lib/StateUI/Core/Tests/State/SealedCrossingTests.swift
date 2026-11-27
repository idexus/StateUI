// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A command's own crossing, in the core: two movements sent in one turn are handed to the host apart and in
/// their order, each with its motion and its waiter, and a host's report leaves standing a lane a command wrote
/// that the host has yet to read.
@MainActor
final class SealedCrossingTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    private func linear(_ milliseconds: Int64) -> MotionLaw { .eased(.milliseconds(milliseconds), curve: .linear) }

    /// A scroller showing `offset`, and the number the host knows the state by.
    private func shown(_ offset: State<Point>) throws -> Int32 {
        Renders().render(ScrollView { Text("a") }.scrollOffset(offset.projectedValue).node)
        _ = Renderer.shared.hostCycle(now: 0, reducesMotion: false)
        return try XCTUnwrap(offset.storage.image?.number)
    }

    /// TWO MOVEMENTS OF ONE TURN ARE HANDED TO THE HOST APART, IN THEIR ORDER: each change names the lanes its
    /// movement changed and carries that movement's motion and waiter.
    func testTwoMovementsOfOneTurnCrossApartInTheirOrder() throws {
        let offset = State(wrappedValue: Point(x: 0, y: 0))
        let number = try shown(offset)
        typealias Lanes = ChannelLanes<Point>
        let (x, y) = (Lanes.range(of: .destination).lowerBound, Lanes.range(of: .destination).lowerBound + 1)

        try XCTUnwrap(offset.projectedValue.motionChannel).move(to: Point(x: 10, y: 0), linear(96))
        try XCTUnwrap(offset.projectedValue.motionChannel).move(to: Point(x: 10, y: 20), linear(640))

        let changes = Renderer.shared.hostCycle(now: 16, reducesMotion: false).changes.filter { $0.state == number }
        XCTAssertEqual(changes.count, 2, "one change a movement")
        let journeys = try changes.map { try XCTUnwrap(HostBoundary.channelLanes(from: $0.value)) }
        XCTAssertEqual(journeys.map(\.destination), [[10, 0], [10, 20]])
        XCTAssertEqual(journeys.map(\.motion), [linear(96), linear(640)])
        XCTAssertNotEqual(journeys[0].completion, journeys[1].completion, "each its own waiter")
        XCTAssertNotEqual(changes[0].changed & HostStorage.bit(of: x), 0, "the first names the lane it changed")
        XCTAssertEqual(changes[0].changed & HostStorage.bit(of: y), 0)
        XCTAssertNotEqual(changes[1].changed & HostStorage.bit(of: y), 0, "and the second its own")
        XCTAssertEqual(changes[1].changed & HostStorage.bit(of: x), 0)
    }

    /// A HOST'S REPORT LEAVES STANDING A LANE A COMMAND WROTE AND THE HOST HAS NOT READ: the destination the
    /// program sent stands, whatever the host says of where the state was going.
    func testAHostsReportLeavesACommandsUnreadLaneStanding() throws {
        let offset = State(wrappedValue: Point(x: 0, y: 0))
        let number = try shown(offset)

        try XCTUnwrap(offset.projectedValue.motionChannel).move(to: Point(x: 10, y: 20), linear(96))
        slid(number, to: Point(x: 3, y: 4))

        XCTAssertEqual(offset.wrappedValue, Point(x: 10, y: 20), "a report took a lane the host had not read")
    }
}
