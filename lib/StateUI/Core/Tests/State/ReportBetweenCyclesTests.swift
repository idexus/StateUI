// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// What a host's report made while no cycle runs leaves on the board: the picture, and no reason for a cycle.
/// Design: docs/design/core/cycle.md#what-the-host-reports
@MainActor
final class ReportBetweenCyclesTests: XCTestCase {
    private var board: CycleBoard { Renderer.shared.board }

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// A state shown as an opacity, published by a first cycle and read by the host.
    private func shown() throws -> (fade: State<Double>, attachment: HostStateAttachment, standing: HostChannelLanes) {
        let fade = State(wrappedValue: 1.0)
        Renders().render(Rectangle().opacity(fade.projectedValue).node)
        board.cycle(now: 0, reducesMotion: false)

        let (binding, standing) = try XCTUnwrap(HostAnimatorReport.standing(fade.number))
        XCTAssertFalse(Renderer.shared.cycleAsked(), "nothing waits before the host speaks")
        return (fade, binding, standing)
    }

    /// The channel lanes the host reads of `binding` whole, as a registration does.
    private func whole(_ attachment: HostStateAttachment) throws -> HostChannelLanes {
        try XCTUnwrap(HostBoundary.value(for: attachment).flatMap(HostBoundary.channelLanes(from:)))
    }

    private func frame(_ standing: HostChannelLanes, value: Double, velocity: Double) -> HostChannelLanes {
        HostChannelLanes(
            value: [value], destination: standing.destination, velocity: [velocity], law: standing.law,
            completion: standing.completion, stopped: standing.stopped)
    }

    /// WITH NO WRITE WAITING, A REPORT IS THE PICTURE AT ONCE: nothing is left to latch, so nothing asks for a
    /// cycle or holds the display's clock, and a registration made before any cycle reads what the host said.
    func testAReportWithNoWriteWaitingLeavesNothingToLatch() throws {
        let (fade, binding, standing) = try shown()

        XCTAssertTrue(
            HostBoundary.report(frame(standing, value: 0.4, velocity: -2), updating: .frame, through: binding, at: 16))

        XCTAssertFalse(Renderer.shared.cycleAsked(), "a report with nothing written asked for a cycle")
        XCTAssertFalse(Renderer.shared.cycleAwake(), "and held the display's clock")
        XCTAssertEqual(try whole(binding).value, [0.4], "a registration reads the value from before the report")
        XCTAssertEqual(try whole(binding).velocity, [-2])
        XCTAssertEqual(fade.projectedValue.channelSample?.value, 0.4)
        XCTAssertEqual(board.cycle(now: 16, reducesMotion: false).latched, 0, "the next cycle has nothing to latch")
        XCTAssertEqual(try whole(binding).value, [0.4], "and the cycle leaves the report standing")
    }

    /// A WRITE WAITING STAYS A WRITE WAITING: a frame the host reports of the movement it was handed leaves the
    /// destination written since, which asks for its cycle and crosses to the host there.
    func testAReportAfterAProgramsWriteLeavesTheWriteWaiting() throws {
        let (fade, binding, standing) = try shown()

        fade.wrappedValue = 0.5
        XCTAssertTrue(
            HostBoundary.report(frame(standing, value: 0.9, velocity: -1), updating: .frame, through: binding, at: 16))

        XCTAssertTrue(Renderer.shared.cycleAsked(), "the write still waits for its cycle")
        XCTAssertEqual(fade.wrappedValue, 0.5, "the writer reads what it wrote")
        XCTAssertEqual(try whole(binding).destination, [1], "nothing crossed before the cycle")

        XCTAssertEqual(board.cycle(now: 16, reducesMotion: false).latched, 1)
        let crossed = board.dirty()
        XCTAssertEqual(crossed.map(\.number), [fade.number], "the destination crosses on its cycle")
        XCTAssertEqual(try whole(binding).destination, [0.5])
        XCTAssertEqual(try whole(binding).value, [0.9], "with the frame the host reported")
        XCTAssertFalse(Renderer.shared.cycleAsked())
    }

    /// BETWEEN CYCLES THE IMAGE IS THE PUBLISHED COPY - a state carried since the last cycle, one a cycle
    /// published, one the host reported on - which is what lets a report stand as the picture with no latch.
    func testBetweenCyclesTheImageIsWhatWasPublished() throws {
        let (fade, binding, standing) = try shown()
        let image = try XCTUnwrap(fade.projectedValue.storage.channelImage())
        XCTAssertEqual(image.working, image.published, "after a cycle")

        let late = State(wrappedValue: 0.25)
        Renders().render(Rectangle().opacity(late.projectedValue).node)
        let made = try XCTUnwrap(late.projectedValue.storage.channelImage())
        XCTAssertEqual(made.working, made.published, "carried since the last cycle")

        HostBoundary.report(frame(standing, value: 0.4, velocity: -2), updating: .frame, through: binding, at: 16)
        XCTAssertEqual(image.working, image.published, "after the host's report")
        XCTAssertNil(image.pending, "a report is no write waiting")
    }
}
