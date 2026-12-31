// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import Synchronization
@testable import StateUITesting
import XCTest

/// An error a handler throws and nobody catches fails the act that raised the handler: `perform(_:)` where it
/// waited, the flush or the clock's advance after a `send(_:)`. It is said once. The page's own work - its
/// appearing, a service, its farewell - is no act's, and fails none.
@MainActor
final class HandlerFailureTests: XCTestCase {
    func testDiagnosticsBelongToTheirWindowBeforeDeduplication() async throws {
        for _ in 1...2 {
            let window = try await TestWindow(motionLaw: .none) {
                SearchField("").collapses(.always)
            }
            XCTAssertThrowsError(try window.expectComplaint(.emptyViewport))
            try window.expectComplaint(.unsupportedContext)
            XCTAssertTrue(window.complaints.contains { $0.code == .unsupportedContext })
            XCTAssertThrowsError(try window.expectComplaint(.unsupportedContext))
            try await window.close()
        }
        let clean = try await TestWindow { Text("Clean") }
        XCTAssertFalse(clean.complaints.contains { $0.code == .unsupportedContext })
        try await clean.close()
    }

    func testAMenusAdditionalContextIsReportedToItsWindow() async throws {
        let window = try await TestWindow(motionLaw: .none) {
            Menu("Share") { Button("Mail") {} }
                .contextMenu { Button("Pin") {} }
        }
        XCTAssertTrue(try window.expectComplaint(.unsupportedContext).message.contains("Menu"))
        try await window.close()
    }

    func testAnUnexpectedRefusalFailsClose() async throws {
        let window = try await TestWindow { SearchField("").collapses(.always) }
        XCTAssertFalse(window.complaints.isEmpty)
        await assertFails("UNSUPPORTED_CONTEXT") { try await window.close() }
    }

    func testPageFailuresSurviveASeparateActionAndClosing() async throws {
        let window = try await TestWindow(motionLaw: .none) {
            Button("Fail") { throw Refused() }.accessibilityIdentifier("fail")
                .onAppearing { throw Refused() }
                .onDestroying { throw Refused() }
        }
        await assertFails("the draft could not be saved") { try await window.element("fail").perform(.activate) }
        XCTAssertThrowsError(try window.checkForUnhandledErrors()) {
            XCTAssertEqual(($0 as? TestFailure)?.code, .handlerFailed)
        }
        try window.checkForUnhandledErrors()
        await assertFails("the draft could not be saved") { try await window.close() }
        let next = try await TestWindow { Text("Clean") }
        try next.checkForUnhandledErrors()
        try window.checkForUnhandledErrors()
        try await next.close()
    }

    func testAnActionThatThrowsFailsTheAct() async throws {
        let window = try await TestWindow(motionLaw: .none) { SavePage(heard: Heard()) }

        do {
            try await window.element("save").perform(.activate)
            XCTFail("the act returned though its action threw")
        } catch let failure as TestFailure {
            let said = failure.description
            XCTAssertTrue(said.contains("the draft could not be saved"), said)
            XCTAssertTrue(said.contains("\"save\""), said)
            XCTAssertTrue(said.contains("activate"), said)
        }
        try await window.close()
    }

    /// An action that throws after it waited is still its act's: the act waits for the run, and fails by it.
    func testAnActionThatThrowsAfterAnAwaitFailsTheAct() async throws {
        let window = try await TestWindow(motionLaw: .none) { SavePage(heard: Heard()) }

        await assertFails("the draft could not be saved") { try await window.element("slow").perform(.activate) }
        try await window.close()
    }

    /// What the action wrote raised another handler, which threw: the act began that run too.
    func testAHandlerTheActionsWriteRaisedFailsTheAct() async throws {
        let window = try await TestWindow(motionLaw: .none) { WritingPage() }

        await assertFails("the draft could not be saved") { try await window.element("write").perform(.activate) }
        try await window.close()
    }

    func testAnActionThatThrowsFailsTheFlushAfterItsSend() async throws {
        let window = try await TestWindow(clock: TestClock()) { SavePage(heard: Heard()) }

        try window.element("save").send(.activate)
        await assertFails("the draft could not be saved") { try await window.flush() }
        try await window.flush()
        try await window.close()
    }

    func testAnActionThatThrowsFailsTheClocksAdvanceAfterItsSend() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { SavePage(heard: Heard()) }

        try window.element("save").send(.activate)
        await assertFails("the draft could not be saved") { try await clock.advance(by: .milliseconds(16)) }
        try await window.close()
    }

    /// A question a test's window answers nobody: the action asking it throws, and the act says so.
    func testAQuestionNobodyAnswersFailsTheAct() async throws {
        let window = try await TestWindow(motionLaw: .none) { QuestionPage() }

        await assertFails("a test's window performs no act, and `Application.confirm` asks for one") {
            try await window.element("delete").perform(.activate)
        }
        try await window.close()
    }

    func testAnErrorTheActionCatchesFailsNothing() async throws {
        let heard = Heard()
        let window = try await TestWindow(motionLaw: .none) { SavePage(heard: heard) }

        try await window.element("careful").perform(.activate)

        XCTAssertEqual(heard.caught, 1)
        try await window.close()
    }

    func testTheActAfterAFailureRuns() async throws {
        let heard = Heard()
        let window = try await TestWindow(motionLaw: .none) { SavePage(heard: heard) }

        await assertFails("the draft could not be saved") { try await window.element("save").perform(.activate) }
        try await window.element("count").perform(.activate)

        XCTAssertEqual(heard.counted, 1)
        try await window.close()
    }

    func testAnOpeningFailureIsRoutedAndThePageRemainsUsable() async throws {
        struct Opening: Error, CustomStringConvertible {
            let description = "Opening failed for this test window"
        }
        let routed = Mutex<[Complaint]>([])
        Complaints.route { complaint in
            if complaint.message == Opening().description { routed.withLock { $0.append(complaint) } }
        }
        defer { Complaints.route(to: nil) }

        for _ in 1...2 {
            let heard = Heard()
            let window = try await TestWindow(motionLaw: .none) {
                Button("Count") { heard.counted += 1 }.accessibilityIdentifier("count")
                    .onCreated { throw Opening() }
            }
            let errors = window.complaints.filter { $0.message == Opening().description }
            XCTAssertEqual(errors.compactMap { $0.code }, [.handlerFailed])
            try await window.element("count").perform(.activate)
            XCTAssertEqual(heard.counted, 1)
            XCTAssertThrowsError(try window.checkForUnhandledErrors())
            try window.checkForUnhandledErrors()
            try await window.close()
        }
        XCTAssertEqual(routed.withLock { $0.compactMap { $0.code } }, [.handlerFailed])
    }

    /// The page's appearing is the page's own work: only close reports its outstanding error.
    func testAnUnhandledAppearanceErrorFailsCloseOnce() async throws {
        let heard = Heard()
        let window = try await TestWindow(motionLaw: .none) {
            Button("Count") { heard.counted += 1 }
                .accessibilityIdentifier("count")
                .onAppearing { throw Refused() }
        }

        try await window.element("count").perform(.activate)
        try await window.flush()

        XCTAssertEqual(heard.counted, 1)
        await assertFails("the draft could not be saved") { try await window.close() }
        try await window.close()
    }

    /// A service the page began as it appeared throws while an act waits: the act began no such run, and passes.
    func testAnErrorOfThePagesServiceFailsNoAct() async throws {
        let (heard, latch) = (Heard(), Latch())
        heard.serves = true
        let window = try await TestWindow(motionLaw: .none) { ServicePage(heard: heard, latch: latch) }

        // The act opens the door and is under way until the service has passed it, however late it comes.
        try await window.element("meet").perform(.activate)

        XCTAssertTrue(latch.passed, "the service threw while the act waited")
        XCTAssertEqual(window.complaints.filter { $0.code == .handlerFailed }.count, 1)
        XCTAssertThrowsError(try window.checkForUnhandledErrors())
        try window.checkForUnhandledErrors()
        XCTAssertEqual(heard.counted, 1)
        try await window.close()
    }

    func testAnUnhandledFarewellErrorFailsCloseOnce() async throws {
        let window = try await TestWindow(motionLaw: .none) { Text("page").onDestroying { throw Refused() } }

        await assertFails("the draft could not be saved") { try await window.close() }
        try await window.close()
        XCTAssertEqual(window.complaints.filter { $0.code == .handlerFailed }.count, 1)
    }

    /// What an earlier window's act threw is no later window's: its run began before every mark of the later one.
    func testALaterWindowHearsNothingOfWhatAnEarlierOnesActThrew() async throws {
        let latch = Latch()
        let old = try await TestWindow(motionLaw: .none) { ServicePage(heard: Heard(), latch: latch) }
        try old.element("wait").send(.activate)
        try await old.flush()
        latch.open()

        let heard = Heard()
        await assertFails("the draft could not be saved") { try await old.close() }
        let next = try await TestWindow(motionLaw: .none) { SavePage(heard: heard) }
        try await next.element("count").perform(.activate)

        XCTAssertTrue(latch.passed, "the earlier act's action threw")
        XCTAssertEqual(heard.counted, 1)
        try await next.close()
        withExtendedLifetime(old) {}
    }

    /// Runs `work`, which must fail as a test fails, saying `words`.
    private func assertFails(
        _ words: String, _ work: () async throws -> Void, file: StaticString = #filePath, line: UInt = #line
    ) async {
        do {
            try await work()
            XCTFail("nothing failed", file: file, line: line)
        } catch let failure as TestFailure {
            XCTAssertTrue(failure.description.contains(words), failure.description, file: file, line: line)
        } catch {
            XCTFail("failed as no test's failure: \(error)", file: file, line: line)
        }
    }
}

private struct Refused: Error, CustomStringConvertible {
    let description = "the draft could not be saved"
}

@MainActor
private final class Heard {
    var counted = 0
    var caught = 0
    /// Whether the page's own service waits at the latch.
    var serves = false
}

/// A door the test opens: what waits at it goes on then, and says it passed. It opens late on purpose - what
/// waited comes back in another thread's time, as on a busy machine - so a test that reads too early fails.
@MainActor
private final class Latch {
    private var waiting: CheckedContinuation<Void, Never>?
    private var met: CheckedContinuation<Void, Never>?
    private var isOpen = false
    private(set) var passed = false

    func wait() async {
        if !isOpen { await withCheckedContinuation { waiting = $0 } }
        passed = true
        met?.resume()
        met = nil
    }

    func open() {
        isOpen = true
        guard let waiting else { return }
        self.waiting = nil
        Task.detached {
            try? await Task.sleep(for: .milliseconds(20))
            waiting.resume()
        }
    }

    /// Goes on once what waited at the door has passed it.
    func whenPassed() async {
        if !passed { await withCheckedContinuation { met = $0 } }
    }
}

private struct SavePage: View {
    let heard: Heard

    var body: some View {
        VStack {
            Button("Save") { throw Refused() }.accessibilityIdentifier("save")
            Button("Count") { heard.counted += 1 }.accessibilityIdentifier("count")
            Button("Careful", action: careful).accessibilityIdentifier("careful")
            Button("Slow", policy: .ignoreWhileRunning, action: slow).accessibilityIdentifier("slow")
        }
    }

    private func slow() async throws {
        await Task.yield()
        throw Refused()
    }

    private func careful() {
        do { throw Refused() } catch { heard.caught += 1 }
    }
}

private struct WritingPage: View {
    @State private var written = 0

    var body: some View {
        Button("Write") { written += 1 }
            .accessibilityIdentifier("write")
            .onChanged(written) { throw Refused() }
    }
}

private struct QuestionPage: View {
    @Environment(\.window) private var window

    var body: some View {
        Button("Delete", policy: .ignoreWhileRunning) { _ = try await window.confirm("Delete draft?") }
            .accessibilityIdentifier("delete")
    }
}

/// A page whose "wait" button's action waits at the latch and throws - as its own service does, begun as it
/// appears, where `heard.serves`; its "meet" button opens the latch and waits for what stood at it.
private struct ServicePage: View {
    let heard: Heard
    let latch: Latch

    var body: some View {
        VStack {
            Button("Count") { heard.counted += 1 }.accessibilityIdentifier("count")
            Button("Wait", policy: .ignoreWhileRunning, action: refuse).accessibilityIdentifier("wait")
            Button("Meet", policy: .ignoreWhileRunning, action: meet).accessibilityIdentifier("meet")
        }
        .onAppearing(policy: .runConcurrently) { if heard.serves { try await refuse() } }
    }

    /// Opens the door and waits for what stood at it: the service throws while this act is under way.
    private func meet() async {
        heard.counted += 1
        latch.open()
        await latch.whenPassed()
    }

    private func refuse() async throws {
        await latch.wait()
        throw Refused()
    }
}
