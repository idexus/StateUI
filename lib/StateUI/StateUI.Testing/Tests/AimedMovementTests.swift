// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

/// A movement a page sends to one of its views through an aim, under a clock the test winds: it travels only as
/// the clock is advanced, and the page hears each of the ways it can end.
@MainActor
final class AimedMovementTests: XCTestCase {
    /// HALF-WAY THE VIEW STANDS HALF-WAY, AND AT ITS TIME THE MOVEMENT REACHED ITS TARGET.
    func testAMovementReachesItsTargetAsTheClockIsWound() async throws {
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

    /// A LATER MOVEMENT OF THE PROPERTY SUPERSEDES THE ONE UNDER WAY, from where the view stands.
    func testALaterMovementSupersedesTheOneUnderWay() async throws {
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

    /// A VIEW TAKEN OFF THE PAGE ENDS ITS MOVEMENT DETACHED.
    func testAViewTakenOffThePageEndsItsMovementDetached() async throws {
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

/// A card a button fades through its aim over 200 milliseconds, linearly, and what the movement said as it ended.
private struct FadingPage: View {
    @State private var said = ""
    @State private var shown = true
    @Aim(Rectangle.self) private var card

    var body: some View {
        VStack {
            if shown {
                Rectangle()
                    .opacity(1)
                    .aim(card)
                    .accessibilityIdentifier("card")
            }
            Text(said).accessibilityIdentifier("card.said")
            Button("Fade")
                .accessibilityIdentifier("card.fade")
                .onClicked(policy: .ignoreWhileRunning) {
                    let result = try await card.move(\.opacity, to: 0.2, .eased(.milliseconds(200), curve: .linear)).result()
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
                .onClicked { try card.move(\.opacity, to: 1, .eased(.milliseconds(200), curve: .linear)) }
            Button("Stop")
                .accessibilityIdentifier("card.stop")
                .onClicked { try card.stop(\.opacity) }
            Button("Hide")
                .accessibilityIdentifier("card.hide")
                .onClicked { shown = false }
        }
    }
}
