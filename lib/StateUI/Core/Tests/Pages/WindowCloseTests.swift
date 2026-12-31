// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A window that is asked before it closes: its pages answer whether it may, once for every request made while they
// answer, whoever asks - its user, its own session, its scene's, the application's.

import Synchronization
import XCTest
@_spi(Host) @testable import StateUI

private extension WindowKind where Value == Void {
    static let note = WindowKind("note")
    static let plain = WindowKind("plain")
    static let stacked = WindowKind("stacked")
    static let tabbed = WindowKind("tabbed")
    static let sided = WindowKind("sided")
    static let closing = WindowKind("closing")
    static let leaving = WindowKind("leaving")
    static let saving = WindowKind("saving")
    static let twice = WindowKind("twice")
    static let giving = WindowKind("giving")
}

private struct Unsaved: Error, CustomStringConvertible {
    let description = "the draft could not be read"
}

/// What the asked pages answer, each by a name, and the order they were asked in.
@MainActor
private final class Answers {
    /// The names that refuse, those that throw, and those whose answer waits for `release`.
    var refusing: Set<String> = []
    var throwing: Set<String> = []
    var held: Set<String> = []

    private(set) var asked: [String] = []
    private var waiting: [String: [CheckedContinuation<Void, Never>]] = [:]

    func decide(_ name: String) async throws -> Bool {
        asked.append(name)
        if held.contains(name) {
            await withCheckedContinuation { waiting[name, default: []].append($0) }
        }
        if throwing.contains(name) { throw Unsaved() }
        return !refusing.contains(name)
    }

    /// Lets every answer of `name` that waits go on.
    func release(_ name: String) {
        held.remove(name)
        for each in waiting.removeValue(forKey: name) ?? [] { each.resume() }
    }
}

@MainActor private var answers = Answers()

/// Whether the leaving window still shows the page that is asked.
@MainActor
private final class Showing {
    @State var draft = true
    @State var closer = false
}

@MainActor private var showing = Showing()

/// A page counting with state of its own, which answers for its window by the window's key.
private struct Asking: View {
    @Environment(\.window) private var window
    @State private var count = 0

    var body: some View {
        VStack {
            Text("count \(count)")
            Button("more") { count += 1 }
            Button("close", policy: .cancelPrevious) { try await window.close() }
            if showing.closer {
                Button("leaving close", policy: .ignoreWhileRunning) { try await window.close() }
            }
        }
        .onWindowCloseRequested { [window] in try await answers.decide(window.key) }
    }
}

/// A window whose stack, standing where its page stands, answers for it.
private struct AskingStack: View {
    @State private var path: [Int] = []

    var body: some View {
        NavigationStack($path) {
            Text("root")
        } destination: { number in
            Text("\(number)")
        }
        .onWindowCloseRequested { try await answers.decide("stack") }
    }
}

/// A window whose tabs, standing where its page stands, answer for it.
private struct AskingTabs: View {
    var body: some View {
        TabView([0, 1]) { tab in Text("tab \(tab)") }
            .onWindowCloseRequested { try await answers.decide("tabs") }
    }
}

/// A window whose sidebar view, standing where its page stands, answers for it.
private struct AskingSidebar: View {
    var body: some View {
        SidebarView { Text("sidebar") } detail: { Text("detail") }
            .onWindowCloseRequested { try await answers.decide("sidebar") }
    }
}

/// A page that, asked whether its window may close, closes it itself.
private struct ClosingItself: View {
    @Environment(\.window) private var window

    var body: some View {
        Text("closing")
            .onWindowCloseRequested { [window] in
                _ = try await answers.decide("closing")
                try await window.close()
                return true
            }
    }
}

/// A page that is asked while it shows its draft, and another, never asked, once the draft is gone.
private struct Leaving: View {
    var body: some View {
        if showing.draft {
            Text("draft")
                .onWindowCloseRequested { try await answers.decide("draft") }
        } else {
            Text("gone")
        }
    }
}

/// What a page that saves before it closes came to: whether it saved, and what its own later close threw.
@MainActor
private final class Saving {
    var saved = false
    var finished = false
    var refused: WindowError?
}

@MainActor private var saving = Saving()

/// A page that refuses now, saves, and closes its window itself once saved - from a task its answer started.
private struct SavingFirst: View {
    @Environment(\.window) private var window

    var body: some View {
        Text("saving")
            .onWindowCloseRequested { [window] in
                guard !saving.saved else { return true }
                Task { @MainActor in
                    _ = try? await answers.decide("save")
                    saving.saved = true
                    do {
                        try await window.close()
                    } catch {
                        saving.refused = error as? WindowError
                    }
                    saving.finished = true
                }
                return false
            }
    }
}

/// A page whose answer gives its draft up as it agrees; what stands in its place asks nothing.
private struct GivingUp: View {
    var body: some View {
        if showing.draft {
            Text("draft").onWindowCloseRequested {
                guard try await answers.decide("giving up") else { return false }
                showing.draft = false
                // As an Apple host's turn: the render comes before whoever waits for this answer goes on.
                Task { @MainActor in _ = Renderer.shared.renderHost(baseline: 0) }
                return true
            }
        } else {
            Text("gone")
        }
    }
}

/// A page that answers twice: two answers written on one view.
private struct AnsweringTwice: View {
    var body: some View {
        // Its first answer goes with the draft; the second stays.
        let page = Text(showing.draft ? "twice" : "once")
        let first = showing.draft ? page.onWindowCloseRequested { try await answers.decide("first") } : page
        first.onWindowCloseRequested { try await answers.decide("second") }
    }
}

/// A desk: windows that are asked, notes that are asked, and windows that are not.
private struct DeskScene: Scene {
    var body: some Scene {
        WindowGroup { Asking() }
        WindowGroup(.note) { Asking() }
        Window(.plain) { Text("plain") }
        Window(.stacked) { AskingStack() }
        Window(.tabbed) { AskingTabs() }
        Window(.sided) { AskingSidebar() }
        Window(.closing) { ClosingItself() }
        Window(.leaving) { Leaving() }
        Window(.saving) { SavingFirst() }
        Window(.twice) { AnsweringTwice() }
        Window(.giving) { GivingUp() }
    }
}

private struct Desk: Application {
    var body: some Scene { DeskScene() }
}

@MainActor
final class WindowCloseTests: XCTestCase {
    private let main = StructuralKey.window(kind: nil, serial: 1)

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        answers = Answers()
        showing = Showing()
        saving = Saving()
        Renderer.shared.setApplication(Desk())
        _ = whole()
    }

    override func tearDown() async throws {
        OpenScenes.shared.reset()
        _ = Renderer.shared.takeActCalls()
    }

    private var application: ApplicationSession { StandardEnvironment.application }

    /// The whole tree as the renderer stands it now, which is what the asking reads.
    @discardableResult
    private func whole() -> HostPatch {
        Renderer.shared.renderHost(baseline: 0).root
    }

    private func desk() throws -> OpenScene {
        try XCTUnwrap(OpenScenes.shared.list.first)
    }

    private func session(_ key: String) throws -> WindowSession {
        try desk().windowSession(key)
    }

    private func texts(in patch: HostPatch) -> [String] {
        let own = patch.type == .text ? [patch.properties[.text]?.string].compactMap { $0 } : []
        return own + patch.children.flatMap { texts(in: $0) }
    }

    private func button(_ caption: String, in patch: HostPatch) -> Int32? {
        if patch.type == .button, patch.properties[.text] == .string(caption) {
            return patch.events?[.clicked].map(Int32.init)
        }
        return patch.children.lazy.compactMap { self.button(caption, in: $0) }.first
    }

    /// The window of `key` in a patch of the whole tree.
    private func window(_ key: String, in patch: HostPatch) -> HostPatch? {
        patch.children.flatMap(\.children).first { $0.id == .named(key) }
    }

    /// The handler a patch's element holds for `event`, as a host quotes it back.
    private func handler(_ event: EventKey, of patch: HostPatch?) throws -> Int32 {
        Int32(try XCTUnwrap(patch?.events?[event]))
    }

    /// Turns of the UI thread until `condition` holds, for a bounded while: a wait for the work, not for a time.
    private func waitUntil(_ what: String, _ condition: () -> Bool) async throws {
        let deadline = Date().addingTimeInterval(2)

        while !condition(), Date() < deadline {
            await settle(timeout: 0)
            try await Task.sleep(nanoseconds: 200_000)
        }
        XCTAssertTrue(condition(), "never came: \(what)")
    }

    private func refusal(_ call: () async throws -> Void) async -> WindowError? {
        do {
            try await call()
            return nil
        } catch {
            return error as? WindowError
        }
    }

    // MARK: - One window

    /// A window whose page refuses stays open, its page's state as it stood, and `close()` says it was refused;
    /// asked again, a page that agrees lets it close.
    func testARefusedCloseKeepsTheWindowAndItsStateAndTheNextMayBeTaken() async throws {
        XCTAssertTrue(HostBoundary.dispatch(try XCTUnwrap(button("more", in: whole()))))
        XCTAssertEqual(texts(in: whole()), ["count 1"])

        answers.refusing = [main]
        let refused = await refusal { try await self.session(self.main).close() }

        XCTAssertEqual(refused, .closeRefused)
        XCTAssertEqual(try desk().windows.map(\.key), [main])
        XCTAssertEqual(texts(in: whole()), ["count 1"], "the page's state survived the request")

        answers.refusing = []
        let taken = await refusal { try await self.session(self.main).close() }

        XCTAssertNil(taken)
        XCTAssertTrue(OpenScenes.shared.list.isEmpty)
        XCTAssertEqual(answers.asked, [main, main])
    }

    /// The asking carries nothing: what the last event left in the buffer is not its payload, and the page is
    /// asked all the same.
    func testTheAskingCarriesNothingOfTheLastEvent() async throws {
        EventBuffer.current = [.string("left by the last event")]
        answers.refusing = [main]

        let refused = await refusal { try await self.session(self.main).close() }

        XCTAssertEqual(refused, .closeRefused)
        XCTAssertEqual(answers.asked, [main])
    }

    /// A window nothing in which is asked closes at once, as it always has - before `close()` returns to a caller
    /// that never suspended.
    func testAWindowThatIsNotAskedClosesAtOnce() async throws {
        try await application.openWindow(.plain)
        whole()
        let plain = StructuralKey.window(kind: "plain", serial: 2)

        let closing = Task { @MainActor in try await self.session(plain).close() }
        await Task.yield()
        try await closing.value

        XCTAssertEqual(try desk().windows.map(\.key), [main])
        XCTAssertEqual(answers.asked, [])
    }

    /// Two requests made while the page answers are one question: both hear its one answer.
    func testTwoRequestsAtOnceAreAskedOnce() async throws {
        answers.held = [main]
        let session = try session(main)
        let first = Task { @MainActor in await self.refusal { try await session.close() } }
        let second = Task { @MainActor in await self.refusal { try await session.close() } }
        try await waitUntil("the page is asked") { answers.asked == [self.main] }
        for _ in 0..<8 { await settle(timeout: 0) }

        XCTAssertEqual(answers.asked, [main], "one question for the two")
        XCTAssertEqual(try desk().windows.map(\.key), [main], "nothing closes while it waits")

        answers.refusing = [main]
        answers.release(main)
        let said = [await first.value, await second.value]

        XCTAssertEqual(said, [.closeRefused, .closeRefused])
        XCTAssertEqual(answers.asked, [main])
        XCTAssertEqual(try desk().windows.map(\.key), [main])
    }

    /// A page that throws keeps its window open: the close is refused, and the error is reported as any handler's.
    func testADecisionThatThrowsKeepsTheWindowAndIsReported() async throws {
        HostBoundary.keepHandlerFailures()
        let mark = HostBoundary.runsBegun
        answers.throwing = [main]

        let refused = await refusal { try await self.session(self.main).close() }

        XCTAssertEqual(refused, .closeRefused)
        XCTAssertEqual(try desk().windows.map(\.key), [main])
        XCTAssertEqual(HostBoundary.takeHandlerFailures(since: mark), ["the draft could not be read"])
    }

    /// An arrangement standing where the window's page stands answers for the window as a page does - each of
    /// the three.
    func testAnArrangementWhereThePageStandsIsAsked() async throws {
        let arranged: [(kind: WindowKind<Void>, name: String)] = [
            (.stacked, "stack"), (.tabbed, "tabs"), (.sided, "sidebar"),
        ]
        for each in arranged { try await application.openWindow(each.kind) }
        whole()
        answers.refusing = Set(arranged.map(\.name))

        for (index, each) in arranged.enumerated() {
            let key = StructuralKey.window(kind: each.kind.key.name, serial: index + 2)
            let refused = await refusal { try await self.session(key).close() }

            XCTAssertEqual(refused, .closeRefused, each.name)
        }

        XCTAssertEqual(answers.asked, arranged.map(\.name))
        XCTAssertEqual(try desk().windows.count, 4)
    }

    /// A page that closes its own window from inside its answer is refused that close, and nothing hangs: the
    /// answer it gives decides.
    func testClosingFromInsideTheAnswerIsRefusedAndNothingHangs() async throws {
        try await application.openWindow(.closing)
        whole()
        let closing = StructuralKey.window(kind: "closing", serial: 2)

        var said: WindowError??
        Task { @MainActor in said = await self.refusal { try await self.session(closing).close() } }
        try await waitUntil("the close's answer") { said != nil }

        XCTAssertEqual(said, .closeRefused, "the page's own close threw, so its answer never came")
        XCTAssertEqual(answers.asked, ["closing"])
        XCTAssertEqual(try desk().windows.map(\.key), [main, closing])
    }

    /// A request whose run is superseded while the page answers closes the window all the same once the page
    /// agrees: the asking belongs to no requester's run, and the one that came after hears the same answer.
    func testARequestSupersededWhileThePageAnswersStillCloses() async throws {
        let close = try XCTUnwrap(button("close", in: whole()))
        answers.held = [main]

        XCTAssertTrue(HostBoundary.dispatch(close))
        try await waitUntil("the page is asked") { answers.asked == [self.main] }
        XCTAssertTrue(HostBoundary.dispatch(close), "the second press supersedes the first one's run")
        for _ in 0..<8 { await settle(timeout: 0) }

        answers.release(main)
        try await waitUntil("the close") { OpenScenes.shared.list.isEmpty }

        XCTAssertEqual(answers.asked, [main], "asked once")
    }

    /// A request whose own button leaves the page while the page answers closes the window once the page agrees:
    /// the asking, and the close it ends in, belong to no requester's run.
    func testARequestWhoseElementLeftStillClosesOnceThePageAgrees() async throws {
        showing.closer = true
        let close = try XCTUnwrap(button("leaving close", in: whole()))
        answers.held = [main]

        XCTAssertTrue(HostBoundary.dispatch(close))
        try await waitUntil("the page is asked") { answers.asked == [self.main] }
        showing.closer = false
        XCTAssertNil(button("leaving close", in: whole()), "the button left, its run superseded")

        answers.release(main)
        try await waitUntil("the close") { OpenScenes.shared.list.isEmpty }
    }

    /// AN ANSWER THAT TAKES ITS OWN VIEW AWAY AS IT AGREES STANDS: nothing is left there that was not asked.
    func testAnAnswerGivingItsOwnViewUpStillAgrees() async throws {
        try await application.openWindow(.giving)
        whole()
        let key = StructuralKey.window(kind: "giving", serial: 2)
        answers.held = ["giving up"]
        let closing = Task { @MainActor in await self.refusal { try await self.session(key).close() } }
        try await waitUntil("the page is asked") { answers.asked == ["giving up"] }

        answers.release("giving up")
        let said = await closing.value
        XCTAssertNil(said, "it answered true")
        XCTAssertFalse(showing.draft, "the render came between")
        XCTAssertEqual(try desk().windows.map(\.key), [main])
    }

    /// A page gone from its window before it answers gives no consent: what the window shows now was not asked.
    func testAPageGoneBeforeItAnswersGivesNoConsent() async throws {
        try await application.openWindow(.leaving)
        whole()
        let leaving = StructuralKey.window(kind: "leaving", serial: 2)
        answers.held = ["draft"]

        var said: WindowError??
        Task { @MainActor in said = await self.refusal { try await self.session(leaving).close() } }
        try await waitUntil("the page is asked") { answers.asked == ["draft"] }

        showing.draft = false
        XCTAssertEqual(texts(in: whole()).last, "gone")
        answers.release("draft")
        try await waitUntil("the close's answer") { said != nil }

        XCTAssertEqual(said, .closeRefused)
        XCTAssertEqual(try desk().windows.map(\.key), [main, leaving])
    }

    /// A page that refuses now and closes its window itself later - once it has saved, from a task its answer
    /// started - is not refused that close: the question it answered is over, and nothing is complained about.
    func testAPageMayCloseItsWindowOnceItsAnswerIsOver() async throws {
        try await application.openWindow(.saving)
        whole()
        let key = StructuralKey.window(kind: "saving", serial: 2)
        let heard = Mutex<[String]>([])
        Complaints.route { complaint in heard.withLock { $0.append(complaint.message) } }
        defer { Complaints.route(to: nil) }
        answers.held = ["save"]

        let refused = await refusal { try await self.session(key).close() }
        XCTAssertEqual(refused, .closeRefused, "it refuses now")
        try await waitUntil("the save begins") { answers.asked == ["save"] }

        answers.release("save")
        try await waitUntil("its own close") { saving.finished }

        XCTAssertNil(saving.refused, "the question it answered is over")
        XCTAssertEqual(try desk().windows.map(\.key), [main])
        XCTAssertEqual(heard.withLock { $0 }.filter { $0.contains("its own answer") }, [])
    }

    /// Two answers written on one view are asked one after the other, in the order written, and the first that
    /// refuses ends the asking.
    func testTwoAnswersOnOneViewAreAskedInTheOrderWritten() async throws {
        try await application.openWindow(.twice)
        whole()
        let key = StructuralKey.window(kind: "twice", serial: 2)
        answers.held = ["first"]

        var said: WindowError??
        Task { @MainActor in said = await self.refusal { try await self.session(key).close() } }
        try await waitUntil("the first is asked") { answers.asked.contains("first") }
        for _ in 0..<8 { await settle(timeout: 0) }
        XCTAssertEqual(answers.asked, ["first"], "the second waits for the first's answer")

        answers.refusing = ["first"]
        answers.release("first")
        try await waitUntil("the close's answer") { said != nil }
        XCTAssertEqual(said, .closeRefused)
        XCTAssertEqual(answers.asked, ["first"], "the first refused: the second is not asked")

        answers.refusing = []
        let taken = await refusal { try await self.session(key).close() }
        XCTAssertNil(taken)
        XCTAssertEqual(answers.asked, ["first", "first", "second"])
    }

    // MARK: - Its user's request

    /// The user's request, as the host raises it, asks the same pages: a refusal keeps the window, a consent
    /// takes it out of its scene - the tree closes it.
    func testTheUsersRequestIsAnsweredByTheSamePages() async throws {
        let asked = try handler(.closeRequested, of: window(main, in: whole()))

        let scene = try desk()
        answers.refusing = [main]
        XCTAssertTrue(HostBoundary.dispatch(asked))
        try await waitUntil("the refusal") { answers.asked == [self.main] && scene.closeQuestions.isEmpty }
        for _ in 0..<8 { await settle(timeout: 0) }
        XCTAssertEqual(scene.windows.map(\.key), [main])

        let session = try session(main)
        session.phase = .active
        answers.refusing = []
        XCTAssertTrue(HostBoundary.dispatch(asked))
        try await waitUntil("the close") { OpenScenes.shared.list.isEmpty }
        XCTAssertEqual(answers.asked, [main, main])
        XCTAssertEqual(session.phase, .background, "it heard it was going, as a window its user closes does")
    }

    /// The user's request and a program's, made while the page answers, are one question.
    func testTheUsersRequestAndAProgramsShareOneQuestion() async throws {
        let asked = try handler(.closeRequested, of: window(main, in: whole()))
        answers.held = [main]

        XCTAssertTrue(HostBoundary.dispatch(asked))
        let session = try session(main)
        let program = Task { @MainActor in await self.refusal { try await session.close() } }
        try await waitUntil("the page is asked") { answers.asked == [self.main] }
        for _ in 0..<8 { await settle(timeout: 0) }
        XCTAssertEqual(answers.asked, [main])

        answers.release(main)
        let said = await program.value
        try await waitUntil("the close") { OpenScenes.shared.list.isEmpty }

        XCTAssertNil(said)
        XCTAssertEqual(answers.asked, [main])
    }

    /// A window that goes while its question waits - its user closed it where nothing could be asked first - ends
    /// its waiters: the window is closed, as they asked, and the late answer closes nothing.
    func testAWindowGoneWhileItsQuestionWaitsEndsItsWaiters() async throws {
        try await application.openWindow(.note)
        let patch = whole()
        let note = StructuralKey.window(kind: "note", serial: 2)
        let closed = try handler(.windowClosed, of: patch.children[0])
        answers.held = [note]

        let session = try session(note)
        let waiter = Task { @MainActor in await self.refusal { try await session.close() } }
        try await waitUntil("the page is asked") { answers.asked == [note] }

        XCTAssertTrue(HostBoundary.dispatch(closed, payload: [.string(note)]))
        answers.refusing = [note]
        answers.release(note)
        let said = await waiter.value

        XCTAssertNil(said, "the window is closed, as the waiter asked")
        XCTAssertEqual(try desk().windows.map(\.key), [main])
    }

    // MARK: - Groups and scenes

    /// A group asked to close closes wholly or not at all: its windows are asked in the order they opened, the
    /// first refusal ends the asking, and none closed.
    func testAGroupClosesWhollyOrNotAtAll() async throws {
        try await application.openWindow(.note)
        try await application.openWindow(.note)
        try await application.openWindow(.note)
        whole()
        let notes = (2...4).map { StructuralKey.window(kind: "note", serial: $0) }
        answers.refusing = [notes[1]]

        let refused = await refusal { try await self.application.closeWindow(.note) }

        XCTAssertEqual(refused, .closeRefused)
        XCTAssertEqual(answers.asked, [notes[0], notes[1]], "asked in order, up to the first refusal")
        XCTAssertEqual(try desk().windows.map(\.key), [main] + notes, "no partial close")

        answers.refusing = []
        let taken = await refusal { try await self.application.closeWindow(.note) }

        XCTAssertNil(taken)
        XCTAssertEqual(try desk().windows.map(\.key), [main])
    }

    /// A scene asked to close asks every window of it first, and ends only when all agree.
    func testASceneClosesOnlyWhenEveryWindowAgrees() async throws {
        try await application.openWindow(.note)
        whole()
        let note = StructuralKey.window(kind: "note", serial: 2)
        let scene = try desk()
        answers.refusing = [note]

        let refused = await refusal { try await scene.session.close() }

        XCTAssertEqual(refused, .closeRefused)
        XCTAssertEqual(answers.asked, [main, note])
        XCTAssertEqual(scene.windows.map(\.key), [main, note])
        XCTAssertTrue(OpenScenes.shared.list.first === scene, "the scene stands")

        answers.refusing = []
        let taken = await refusal { try await scene.session.close() }

        XCTAssertNil(taken)
        XCTAssertTrue(OpenScenes.shared.list.isEmpty)
    }

    /// AN ANSWER WITHDRAWN AS IT IS GIVEN AGREES FOR NOBODY ELSE: the one after it, never asked, keeps the window.
    func testAWithdrawnFirstAnswerCannotConsentForTheSecond() async throws {
        try await application.openWindow(.twice)
        whole()
        let key = StructuralKey.window(kind: "twice", serial: 2)
        answers.held = ["first"]
        answers.refusing = ["second"]

        let closing = Task { @MainActor in
            await self.refusal { try await self.session(key).close() }
        }
        try await waitUntil("the first answer began") {
            answers.asked == ["first"]
        }

        showing.draft = false
        XCTAssertEqual(texts(in: whole()).last, "once")

        let scene = try desk()
        let remaining = Renderer.shared.closeAsked(
            scene: scene.key, window: key)
        XCTAssertEqual(remaining.map(\.count), [1])

        answers.release("first")
        let result = await closing.value

        XCTAssertEqual(result, .closeRefused,
                       "the remaining answer never consented")
        XCTAssertEqual(try desk().windows.map(\.key), [main, key],
                       "the unsaved draft lost its window")
    }

    /// NOR IS ONE THAT COMES AS ANOTHER IS GIVEN PASSED OVER: it stands before the one asked, and is asked by the next close.
    func testAnAnswerThatCameMeanwhileIsNotPassedOver() async throws {
        showing.draft = false
        try await application.openWindow(.twice)
        whole()
        let key = StructuralKey.window(kind: "twice", serial: 2)
        (answers.held, answers.refusing) = (["second"], ["first"])
        let closing = Task { @MainActor in await self.refusal { try await self.session(key).close() } }
        try await waitUntil("the only answer began") { answers.asked == ["second"] }

        showing.draft = true
        whole()
        answers.release("second")
        let result = await closing.value
        XCTAssertEqual(result, .closeRefused, "the answer that came was never asked")
        XCTAssertEqual(try desk().windows.map(\.key), [main, key])

        answers.refusing = []
        let next = await refusal { try await session(key).close() }
        XCTAssertNil(next)
        XCTAssertEqual(answers.asked, ["second", "first", "second"], "the next close asks both")
    }
}
