// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A movement sent through an aim to a property a state drives, through the real display cycle: every view showing
/// the state travels with the one aimed at, and the movement the aim answered ends as the shared one does.
@MainActor
final class BoundMovementCycleTests: XCTestCase {
    private let clock = WoundClock()
    private let width = VisualElementContract.width.token

    private func mounted() throws -> (runtime: HostRuntime, model: Model, slider: MountedElement, bar: MountedElement) {
        let model = Model()
        held = model
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        Renderer.shared.setApplication(AimedBarApplication())
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()

        let root = try XCTUnwrap(runtime.tree.root)
        return (runtime, model, try XCTUnwrap(root.first(type: .slider)), try XCTUnwrap(root.first(type: .rectangle)))
    }

    private func frame(_ runtime: HostRuntime) {
        clock.time += 16
        runtime.displayCycle.frame(now: clock.time)
        runtime.pump.turn()
    }

    /// THE THUMB GOES WITH THE BAR THE AIM STANDS ON, AND THE RESULT IS THE SHARED MOVEMENT'S: one channel, the
    /// binding's rule of 320 milliseconds - the call named no motion - and `.reached(.animated)` as both arrive.
    func testTheThumbGoesWithTheBarMovedThroughItsAim() throws {
        let (runtime, model, slider, bar) = try mounted()

        let run = try model.bar.move(\.width, to: 260)
        XCTAssertEqual(model.width, 260, "the state holds the destination at once")
        runtime.pump.turn()
        for _ in 0..<10 {
            frame(runtime)
            XCTAssertEqual(bar.number(width), slider.number(.value), "the thumb and the bar parted")
        }
        let half = try XCTUnwrap(slider.number(.value))
        XCTAssertEqual(half, 140 + 120 * 0.5, accuracy: 8, "half the rule's 320 milliseconds on: \(half)")
        XCTAssertNil(run.outcome, "under way")
        XCTAssertEqual(runtime.stateChannels.count, 1, "a second road for the bar")

        for _ in 0..<20 { frame(runtime) }
        XCTAssertEqual(bar.number(width), 260)
        XCTAssertEqual(slider.number(.value), 260)
        XCTAssertEqual(run.outcome, .reached(.animated))
    }

    /// A STOP THROUGH THE AIM STOPS EVERY VIEW OF THE STATE WHERE IT STANDS: the movement ends `.stopped`, and the
    /// state takes the value they stopped at.
    func testAStopThroughTheAimStopsEveryViewOfTheState() throws {
        let (runtime, model, slider, bar) = try mounted()
        let run = try model.bar.move(\.width, to: 260)
        runtime.pump.turn()
        for _ in 0..<8 { frame(runtime) }

        try model.bar.stop(\.width)
        runtime.pump.turn()
        frame(runtime)
        let stood = try XCTUnwrap(bar.number(width))

        XCTAssertEqual(run.outcome, .stopped)
        XCTAssertTrue(stood > 140 && stood < 260, "stopped on the way: \(stood)")
        XCTAssertEqual(slider.number(.value), stood, "the thumb stands with the bar")
        for _ in 0..<10 { frame(runtime) }
        XCTAssertEqual(bar.number(width), stood, "and neither goes on")
        XCTAssertEqual(model.width, stood, "the state takes where they stopped")
    }
}

/// The state the page shows and the aim on its bar.
@MainActor
private final class Model {
    @State var width = 140.0

    let bar = Aim(Rectangle.self)
}

@MainActor private var held = Model()

private struct AimedBarApplication: Application {
    var body: some Scene { WindowGroup { AimedBarPage() } }
}

private struct AimedBarPage: View {
    var body: some View {
        let model = held

        VStack {
            Slider(model.$width).minimum(100).maximum(300)
            Rectangle().width(model.$width).height(12).motion(.eased(.milliseconds(40))).aim(model.bar)
        }
        .motion(.eased(.milliseconds(320), curve: .linear), for: model.$width)
    }
}
