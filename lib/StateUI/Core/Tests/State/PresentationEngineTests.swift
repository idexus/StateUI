// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What follows where a state is SHOWN rather than where it is going: an engine sampling it. It is a consumer of the
// state's channel while its view stands, and it hears the host's frames and no destination written.

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class PresentationEngineTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// AN ENGINE SAMPLING A STATE IS A CONSUMER of the state's channel while its view stands, with no property
    /// showing the state: the host is told to carry it, and told to let it go as the view leaves.
    func testAnEngineSamplingAStateIsAConsumer() throws {
        let x = State(wrappedValue: 0.0)
        let renders = Renders()
        let following = { stack([Text("at").engine(sampling: x.projectedValue) { _, _ in .wait }.node], id: "root") }

        XCTAssertFalse(x.storage.carried, "a handle named in a declaration carries nothing")
        let mounted = renders.render(following())
        let image = try XCTUnwrap(x.storage.image)

        XCTAssertEqual(image.consumers, 1)
        XCTAssertTrue(image.hasChannel)
        XCTAssertEqual(
            followed(in: mounted),
            [HostStateBinding(state: x.number, mode: .inOut, kind: .property, laneKind: .number)])

        let again = renders.render(following())
        XCTAssertEqual(followed(in: again), nil, "described again alike, the host is told nothing")
        XCTAssertEqual(image.consumers, 1, "and it is one consumer still")

        renders.render(stack([], id: "root"))
        XCTAssertEqual(image.consumers, 0)
        XCTAssertFalse(image.hasChannel, "the view gone, the channel went with its last consumer")
    }

    /// IT HEARS A FRAME, NOT A DESTINATION: with no sample yet it does not run, a write of the state it samples runs
    /// it not at all, and the host's word of where the value stands runs it once.
    func testItRunsOnAFrameAndNotOnADestinationWritten() {
        let x = State(wrappedValue: 0.0)
        var ran = 0
        let renders = Renders()
        renders.render(Text("at").engine(sampling: x.projectedValue) { _, _ in
            ran += 1
            return .wait
        }.node)
        cycle(at: 0)
        XCTAssertEqual(ran, 0, "described, with no sample to hand it")

        x.wrappedValue = 100
        cycle(at: 16)
        XCTAssertEqual(ran, 0, "a destination written is no frame")

        report(x, value: 10, destination: 100, velocity: 600, at: 32)
        cycle(at: 32)
        XCTAssertEqual(ran, 1, "the host's frame ran it")

        cycle(at: 48)
        XCTAssertEqual(ran, 1, "and nothing since")
        _ = renders
    }

    /// ITS OWN SNAP WAKES IT NOT: an engine that lands an output where the sample says is not run again by that
    /// write, nor does the write move the sample it read.
    func testAnEngineLandingItsOutputIsNotWokenByIt() {
        let (x, shown) = (State(wrappedValue: 0.0), State(wrappedValue: 0.0))
        var ran = 0
        let renders = Renders()
        renders.render(VStack {
            Rectangle().translationX(shown.projectedValue)
            Text("at").engine(sampling: x.projectedValue) { _, sample in
                ran += 1
                shown.projectedValue.journey.snap(to: sample.value)
                return .wait
            }
        }.node)
        cycle(at: 0)

        report(x, value: 7, destination: 9, velocity: 1, at: 16)
        cycle(at: 16)
        cycle(at: 32)

        XCTAssertEqual(ran, 1, "once, for the frame")
        XCTAssertEqual(shown.wrappedValue, 7)
        XCTAssertEqual(x.projectedValue.journey.sample?.value, 7)
        _ = renders
    }

    /// The states an element of `patch` is told it follows the journey of; nil where no element is told.
    private func followed(in patch: HostPatch) -> [HostStateBinding]? {
        if case .replace(let followed)? = patch.followed { return followed }

        return patch.children.lazy.compactMap { self.followed(in: $0) }.first
    }

    /// Runs the display's cycle at `time`, and shows its frame.
    private func cycle(at time: Double) {
        Renderer.shared.board.cycle(now: time, reducesMotion: false)
        HostBoundary.frameApplied(at: time)
    }

    /// Reports where the host's channel of `state` stands on the frame at `time`.
    private func report(
        _ state: State<Double>, value: Double, destination: Double, velocity: Double, at time: Double,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        guard let (binding, standing) = HostAnimatorReport.standing(state.number) else {
            return XCTFail("the host carries no journey of that state", file: file, line: line)
        }

        let journey = HostJourney(
            value: [value], destination: [destination], velocity: [velocity], motion: standing.motion,
            completion: standing.completion, stopped: standing.stopped)
        XCTAssertTrue(
            HostBoundary.report(journey, updating: .frame, through: binding, at: time), "the report was refused",
            file: file, line: line)
        // The host shows the frame it reported: the readings of it are taken then.
        HostBoundary.frameApplied(at: time)
    }
}
