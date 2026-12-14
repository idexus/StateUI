// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
@testable import StateUITesting
import XCTest

private struct Unsaved: Error, CustomStringConvertible {
    let description = "the draft could not be read"
}

/// A draft its window keeps open while it is told to: a field, a switch saying whether the page keeps the window,
/// and a button closing the window through its session, which says what the close threw.
private struct DraftPage: View {
    @Environment(\.window) private var window
    @State private var draft = ""
    @State private var keepsOpen = true
    @State private var said = "nothing"

    var body: some View {
        VStack {
            TextField($draft).accessibilityIdentifier("draft")
            Toggle($keepsOpen).accessibilityIdentifier("keeps")
            Button("Close", policy: .ignoreWhileRunning) {
                do {
                    try await window.close()
                } catch WindowError.closeRefused {
                    said = "kept open"
                }
            }
            .accessibilityIdentifier("close")
            Text(said).accessibilityIdentifier("said")
        }
        .onWindowCloseRequested { !keepsOpen }
    }
}

/// A page nothing of which is asked.
private struct PlainPage: View {
    var body: some View { Text("plain").accessibilityIdentifier("plain") }
}

/// A page whose answer throws.
private struct ThrowingPage: View {
    var body: some View {
        Text("draft")
            .accessibilityIdentifier("draft")
            .onWindowCloseRequested { throw Unsaved() }
    }
}

/// A window asked to close - by its user, `requestClose()`, and by the page's own `window.close()`: a page that
/// refuses keeps it open with what it held, and the next request may be taken.
@MainActor
final class RequestCloseTests: XCTestCase {
    /// A program's close a page refuses throws `WindowError.closeRefused`, the page's state as it stood; once the
    /// page agrees, the same button closes the window.
    func testAProgramsCloseThePageRefusesKeepsItsState() async throws {
        let window = try await TestWindow(motionLaw: .none) { DraftPage() }
        try await window.element("draft").perform(.type("Ada"))

        try await window.element("close").perform(.activate)

        XCTAssertEqual(try window.element("said").value(TextElementContract.text), "kept open")
        XCTAssertEqual(try window.element("draft").value(TextElementContract.text), "Ada", "the draft survived")

        try await window.element("keeps").perform(.toggle)
        try await window.element("close").perform(.activate)

        XCTAssertThrowsError(try window.element("draft"), "the window closed, its views with it")
        try await window.close()
    }

    /// The user's request answers whether the window closed: refused, everything stands; taken, the window is
    /// closed as `close()` leaves it, and the next window opens.
    func testAUsersRequestAnswersWhetherTheWindowClosed() async throws {
        let window = try await TestWindow(motionLaw: .none) { DraftPage() }
        try await window.element("draft").perform(.type("Ada"))

        let refused = try await window.requestClose()

        XCTAssertFalse(refused)
        XCTAssertEqual(try window.element("draft").value(TextElementContract.text), "Ada")
        XCTAssertEqual(try window.element("said").value(TextElementContract.text), "nothing", "no program asked")

        try await window.element("keeps").perform(.toggle)
        let taken = try await window.requestClose()

        XCTAssertTrue(taken)
        XCTAssertFalse(window.isOpen, "closed as `close()` leaves it")
        XCTAssertThrowsError(try window.element("draft"))
        try await window.close()

        let next = try await TestWindow(motionLaw: .none) { PlainPage() }
        XCTAssertEqual(try next.element("plain").value(TextElementContract.text), "plain")
        try await next.close()
    }

    /// A window nothing in which is asked closes at its user's request, as it always has.
    func testAWindowThatIsNotAskedClosesAtItsUsersRequest() async throws {
        let window = try await TestWindow(motionLaw: .none) { PlainPage() }

        let taken = try await window.requestClose()

        XCTAssertTrue(taken)
        XCTAssertThrowsError(try window.element("plain"))
    }

    /// An answer that throws fails the request, by name, and the window stays open.
    func testAnAnswerThatThrowsFailsTheRequest() async throws {
        let window = try await TestWindow(motionLaw: .none) { ThrowingPage() }

        do {
            _ = try await window.requestClose()
            XCTFail("the request returned though the page's answer threw")
        } catch let failure as TestFailure {
            XCTAssertTrue(failure.description.contains("the draft could not be read"), failure.description)
            XCTAssertTrue(failure.description.contains("the request to close the window"), failure.description)
        }

        XCTAssertEqual(try window.element("draft").value(TextElementContract.text), "draft", "it stays open")
        try await window.close()
    }

    /// A window closed already has none to ask.
    func testAClosedWindowHasNoneToAsk() async throws {
        let window = try await TestWindow(motionLaw: .none) { PlainPage() }
        try await window.close()

        do {
            _ = try await window.requestClose()
            XCTFail("a closed window answered")
        } catch let failure as TestFailure {
            XCTAssertTrue(failure.description.contains("closed already"), failure.description)
        }
    }

    /// In a window a clock winds, the request is answered with no time passing.
    func testARequestInAWindowAClockWindsIsAnsweredAtOnce() async throws {
        let window = try await TestWindow(clock: TestClock()) { DraftPage() }

        let refused = try await window.requestClose()
        XCTAssertFalse(refused)

        try window.element("keeps").send(.toggle)
        try await window.flush()
        let taken = try await window.requestClose()
        XCTAssertTrue(taken)
    }
}
