// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@_spi(Host) import StateUIApple
@testable import StateUIAppKit
import XCTest

/// The acts the application calls on the host are performed and answered: a
/// caller never waits on an act nobody performs.
@MainActor
final class AppKitActsTests: XCTestCase {
    func testShareCancellationAndServiceFailureRemainDistinct() throws {
        XCTAssertEqual(try HostShare.failure(CocoaError(.userCancelled)).get(), .cancelled)
        XCTAssertThrowsError(try HostShare.failure(CocoaError(.fileWriteUnknown)).get())
    }

    /// Pumps until `done` holds - an act's answer resumes its handler, and the
    /// handler's write renders on the next pump.
    @MainActor
    private func settle(_ host: AppKitRuntime, until done: () -> Bool) {
        for _ in 0..<150 {
            guard !done() else { break }
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
            host.runtime.pump.turn()
        }
    }

    /// The wall clock the host reads is the civil one - the Gregorian calendar's day in the user's zone - whatever
    /// calendar the user reads days in.
    @MainActor
    func testTheLocalTimeIsTheGregorianDayInTheUsersZone() {
        let host = AppKitRuntime.running { Text("Clock") }
        defer { host.finish() }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = .current
        let read = host.actToolkit.localDateTime()
        let now = gregorian.dateComponents([.year, .month, .day], from: Date())
        XCTAssertEqual([read.date.year, read.date.month, read.date.day], [now.year, now.month, now.day])
    }

    /// The civil clock at an instant is the Gregorian day and time in the zone asked.
    func testTheCivilClockIsTheGregorianDayInTheZoneAsked() throws {
        let instant = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-11-09T12:30:15Z"))
        let tokyo = try XCTUnwrap(TimeZone(identifier: "Asia/Tokyo"))
        XCTAssertEqual(
            SystemFacts.localDateTime(at: instant, in: tokyo),
            LocalDateTime(
                date: LocalDate(year: 2026, month: 11, day: 9), time: LocalTime(hour: 21, minute: 30, second: 15)))
        XCTAssertEqual(SystemFacts.utcOffset(of: "Asia/Tokyo", on: LocalDate(year: 2026, month: 11, day: 9)), 540)
    }

    /// `focus` puts the keyboard on the handle's field and answers that it took
    /// it; `unfocus` takes it off; `hideOnScreenKeyboard` takes it off
    /// whatever holds it and answers whether anything did.
    @MainActor
    func testTheFocusActsReachTheWindowAndAnswer() throws {
        let host = AppKitRuntime.running { Focusing() }
        defer { host.finish() }
        let buttons = host.nativeViews(AppKitButtonView.self)
        let field = try XCTUnwrap(host.nativeViews(NSTextField.self).first { $0.isEditable })
        let answer = { host.nativeViews(AppKitTextView.self).last?.textForTesting.string }
        XCTAssertEqual(buttons.count, 3)

        buttons[0].clickForTesting()
        settle(host) { answer() == "took" }
        XCTAssertEqual(answer(), "took")
        XCTAssertNotNil(field.currentEditor(), "the field holds the keyboard")

        buttons[1].clickForTesting()
        settle(host) { answer() == "released" }
        XCTAssertEqual(answer(), "released")
        XCTAssertNil(field.currentEditor())

        buttons[0].clickForTesting()
        settle(host) { answer() == "took" }
        buttons[2].clickForTesting()
        settle(host) { answer() == "hid" }
        XCTAssertEqual(answer(), "hid")
        XCTAssertNil(field.currentEditor())

        buttons[2].clickForTesting()
        settle(host) { answer() == "nothing" }
        XCTAssertEqual(answer(), "nothing", "the keyboard was already down")
    }

    /// An act lands on the interface its handler changed: the pump renders
    /// before it acts, so a field enabled and focused in the same breath is
    /// enabled by the time the focus reaches it, and takes the keyboard.
    @MainActor
    func testAnActLandsOnTheInterfaceItsHandlerChanged() throws {
        let host = AppKitRuntime.running { EnablingAndFocusing() }
        defer { host.finish() }
        let button = try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first)
        let answer = { host.nativeViews(AppKitTextView.self).last?.textForTesting.string }

        button.clickForTesting()
        settle(host) { answer() != "-" }

        XCTAssertEqual(answer(), "took", "the focus reached the field before the render enabled it")
    }
}

/// A field three buttons act on through its handle, and what the last act answered.
private struct Focusing: View {
    @Environment(\.window) private var window
    @State private var name = ""
    @State private var answer = "-"
    @State private var field = Control<TextField>()

    var body: some View {
        VStack {
            TextField($name).control(field)
            Button("Focus", policy: .ignoreWhileRunning) { answer = try await field.focus() ? "took" : "refused" }
            Button("Unfocus", policy: .ignoreWhileRunning) {
                try await field.unfocus()
                answer = "released"
            }
            Button("Hide", policy: .ignoreWhileRunning) {
                answer = try await window.hideOnScreenKeyboard() ? "hid" : "nothing"
            }
            Text(answer)
        }
    }
}

/// A disabled field, and a button that enables it and focuses it in one breath.
private struct EnablingAndFocusing: View {
    @State private var name = ""
    @State private var enabled = false
    @State private var answer = "-"
    @State private var field = Control<TextField>()

    var body: some View {
        VStack {
            TextField($name).control(field).isEnabled(enabled)
            Button("Enable and focus", policy: .ignoreWhileRunning) {
                enabled = true
                answer = try await field.focus() ? "took" : "refused"
            }
            Text(answer)
        }
    }
}
#endif
