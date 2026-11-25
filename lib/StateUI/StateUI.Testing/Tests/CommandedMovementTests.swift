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

/// A card whose opacity its page describes, changed by a button under the card's own motion.
private struct DescribedPage: View {
    @State private var faded = false

    var body: some View {
        VStack {
            Rectangle()
                .opacity(faded ? 0.2 : 1)
                .motion(.eased(.milliseconds(200), curve: .linear))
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
