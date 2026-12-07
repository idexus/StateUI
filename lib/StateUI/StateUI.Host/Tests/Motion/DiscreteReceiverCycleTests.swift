// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// One state shown by a view that sets it as it stands - a slider's maximum - and by a view the host animates - a
/// bar's width - through the real display cycle: the first is handed the destination at once, the second travels,
/// in whichever order they mount, and the channel is the second's alone.
@MainActor
final class DiscreteReceiverCycleTests: XCTestCase {
    /// A toolkit, so a frame presents what the cycle changed to the views bound to it.
    private final class Presenting: RuntimeToolkit {
        func presentRendered(touchedChrome: Bool) {}
        func presentFrame(movedChrome: Bool) {}
        func perform(_ call: HostActCall) {}
        func open(link address: String) {}
        func turn(_ toggle: MountedElement) {}
        func focus(_ element: MountedElement) {}
    }

    private let clock = WoundClock()
    private let toolkit = Presenting()
    private let width = VisualElementContract.width.token
    private let maximum = RangeElementContract.maximum.token

    private func mounted(bounded: Bool, barred: Bool, reporting: Bool = false) -> (runtime: HostRuntime, model: Model) {
        let model = Model(bounded: bounded, barred: barred, reporting: reporting)
        held = model
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        Renderer.shared.setApplication(BoundedApplication())
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        return (runtime, model)
    }

    private func frame(_ runtime: HostRuntime) {
        clock.time += 16
        runtime.displayCycle.frame(now: clock.time)
        runtime.pump.turn()
    }

    private func slider(_ runtime: HostRuntime) throws -> MountedElement {
        try XCTUnwrap(runtime.tree.root?.first(type: .slider))
    }

    private func bar(_ runtime: HostRuntime) throws -> MountedElement {
        try XCTUnwrap(runtime.tree.root?.first(type: .rectangle))
    }

    /// The handle `kept` refuses a movement and a stop, the limit standing at `limit`.
    private func refused(_ kept: MotionChannel<Double>, _ model: Model, at limit: Double, _ when: String) throws {
        XCTAssertEqual(try kept.move(to: 120).resultSoFar, .notStarted(.noConsumer), when)
        XCTAssertThrowsError(try kept.stop(), when) { error in
            guard case StateUIError.notPerformed = error else { return XCTFail("\(error) \(when)") }
        }
        XCTAssertEqual(model.limit, limit, when)
    }

    /// THE LAST PRESENTATION RECEIVER LEAVING CLOSES THE CHANNEL BESIDE A DISCRETE ONE: the slider's maximum alone
    /// opens none; the bar joins still, travels, and takes the channel with it as it leaves - the maximum still
    /// mounted - so the handle kept refuses, then and with a bar back, and one asked for again moves the state.
    func testTheLastPresentationReceiverLeavingClosesTheChannel() throws {
        let (runtime, model) = mounted(bounded: true, barred: false)
        XCTAssertNil(model.$limit.motionChannel, "a discrete receiver alone opens no channel")
        XCTAssertEqual(try slider(runtime).number(maximum), 200)

        model.barred = true
        runtime.pump.turn()
        frame(runtime)
        XCTAssertEqual(try bar(runtime).number(width), 200, "the bar joins where the state stands")
        let kept = try XCTUnwrap(model.$limit.motionChannel, "a bar shows the limit")

        let run = try kept.move(to: 300)
        runtime.pump.turn()
        for _ in 0..<8 { frame(runtime) }
        let moving = try XCTUnwrap(try bar(runtime).number(width))
        XCTAssertTrue(moving > 200 && moving < 300, "the bar on its way: \(moving)")
        XCTAssertEqual(try slider(runtime).number(maximum), 300, "the maximum is the destination, at once")

        model.barred = false
        runtime.pump.turn()
        frame(runtime)
        XCTAssertEqual(run.resultSoFar, .detached)
        XCTAssertNil(model.$limit.motionChannel, "the maximum mounted still, and nothing to animate")
        try refused(kept, model, at: 300, "with the bar gone")

        model.barred = true
        runtime.pump.turn()
        frame(runtime)
        XCTAssertEqual(try bar(runtime).number(width), 300, "the bar back stands at the destination")
        try refused(kept, model, at: 300, "with a bar back")

        try XCTUnwrap(model.$limit.motionChannel).move(to: 250)
        XCTAssertEqual(model.limit, 250)
        runtime.pump.turn()
        for _ in 0..<30 { frame(runtime) }
        XCTAssertEqual(try bar(runtime).number(width), 250)
        XCTAssertEqual(try slider(runtime).number(maximum), 250)
    }

    /// A DISCRETE RECEIVER JOINS A STATE ON ITS WAY: it shows the destination, and the movement goes on as it was.
    func testADiscreteReceiverJoinsAStateOnItsWay() throws {
        let (runtime, model) = mounted(bounded: false, barred: true)
        let run = try XCTUnwrap(model.$limit.motionChannel).move(to: 300)
        runtime.pump.turn()
        for _ in 0..<8 { frame(runtime) }

        model.bounded = true
        runtime.pump.turn()
        frame(runtime)

        XCTAssertEqual(try slider(runtime).number(maximum), 300, "the destination, not where the bar has got to")
        let moving = try XCTUnwrap(try bar(runtime).number(width))
        XCTAssertTrue(moving > 200 && moving < 300, "the bar on its way: \(moving)")
        XCTAssertNil(run.resultSoFar, "the movement goes on")
        XCTAssertEqual(runtime.stateChannels.count, 1, "one channel, the bar's")

        for _ in 0..<20 { frame(runtime) }
        XCTAssertEqual(run.resultSoFar, .reached(.animated))
        XCTAssertEqual(try bar(runtime).number(width), 300)
    }

    /// BOTH MOUNTED IN ONE BODY: each is handed its own - the maximum the destination, the bar the way there.
    func testBothReceiversMountedTogetherAreEachHandedTheirOwn() throws {
        let (runtime, model) = mounted(bounded: true, barred: true)
        XCTAssertEqual(try slider(runtime).number(maximum), 200)
        XCTAssertEqual(try bar(runtime).number(width), 200)

        let run = try XCTUnwrap(model.$limit.motionChannel).move(to: 300)
        runtime.pump.turn()
        for _ in 0..<8 { frame(runtime) }
        XCTAssertEqual(try slider(runtime).number(maximum), 300)
        let moving = try XCTUnwrap(try bar(runtime).number(width))
        XCTAssertTrue(moving > 200 && moving < 300, "the bar on its way: \(moving)")

        for _ in 0..<20 { frame(runtime) }
        XCTAssertEqual(run.resultSoFar, .reached(.animated))
        XCTAssertEqual(try bar(runtime).number(width), 300)
    }

    /// A WRITE WITH THE DISCRETE RECEIVER ALONE LANDS: nothing animates it, so the bar that joins later starts there,
    /// still.
    func testAWriteWithTheDiscreteReceiverAloneLands() throws {
        let (runtime, model) = mounted(bounded: true, barred: false)

        model.limit = 280
        runtime.pump.turn()
        frame(runtime)
        XCTAssertEqual(try slider(runtime).number(maximum), 280)

        model.barred = true
        runtime.pump.turn()
        frame(runtime)
        XCTAssertEqual(try bar(runtime).number(width), 280, "the bar joins where the state landed")
        for _ in 0..<6 { frame(runtime) }
        XCTAssertEqual(try bar(runtime).number(width), 280, "and nothing travels")
    }

    /// A WRITE WHILE BOTH STAND REACHES BOTH: the maximum at once, the bar on its way under the binding's law.
    func testAWriteWhileBothStandReachesBoth() throws {
        let (runtime, model) = mounted(bounded: true, barred: true)

        model.limit = 300
        runtime.pump.turn()
        for _ in 0..<8 { frame(runtime) }

        XCTAssertEqual(try slider(runtime).number(maximum), 300)
        let moving = try XCTUnwrap(try bar(runtime).number(width))
        XCTAssertTrue(moving > 200 && moving < 300, "the bar on its way: \(moving)")
    }

    /// A REPORT THROUGH THE DISCRETE RECEIVER LANDS THE STATE: the movement under way ends, the bar stands where
    /// the control was put, and the state is written once.
    func testAReportThroughTheDiscreteReceiverLandsTheState() throws {
        let (runtime, model) = mounted(bounded: false, barred: true, reporting: true)
        let run = try XCTUnwrap(model.$limit.motionChannel).move(to: 300)
        runtime.pump.turn()
        for _ in 0..<8 { frame(runtime) }
        let stamp = model.$limit.storage.stamp
        let attachment = try XCTUnwrap(try slider(runtime).driven[maximum], "the reporting slider's maximum")

        XCTAssertTrue(HostBoundary.report(.lanes([240]), through: attachment, origin: .user))
        XCTAssertEqual(model.limit, 240)
        XCTAssertEqual(model.$limit.storage.stamp, stamp + 1, "written once")

        runtime.pump.turn()
        frame(runtime)
        XCTAssertEqual(run.resultSoFar, .superseded, "what moved there ended")
        XCTAssertEqual(try bar(runtime).number(width), 240, "the bar stands where the control was put")
        for _ in 0..<6 { frame(runtime) }
        XCTAssertEqual(try bar(runtime).number(width), 240)
    }
}

/// The state the page shows, and which of its receivers stand.
@MainActor
private final class Model {
    @State var limit = 200.0
    @State var bounded: Bool
    @State var barred: Bool
    @State var reporting: Bool

    init(bounded: Bool = true, barred: Bool = false, reporting: Bool = false) {
        _bounded = State(wrappedValue: bounded)
        _barred = State(wrappedValue: barred)
        _reporting = State(wrappedValue: reporting)
    }
}

@MainActor private var held = Model()

private struct BoundedApplication: Application {
    var body: some Scene { WindowGroup { BoundedPage() } }
}

private struct BoundedPage: View {
    var body: some View {
        let model = held

        VStack {
            if model.bounded { Slider(0.5).maximum(model.$limit) }
            if model.reporting { Slider(0.5).setValue(RangeElementContract.maximum, on: model.$limit, as: .twoWay) }
            if model.barred { Rectangle().width(model.$limit).height(12) }
        }
        .motionLaw(.eased(.milliseconds(320), curve: .linear), for: model.$limit)
    }
}
