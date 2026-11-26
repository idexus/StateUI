// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

/// A movement a page commands through a state's channel, under a clock the test winds: it travels only as the
/// clock is advanced, and the page hears each of the ways it can end.
@MainActor
final class CommandedMovementTests: XCTestCase {
    /// HALF-WAY THE VIEW STANDS HALF-WAY, AND AT ITS TIME THE MOVEMENT REACHED ITS DESTINATION.
    func testAMovementReachesItsDestinationAsTheClockIsWound() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { FadingPage() }
        let card = try window.element("card")
        XCTAssertEqual(try card.presentation().opacity, 1)

        try window.element("card.fade").send(.activate)
        try await clock.advance(by: .milliseconds(100))
        XCTAssertEqual(try card.presentation().opacity, 0.6, accuracy: 0.01, "half-way from 1 to 0.2")
        XCTAssertEqual(try window.element("card.said").value(TextElementContract.text), "")

        try await clock.advance(by: .milliseconds(150))
        XCTAssertEqual(try card.presentation().opacity, 0.2, accuracy: 0.001)
        XCTAssertEqual(try window.element("card.said").value(TextElementContract.text), "reached")
        try await window.close()
    }

    /// A LATER COMMAND SUPERSEDES THE MOVEMENT UNDER WAY, from where the view stands.
    func testALaterCommandSupersedesTheOneUnderWay() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { FadingPage() }

        try window.element("card.fade").send(.activate)
        try await clock.advance(by: .milliseconds(100))
        try window.element("card.show").send(.activate)
        try await clock.advance(by: .milliseconds(20))

        XCTAssertEqual(try window.element("card.said").value(TextElementContract.text), "superseded")
        try await clock.advance(by: .milliseconds(300))
        XCTAssertEqual(try window.element("card").presentation().opacity, 1, accuracy: 0.001)
        try await window.close()
    }

    /// A MOVEMENT STOPPED STANDS WHERE THE VIEW SHOWED IT.
    func testAMovementStoppedStandsWhereItWasShown() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { FadingPage() }

        try window.element("card.fade").send(.activate)
        try await clock.advance(by: .milliseconds(100))
        try window.element("card.stop").send(.activate)
        try await clock.advance(by: .milliseconds(300))

        XCTAssertEqual(try window.element("card.said").value(TextElementContract.text), "stopped")
        XCTAssertEqual(try window.element("card").presentation().opacity, 0.6, accuracy: 0.05)
        try await window.close()
    }

    /// THE LAST VIEW SHOWING THE STATE TAKEN OFF THE PAGE ENDS ITS MOVEMENT DETACHED.
    func testTheViewTakenOffThePageEndsItsMovementDetached() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { FadingPage() }

        try window.element("card.fade").send(.activate)
        try await clock.advance(by: .milliseconds(100))
        try window.element("card.hide").send(.activate)
        try await clock.advance(by: .milliseconds(20))

        XCTAssertEqual(try window.element("card.said").value(TextElementContract.text), "detached")
        try await window.close()
    }
}

extension CommandedMovementTests {
    /// A DESCRIBED CHANGE TRAVELS AS THE CLOCK IS WOUND TOO: under the view's own motion, half-way it stands
    /// half-way, with no command and no state behind the property.
    func testADescribedChangeTravelsAsTheClockIsWound() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { DescribedPage() }
        let card = try window.element("card")
        XCTAssertEqual(try card.presentation().opacity, 1)

        try window.element("card.fade").send(.activate)
        try await clock.advance(by: .milliseconds(100))
        XCTAssertEqual(try card.presentation().opacity, 0.6, accuracy: 0.01, "half-way from 1 to 0.2")

        try await clock.advance(by: .milliseconds(150))
        XCTAssertEqual(try card.presentation().opacity, 0.2, accuracy: 0.001)
        try await window.close()
    }
}

extension CommandedMovementTests {
    /// A CAPTION PULSED THROUGH ITS CHANNEL WHILE A BUTTON'S SCALE CROSSES BY ITS STYLE: sent in one handler, each
    /// travels its own way - the caption out and back as its movements are awaited, the button into its
    /// disabled look and out of it - and neither takes the other's.
    func testACaptionIsPulsedWhileAButtonsStyleCrosses() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { PulsingPage() }
        let (caption, save) = (try window.element("caption"), try window.element("save"))

        try window.element("pulse").send(.activate)
        try await clock.advance(by: .milliseconds(100))
        XCTAssertEqual(try caption.presentation().opacity, 0.6, accuracy: 0.01, "half-way out")
        XCTAssertEqual(try save.presentation().scaleX, 0.9, accuracy: 0.01, "half-way into its disabled look")

        try await clock.advance(by: .milliseconds(100))
        XCTAssertEqual(try caption.presentation().opacity, 0.2, accuracy: 0.01, "out, as its movement is answered")
        XCTAssertEqual(try save.presentation().scaleX, 0.8, accuracy: 0.01, "the style's scale arrived with it")

        try await clock.advance(by: .milliseconds(100))
        XCTAssertEqual(try caption.presentation().opacity, 0.6, accuracy: 0.02, "half-way back")
        XCTAssertEqual(try save.presentation().scaleX, 0.9, accuracy: 0.02, "the scale taken away travels back")

        try await clock.advance(by: .milliseconds(150))
        XCTAssertEqual(try caption.presentation().opacity, 1, accuracy: 0.001)
        XCTAssertEqual(try save.presentation().scaleX, 1, accuracy: 0.001)
        XCTAssertEqual(try window.element("said").value(TextElementContract.text), "reached, reached")
        try await window.close()
    }
}

/// A caption whose opacity is a state, pulsed out and back through its channel by a button that, for as long,
/// disables another - whose style says a smaller scale while it is disabled.
private struct PulsingPage: View {
    @State private var flash = 1.0
    @State private var busy = false
    @State private var said = ""

    var body: some View {
        let glide = MotionLaw.eased(.milliseconds(200), curve: .linear)

        VStack {
            Text("Saved").opacity($flash).accessibilityIdentifier("caption")
            Button("Save")
                .isEnabled(!busy)
                .controlState(.disabled) { $0.scale(0.8) }
                .motionLaw(glide)
                .accessibilityIdentifier("save")
            Text(said).accessibilityIdentifier("said")
            Button("Pulse")
                .accessibilityIdentifier("pulse")
                .onClicked(policy: .ignoreWhileRunning) {
                    guard let channel = $flash.motionChannel else { return }
                    busy = true
                    let out = try await channel.move(to: 0.2, glide).result()
                    busy = false
                    let back = try await channel.move(to: 1, glide).result()
                    said = [out, back].map { if case .reached = $0 { "reached" } else { "\($0)" } }
                        .joined(separator: ", ")
                }
        }
    }
}

/// A card whose opacity its page describes, changed by a button under the card's own motion.
private struct DescribedPage: View {
    @State private var faded = false

    var body: some View {
        VStack {
            Rectangle()
                .opacity(faded ? 0.2 : 1)
                .motionLaw(.eased(.milliseconds(200), curve: .linear))
                .accessibilityIdentifier("card")
            Button("Fade")
                .accessibilityIdentifier("card.fade")
                .onClicked { faded = true }
        }
    }
}

/// A card whose opacity is a state, which a button sends to 0.2 over 200 milliseconds, linearly, through its
/// channel - and what the movement said as it ended.
private struct FadingPage: View {
    @State private var said = ""
    @State private var shown = true
    @State private var fade = 1.0

    var body: some View {
        VStack {
            if shown {
                Rectangle()
                    .opacity($fade)
                    .accessibilityIdentifier("card")
            }
            Text(said).accessibilityIdentifier("card.said")
            Button("Fade")
                .accessibilityIdentifier("card.fade")
                .onClicked(policy: .ignoreWhileRunning) {
                    guard let channel = $fade.motionChannel else { return }
                    let result = try await channel.move(to: 0.2, .eased(.milliseconds(200), curve: .linear)).result()
                    said = switch result {
                    case .reached: "reached"
                    case .superseded: "superseded"
                    case .stopped: "stopped"
                    case .detached: "detached"
                    case .notStarted: "not started"
                    }
                }
            Button("Show")
                .accessibilityIdentifier("card.show")
                .onClicked { try $fade.motionChannel?.move(to: 1, .eased(.milliseconds(200), curve: .linear)) }
            Button("Stop")
                .accessibilityIdentifier("card.stop")
                .onClicked { try $fade.motionChannel?.stop() }
            Button("Hide")
                .accessibilityIdentifier("card.hide")
                .onClicked { shown = false }
        }
    }
}
