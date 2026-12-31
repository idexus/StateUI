// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A movement stopped mid-way stays where it stood: through the core and the host's channel, across the render
/// the stop's own handler causes and the frames after it.
@MainActor
final class StoppedMovementTests: XCTestCase {
    func testAColorChannelFadesWithoutTakingTheTransparentEndpointsRGB() throws {
        let (runtime, clock) = start()
        let channel = try XCTUnwrap(Stage.held.$wash.motionChannel)
        let law = MotionLaw.eased(.milliseconds(320), curve: .linear)
        let visible = try XCTUnwrap(Stage.held.$wash.channelSample?.value)
        func checkFade() throws {
            let sample = try XCTUnwrap(Stage.held.$wash.channelSample?.value)
            let alpha = Double(sample.light.alpha) / 255
            XCTAssertEqual(alpha, 0.5, accuracy: 0.06)
            XCTAssertEqual(sample, visible.opacity(alpha))
        }
        try channel.move(to: .transparent, law)
        turn(runtime, clock, to: 160)
        try checkFade()
        turn(runtime, clock, to: 352)
        XCTAssertEqual(Stage.held.$wash.channelSample?.value, .transparent)
        try channel.move(to: visible, law)
        turn(runtime, clock, to: 512)
        try checkFade()
        turn(runtime, clock, to: 704)
        XCTAssertEqual(Stage.held.$wash.channelSample?.value, visible)
    }

    /// A number stopped half-way stands at the half, and so does what the state answers.
    func testAStoppedNumberStaysWhereItStood() throws {
        let (runtime, clock) = start()

        try XCTUnwrap(Stage.held.$fade.motionChannel).move(to: 0, .eased(.milliseconds(1000), curve: .linear))
        turn(runtime, clock, to: 500)
        let stood = try XCTUnwrap(Stage.held.$fade.channelSample?.value)
        XCTAssertEqual(stood, 0.5, accuracy: 0.05, "half-way at half the time")

        try stop(runtime, clock) { try XCTUnwrap(Stage.held.$fade.motionChannel).stop() }

        let shown = try XCTUnwrap(Stage.held.$fade.channelSample?.value)
        XCTAssertEqual(shown, stood, accuracy: 0.02, "where it stood")
        XCTAssertEqual(Stage.held.fade, shown, accuracy: 0.001, "and the state answers it")
    }

    /// A themed color stopped half-way stands at the color it showed, across the render the stop's own handler
    /// causes - which lays a themed pair the state still kept.
    func testAStoppedColorStaysWhereItStood() throws {
        let (runtime, clock) = start()

        try XCTUnwrap(Stage.held.$wash.motionChannel).move(to: Stage.brand, .eased(.milliseconds(1000), curve: .linear))
        turn(runtime, clock, to: 500)
        try stop(runtime, clock, after: 16) { try XCTUnwrap(Stage.held.$wash.motionChannel).stop() }
        let stood = try XCTUnwrap(Stage.held.$wash.channelSample?.value)
        turn(runtime, clock, to: clock.time + 1500)

        XCTAssertEqual(Stage.held.$wash.channelSample?.value, stood, "where it stood")
        XCTAssertEqual(Stage.held.wash, stood, "and the state answers it")
    }

    /// A themed color sent somewhere is where the state answers it is going, the moment it is sent.
    func testAMovedColorAnswersWhereItIsGoing() throws {
        let (runtime, clock) = start()

        try XCTUnwrap(Stage.held.$wash.motionChannel).move(to: Stage.brand, .eased(.milliseconds(1000), curve: .linear))

        XCTAssertEqual(Stage.held.wash, Stage.brand, "the state answers where it is going")
        turn(runtime, clock, to: 1500)
        let arrived = try XCTUnwrap(Stage.held.$wash.channelSample?.value)
        XCTAssertEqual(lanes(arrived), lanes(Stage.brand), "and arrives there")
    }

    /// A color as the host draws it in the theme in force.
    private func lanes(_ color: Color) -> [UInt8] {
        ImageBytes.bytes(of: color.carried(in: .current))
    }

    /// The stage shown, with nothing moving yet, on a clock the test turns.
    private func start() -> (HostRuntime, TurnedClock) {
        Stage.held = Stage()
        StageApplication.register()
        let clock = TurnedClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        return (runtime, clock)
    }

    /// The display's frames every 16 ms up to `end`, each followed by a turn, as a host runs them.
    private func turn(_ runtime: HostRuntime, _ clock: TurnedClock, to end: Double) {
        while clock.time < end {
            clock.time += 16
            runtime.displayCycle.frame(now: clock.time)
            runtime.pump.turn()
        }
    }

    /// Stops as the Gallery's Stop does - the stop, then a write the body reads - and runs the frames after it.
    private func stop(
        _ runtime: HostRuntime, _ clock: TurnedClock, after: Double = 1500, _ stop: () throws -> Void
    ) rethrows {
        try stop()
        Stage.held.playing = false
        runtime.pump.turn()
        turn(runtime, clock, to: clock.time + after)
    }
}

/// A clock the test turns by hand.
@MainActor
private final class TurnedClock: FrameClock {
    var time = 0.0
    var held = false
    var onFrame: ((Double) -> Void)?
    lazy var now: () -> Double = { [unowned self] in time }
}

/// The states the stage wears, held by the test.
@MainActor
private struct Stage {
    static var held = Stage()

    static let accent = Color(light: Color(hex: 0x7C3AED), dark: Color(hex: 0xA78BFA))
    static let brand = Color(light: Color(hex: 0xEA580C), dark: Color(hex: 0xF05037))

    @State var fade = 1.0
    @State var wash = Stage.accent
    @State var playing = true
}

private struct StageApplication: Application {
    var body: some Scene {
        WindowGroup { StageView(fade: Stage.held.$fade, wash: Stage.held.$wash, playing: Stage.held.$playing) }
    }
}

/// A box whose opacity and color the states drive, under a caption that reads whether it plays.
private struct StageView: View {
    @Binding var fade: Double
    @Binding var wash: Color
    @Binding var playing: Bool

    var body: some View {
        VStack {
            Text(playing ? "playing" : "stopped")
            Rectangle()
                .fill(.white)
                .opacity($fade)
                .background($wash)
        }
    }
}
