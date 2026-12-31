// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A toolkit the tests answer for: what each act asked of it, and what it answers.
@MainActor
private final class Toolkit: ActToolkit {
    let host = "Test"
    var zones: [String: Int] = ["Europe/Warsaw": 120]
    var windowToAsk = true
    /// The window a question asks in.
    var window = HostActPerformerTests.window
    var shown: [(question: HostQuestion, answered: (Result<HostQuestion.Given, ActFailure>) -> Void)] = []
    /// The window each question was asked over, in turn; nil for the window the user is in.
    var over: [MountedElement?] = []
    /// The window each keyboard taken down was in, in turn; nil for the window the user is in.
    var keyboards: [MountedElement?] = []
    var announced: [String] = []
    var clipboard: String?
    var pendingWrite: ((Result<Void, ActFailure>) -> Void)?
    var holdWrite = false
    var shares: [(shared: HostShare, answered: (Result<ShareResult, ActFailure>) -> Void)] = []
    var themes: [Theme?] = []
    var accents: [Color?] = []
    var takesAccent = true
    var focusable: Set<ElementID> = []
    var kept: [ActKey] = []
    var own: Set<ActKey> = []
    var registered: Set<ActKey> = []
    var logged: [String] = []

    func localDateTime() -> LocalDateTime {
        LocalDateTime(
            date: LocalDate(year: 2026, month: 11, day: 1), time: LocalTime(hour: 9, minute: 30, second: 5, millisecond: 250))
    }
    func utcOffset(of zone: String?, on day: LocalDate?) -> Int? { zones[zone ?? "Europe/Warsaw"] }

    func show(
        _ question: HostQuestion, over window: MountedElement?,
        answered: @escaping (Result<HostQuestion.Given, ActFailure>) -> Void
    ) -> MountedElement? {
        guard windowToAsk else { return nil }
        shown.append((question, answered))
        over.append(window)
        return window ?? self.window
    }

    func announce(_ words: String) { announced.append(words) }
    func writeClipboard(_ words: String, answered: @escaping (Result<Void, ActFailure>) -> Void) {
        if holdWrite { pendingWrite = answered }
        else { clipboard = words; answered(.success(())) }
    }
    func readClipboard(answered: @escaping (Result<String?, ActFailure>) -> Void) { answered(.success(clipboard)) }
    func share(
        _ shared: HostShare, over window: MountedElement?, answered: @escaping (Result<ShareResult, ActFailure>) -> Void
    ) -> MountedElement? {
        guard windowToAsk else { return nil }
        shares.append((shared, answered))
        return window ?? self.window
    }
    func useTheme(_ theme: Theme?) { themes.append(theme) }
    func useAccentColor(_ accent: Color?) -> Bool {
        accents.append(accent)
        return takesAccent
    }
    func hideOnScreenKeyboard(in window: MountedElement?) -> Bool {
        keyboards.append(window)
        return true
    }

    func focus(_ element: MountedElement) -> Bool? {
        element.id == .named("label") ? nil : focusable.contains(element.id)
    }

    func unfocus(_ element: MountedElement) -> Bool { element.id != .named("label") }

    func keep(_ call: HostActCall) -> Bool {
        guard call.act == .persistValue else { return false }
        kept.append(call.act)
        return true
    }

    func performOwn(_ call: HostActCall) -> Bool { own.contains(call.act) }
    func performRegistered(_ call: HostActCall) -> Bool { registered.contains(call.act) }
    func log(_ message: String) { logged.append(message) }
}

/// The answers the performer gave, by the call's completion.
private final class Answers: ActAnswering {
    var replies: [Int: [MemberValue]] = [:]
    var failures: [Int: String] = [:]

    func reply(_ call: HostActCall, _ values: [MemberValue]) {
        if let completion = call.completion { replies[completion] = values }
    }

    func fail(_ call: HostActCall, _ reason: String, log: (String) -> Void) {
        if let completion = call.completion { failures[completion] = reason } else { log(reason) }
    }
}

/// A platform's networking the tests answer for: what was sent, and what the server says.
private final class Network: NetworkToolkit {
    var readsRelativeAddresses = false
    var sent: [HostRequest] = []
    var answer: Result<HostResponse, ActFailure> = .success(HostResponse(status: 200, headers: [], body: []))
    /// Whether the server holds its answer, the request under way.
    var holds = false
    var held: [(Result<HostResponse, ActFailure>) -> Void] = []
    var stopped: [String] = []

    func send(
        _ request: HostRequest, answered: @escaping (Result<HostResponse, ActFailure>) -> Void
    ) -> () -> Void {
        sent.append(request)
        if holds { held.append(answered) } else { answered(answer) }
        return { [weak self] in self?.stopped.append(request.address) }
    }
}

/// The acts every host performs, answered the same on each: the toolkit does its part, the performer the rest.
@MainActor
final class HostActPerformerTests: XCTestCase {
    private func performer(_ toolkit: Toolkit, _ answers: Answers, tree: MountedTree? = nil) -> HostActPerformer {
        HostActPerformer(toolkit: toolkit, answers: answers, tree: { tree })
    }

    /// Two windows of one tree, which the tests' questions ask in.
    private static let windows: (runtime: HostRuntime, first: MountedElement, second: MountedElement) = {
        let runtime = HostRuntime.still()
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged([
            HostPatch(id: .named("notes"), type: .window), HostPatch(id: .named("drafts"), type: .window),
        ])
        runtime.tree.apply(root, complete: true)
        let windows = runtime.tree.root?.windows ?? []
        return (runtime, windows[0], windows[1])
    }()

    /// The window the tests' toolkits ask in, unless a test says another.
    static var window: MountedElement { windows.first }

    /// A request reaches the platform as the application sent it, and the server's answer comes back as every host
    /// answers it: its status, the headers' names in lowercase - one said twice joined, sorted by name - and its body.
    /// A status is an answer; no answer at all fails the call with the platform's reason.
    func testARequestIsSentAndItsAnswerComesBackAlike() {
        let (network, answers) = (Network(), Answers())
        let acts = HostActPerformer(toolkit: Toolkit(), network: network, answers: answers, tree: { nil })
        network.answer = .success(HostResponse(status: 404, headers: [
            HostHeader(name: "Vary", value: "Accept"), HostHeader(name: "Content-Type", value: "text/plain"),
            HostHeader(name: "vary", value: "Accept-Encoding"),
        ], body: Array("Not here".utf8)))

        acts.perform(HostActCall(act: .sendRequest, arguments: [
            .string("https://example.com/parcels"), .name("POST"), .strings(["Accept", "json"]), .bytes([1, 2]),
        ], completion: 1))
        network.answer = .failure(ActFailure("the server could not be found"))
        acts.perform(HostActCall(act: .sendRequest, arguments: [
            .string("https://nowhere.example"), .name("GET"), .strings([]), .bytes([]),
        ], completion: 2))

        XCTAssertEqual(network.sent.first, HostRequest(
            address: "https://example.com/parcels", method: "POST", headers: [HostHeader(name: "Accept", value: "json")],
            body: [1, 2]))
        XCTAssertEqual(answers.replies[1], [
            .number(404), .strings(["content-type", "text/plain", "vary", "Accept, Accept-Encoding"]),
            .bytes(Array("Not here".utf8)),
        ])
        XCTAssertEqual(answers.failures[2], "the server could not be found")
    }

    func testCustomMethodNamesReachTheNetworkUnchanged() {
        let (network, answers) = (Network(), Answers())
        let acts = HostActPerformer(toolkit: Toolkit(), network: network, answers: answers, tree: { nil })
        let names = ["ReadRecord", "READRECORD", "readRecord"]

        for (index, name) in names.enumerated() {
            acts.perform(HostActCall(act: .sendRequest, arguments: [
                .string("https://example.com/parcels"), .name(name), .strings([]), .bytes([]),
            ], completion: index + 1))
        }

        XCTAssertEqual(network.sent.map(\.method), names)
        XCTAssertEqual(answers.replies.count, names.count)
    }

    /// An address with no scheme is read against a page, where one stands - the Web's; elsewhere it fails before
    /// anything is sent. A host with no networking says it performs no requests.
    func testAnAddressWithNoSchemeIsSentOnlyWhereAPageReadsIt() {
        let (network, answers) = (Network(), Answers())
        let acts = HostActPerformer(toolkit: Toolkit(), network: network, answers: answers, tree: { nil })
        let relative: [MemberValue] = [.string("/api/parcels"), .name("GET"), .strings([]), .bytes([])]

        acts.perform(HostActCall(act: .sendRequest, arguments: relative, completion: 1))
        network.readsRelativeAddresses = true
        acts.perform(HostActCall(act: .sendRequest, arguments: relative, completion: 2))
        performer(Toolkit(), answers).perform(HostActCall(act: .sendRequest, arguments: relative, completion: 3))

        XCTAssertEqual(
            answers.failures[1], "the address '/api/parcels' names no scheme, and no page stands to read it against")
        XCTAssertEqual(network.sent.map(\.address), ["/api/parcels"], "sent where a page reads it")
        XCTAssertEqual(answers.failures[3]?.contains("does not perform the act 'Application.sendRequest'"), true)
        XCTAssertFalse(HostRequest(address: "parcels/42").namesItsScheme)
        XCTAssertTrue(HostRequest(address: "http://localhost:8080").namesItsScheme)
    }

    /// A call whose caller's run ended is stopped: a request under way through what the platform's networking
    /// answered for it, once; one already answered has nothing left to stop.
    func testARequestWhoseCallerWentIsStopped() {
        let (network, answers) = (Network(), Answers())
        let acts = HostActPerformer(toolkit: Toolkit(), network: network, answers: answers, tree: { nil })
        let asked: [MemberValue] = [.string("https://example.com/held"), .name("GET"), .strings([]), .bytes([])]

        acts.perform(HostActCall(act: .sendRequest, arguments: [.string("https://example.com")] + asked.dropFirst(),
                                 completion: 1))
        network.holds = true
        acts.perform(HostActCall(act: .sendRequest, arguments: asked, completion: 2))
        acts.perform(HostActCall(act: .cancelCall, arguments: [.number(1)], completion: nil))
        acts.perform(HostActCall(act: .cancelCall, arguments: [.number(2)], completion: nil))
        acts.perform(HostActCall(act: .cancelCall, arguments: [.number(2)], completion: nil))

        XCTAssertEqual(network.stopped, ["https://example.com/held"], "the request under way, stopped once")
    }

    /// A question whose caller's run ended before its turn leaves the queue unasked; one showing stays for the user.
    func testAQuestionWhoseCallerWentIsNeverAsked() {
        let (toolkit, answers) = (Toolkit(), Answers())
        let acts = performer(toolkit, answers)

        acts.perform(HostActCall(act: .confirm, arguments: HostActCall.usersWindow + [.string("Delete?")], completion: 1))
        acts.perform(HostActCall(act: .alert, arguments: HostActCall.usersWindow + [.string("Done")], completion: 2))
        acts.perform(HostActCall(act: .alert, arguments: HostActCall.usersWindow + [.string("Saved")], completion: 3))
        acts.perform(HostActCall(act: .cancelCall, arguments: [.number(2)], completion: nil))
        acts.perform(HostActCall(act: .cancelCall, arguments: [.number(1)], completion: nil))
        toolkit.shown[0].answered(.success(.init(accepted: true)))

        XCTAssertEqual(toolkit.shown.map(\.question.title), ["Delete?", "Saved"], "the one gone, never shown")
    }

    /// The time and the zones are the toolkit's, answered as every host answers them; a zone nobody knows fails
    /// with the reason.
    func testTheTimeAndTheZonesAreAnswered() {
        let (toolkit, answers) = (Toolkit(), Answers())
        let acts = performer(toolkit, answers)

        acts.perform(HostActCall(act: .currentTime, arguments: [], completion: 1))
        acts.perform(HostActCall(act: .utcOffset, arguments: [.string("Europe/Warsaw")], completion: 3))
        acts.perform(HostActCall(act: .utcOffset, arguments: [.string("Nowhere/Else")], completion: 4))

        XCTAssertEqual(answers.replies[1], [.numbers([2026, 11, 1, 9, 30, 5, 250])])
        XCTAssertEqual(answers.replies[3], [.number(120)])
        XCTAssertEqual(answers.failures[4], "no time zone 'Nowhere/Else' is known")
    }

    /// A zone's distance asked on a day no calendar a toolkit holds has - the 30th of February, a year past ten
    /// thousand - fails with the day, none asked of the toolkit.
    func testAZonesDistanceOnADayNoCalendarHoldsFails() {
        let (toolkit, answers) = (Toolkit(), Answers())
        let acts = performer(toolkit, answers)

        for (completion, day) in [(1, LocalDate(year: 2026, month: 2, day: 30)), (2, LocalDate(year: 3_000_000_000, month: 1, day: 1))] {
            acts.perform(HostActCall(act: .utcOffset, arguments: [.string("Europe/Warsaw"), day.memberValue], completion: completion))
        }

        XCTAssertEqual(answers.failures[1], "no day 2026-2-30 stands in the calendar")
        XCTAssertEqual(answers.failures[2], "no day 3000000000-1-1 stands in the calendar")
        XCTAssertTrue(CalendarArithmetic.exists(LocalDate(year: 9999, month: 12, day: 31)))
        XCTAssertFalse(CalendarArithmetic.exists(LocalDate(year: 10_000, month: 1, day: 1)), "past every toolkit's years")
        XCTAssertFalse(CalendarArithmetic.exists(LocalDate(year: 0, month: 1, day: 1)))
    }

    /// An empty name is no zone and a day that does not read is no day: neither is taken for the device's own, or for now.
    func testNeitherAnEmptyZoneNorAnUnreadDayMeansTheDevicesOwn() {
        let (toolkit, answers) = (Toolkit(), Answers())
        toolkit.zones[""] = 60
        let acts = performer(toolkit, answers)
        acts.perform(HostActCall(act: .utcOffset, arguments: [.string("")], completion: 1))
        acts.perform(HostActCall(act: .utcOffset, arguments: [.string("Europe/Warsaw"), .numbers([1e300, 1, 1])], completion: 2))
        acts.perform(HostActCall(act: .utcOffset, arguments: [.nothing, .nothing], completion: 3))
        XCTAssertEqual(answers.failures[1], "no time zone '' is known")
        XCTAssertEqual(answers.failures[2], "the act names no day it asks of")
        XCTAssertEqual(answers.replies[3], [.number(120)], "nothing said is the zone's own, now")
    }

    /// Questions show one at a time: answering the one showing answers its caller and shows the next; with no window
    /// to ask in, a question fails and the next still shows.
    func testQuestionsShowOneAtATime() throws {
        let (toolkit, answers) = (Toolkit(), Answers())
        let acts = performer(toolkit, answers)

        acts.perform(HostActCall(act: .confirm, arguments: HostActCall.usersWindow + [.string("Delete?")], completion: 1))
        acts.perform(HostActCall(act: .alert, arguments: HostActCall.usersWindow + [.string("Done")], completion: 2))
        XCTAssertEqual(toolkit.shown.map(\.question.title), ["Delete?"], "the second waits")

        toolkit.shown[0].answered(.success(.init(accepted: true)))
        XCTAssertEqual(answers.replies[1], [.bool(true)])
        XCTAssertEqual(toolkit.shown.map(\.question.title), ["Delete?", "Done"], "then the next shows")

        toolkit.windowToAsk = false
        acts.perform(HostActCall(act: .alert, arguments: HostActCall.usersWindow + [.string("Lost")], completion: 3))
        toolkit.shown[1].answered(.success(.init(accepted: true)))
        XCTAssertEqual(answers.failures[3], "there is no window to ask the user in")
    }

    /// A question asks over the window it names - its scene's key and its own, as one key stands in two scenes -
    /// and one naming none over the window the user is in; one whose window closed while it waited is answered as
    /// the user dismissing it does, and the next shows. The keyboard is taken down in the window named; in one
    /// closed nothing holds it.
    func testAQuestionAsksOverTheWindowItNames() throws {
        let runtime = HostRuntime.still()
        var root = HostPatch(id: .named("application"), type: .application)
        root.children = .arranged(["1", "2"].map { name in
            var scene = HostPatch(id: .scene(name), type: .scene)
            scene.children = .arranged([HostPatch(id: .window(1), type: .window)])
            return scene
        })
        runtime.tree.apply(root, complete: true)
        let second = try XCTUnwrap(runtime.tree.root?.first(id: .scene("2"))?.first(id: .window(1)))
        let (toolkit, answers) = (Toolkit(), Answers())
        let acts = performer(toolkit, answers, tree: runtime.tree)

        acts.perform(HostActCall(
            act: .confirm, arguments: HostActCall.window(StructuralKey.window(kind: nil, serial: 1), of: "2") + [.string("Delete?")], completion: 1))
        acts.perform(HostActCall(act: .alert, arguments: HostActCall.usersWindow + [.string("Done")], completion: 2))
        acts.perform(HostActCall(
            act: .alert, arguments: HostActCall.window("window 7", of: "1") + [.string("Gone")], completion: 3))
        acts.perform(HostActCall(act: .alert, arguments: HostActCall.usersWindow + [.string("Last")], completion: 4))
        XCTAssertTrue(try XCTUnwrap(toolkit.over.first) === second, "over the second scene's window")

        toolkit.shown[0].answered(.success(.init(accepted: true)))
        XCTAssertNil(try XCTUnwrap(toolkit.over.last), "then over the window the user is in")
        toolkit.shown[1].answered(.success(.init(accepted: true)))

        XCTAssertEqual(answers.replies[3], [], "a window not open answers as the user dismissing it")
        XCTAssertEqual(toolkit.shown.map(\.question.title), ["Delete?", "Done", "Last"], "and the next shows")

        acts.perform(HostActCall(
            act: .hideOnScreenKeyboard, arguments: HostActCall.window(StructuralKey.window(kind: nil, serial: 1), of: "2"), completion: 5))
        acts.perform(HostActCall(
            act: .hideOnScreenKeyboard, arguments: HostActCall.window("window 7", of: "2"), completion: 6))
        XCTAssertTrue(try XCTUnwrap(toolkit.keyboards.first) === second)
        XCTAssertEqual(toolkit.keyboards.count, 1)
        XCTAssertEqual(answers.replies[5], [.bool(true)])
        XCTAssertEqual(answers.replies[6], [.bool(false)], "a closed window holds no keyboard")
    }

    /// A question the toolkit could not show fails its call with the toolkit's reason - no answer of the user's - and
    /// the next shows.
    func testAQuestionTheToolkitCouldNotShowFailsItsCall() {
        let (toolkit, answers) = (Toolkit(), Answers())
        let acts = performer(toolkit, answers)

        acts.perform(HostActCall(act: .confirm, arguments: HostActCall.usersWindow + [.string("Delete?")], completion: 1))
        acts.perform(HostActCall(act: .alert, arguments: HostActCall.usersWindow + [.string("Done")], completion: 2))
        toolkit.shown[0].answered(.failure(ActFailure("another dialog stands over the window")))

        XCTAssertNil(answers.replies[1], "no answer of the user's")
        XCTAssertEqual(answers.failures[1], "another dialog stands over the window")
        XCTAssertEqual(toolkit.shown.map(\.question.title), ["Delete?", "Done"], "then the next shows")
    }

    /// The focus goes to the element the act names: whether it took it is the answer; an element with no view, or
    /// one not on screen, fails.
    func testTheFocusGoesWhereTheActAimsIt() {
        let runtime = HostRuntime.still()
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged([
            HostPatch(id: .named("field"), type: .textField), HostPatch(id: .named("label"), type: .text),
        ])
        runtime.tree.apply(root, complete: true)
        let (toolkit, answers) = (Toolkit(), Answers())
        toolkit.focusable = [.named("field")]
        let acts = performer(toolkit, answers, tree: runtime.tree)

        acts.perform(HostActCall(act: .focus, arguments: [.string("field")], completion: 1))
        acts.perform(HostActCall(act: .focus, arguments: [.string("label")], completion: 2))
        acts.perform(HostActCall(act: .unfocus, arguments: [.string("field")], completion: 3))
        acts.perform(HostActCall(act: .focus, arguments: [.string("gone")], completion: 4))

        XCTAssertEqual(answers.replies[1], [.bool(true)])
        XCTAssertEqual(answers.failures[2], "named(\"label\") has no view")
        XCTAssertEqual(answers.replies[3], [])
        XCTAssertNotNil(answers.failures[4])
    }

    /// Where a view stands is answered as it is drawn: the rectangle its layout gives it, the one around what is
    /// drawn of it under its own move and scale, and its numbers; a view that stands nowhere yet, and one that
    /// left, fail.
    func testWhereAViewStandsIsAnsweredAsItIsDrawn() throws {
        let runtime = HostRuntime.still()
        var root = HostPatch(id: .named("root"), type: .stack)
        var panel = HostPatch(id: .named("panel"), type: .rectangle)
        panel.properties = [.translationX: .number(10), .scale: .number(2), .opacity: .number(0.5)]
        root.children = .arranged([panel, HostPatch(id: .named("unplaced"), type: .text)])
        runtime.tree.apply(root, complete: true)
        let placed = runtime.tree.root!.children[0]
        (placed.native as? NoView)?.frame = [20, 30, 100, 40, 20, 30, 20, 30]
        let (toolkit, answers) = (Toolkit(), Answers())
        let acts = performer(toolkit, answers, tree: runtime.tree)

        acts.perform(HostActCall(act: .presentationSample, arguments: [.string("panel")], completion: 1))
        acts.perform(HostActCall(act: .presentationSample, arguments: [.string("unplaced")], completion: 2))

        let sample = try XCTUnwrap(answers.replies[1]?.first.flatMap(PresentationSample.init(memberValue:)))
        XCTAssertEqual(sample.layoutFrame, Rect(x: 20, y: 30, width: 100, height: 40), "where its layout puts it")
        XCTAssertEqual(
            sample.presentationFrame, Rect(x: -20, y: 10, width: 200, height: 80),
            "twice as large about its middle, ten across")
        XCTAssertEqual(sample.translation, Point(x: 10, y: 0))
        XCTAssertEqual([sample.scaleX, sample.scaleY, sample.rotation, sample.opacity], [2, 2, 0, 0.5])
        XCTAssertEqual(answers.failures[2], "named(\"unplaced\") stands nowhere on a page yet")

        placed.deactivate()
        XCTAssertNil(placed.presentationSample, "a view that left is asked nothing")
    }

    /// A value is kept where the toolkit keeps it; a control's own act and the application's are theirs; an act
    /// nobody performs fails by name and the host's.
    func testWhatNoToolkitPerformsFailsByName() {
        let (toolkit, answers) = (Toolkit(), Answers())
        toolkit.own = [ActKey("WebView.GoBack")]
        toolkit.registered = [ActKey("Mine.Act")]
        let acts = performer(toolkit, answers)

        acts.perform(HostActCall(act: .persistValue, arguments: [], completion: 1))
        acts.perform(HostActCall(act: ActKey("WebView.GoBack"), arguments: [], completion: 2))
        acts.perform(HostActCall(act: ActKey("Mine.Act"), arguments: [], completion: 3))
        acts.perform(HostActCall(act: .persistSceneValue, arguments: [], completion: 4))
        acts.perform(HostActCall(act: .announce, arguments: [.string("Saved")], completion: 5))

        XCTAssertEqual(answers.replies[1], [])
        XCTAssertNil(answers.replies[2], "a control's own act answers itself")
        XCTAssertNil(answers.failures[3], "and the application's")
        XCTAssertEqual(answers.failures[4], "the Test host does not perform the act '\(ActKey.persistSceneValue.name)'")
        XCTAssertEqual(toolkit.announced, ["Saved"])
        XCTAssertEqual(answers.replies[5], [])
    }

    func testClipboardWaitsForTheWriteAndReportsDenial() {
        let (toolkit, answers) = (Toolkit(), Answers())
        let acts = performer(toolkit, answers)
        toolkit.holdWrite = true
        acts.perform(HostActCall(act: .writeClipboard, arguments: [.string("List")], completion: 2))
        XCTAssertNil(answers.replies[2])
        toolkit.pendingWrite?(.failure(ActFailure("denied")))
        XCTAssertEqual(answers.failures[2], "denied")
        XCTAssertNil(answers.replies[2])
    }

    /// The clipboard is the toolkit's: words written are read back, and an empty clipboard reads as nothing.
    func testTheClipboardIsTheToolkits() {
        let (toolkit, answers) = (Toolkit(), Answers())
        let acts = performer(toolkit, answers)

        acts.perform(HostActCall(act: .readClipboard, arguments: [], completion: 1))
        acts.perform(HostActCall(act: .writeClipboard, arguments: [.string("Copied")], completion: 2))
        acts.perform(HostActCall(act: .readClipboard, arguments: [], completion: 3))

        XCTAssertEqual(answers.replies[1], [.nothing], "an empty clipboard")
        XCTAssertEqual(answers.replies[2], [])
        XCTAssertEqual(answers.replies[3], [.string("Copied")])
    }

    /// The application's theme is the toolkit's to show, and the theme in force the core resolves against: the
    /// application's while it holds one, the system's again once it follows it.
    func testTheApplicationsThemeIsShownAndInForce() {
        let (toolkit, answers) = (Toolkit(), Answers())
        let acts = performer(toolkit, answers)
        defer { acts.perform(HostActCall(act: .useTheme, arguments: [.nothing], completion: nil)) }
        CoreLink().setTheme(.light)

        acts.perform(HostActCall(act: .useTheme, arguments: [Theme.dark.memberValue], completion: 1))
        XCTAssertEqual(toolkit.themes, [.dark])
        XCTAssertEqual(answers.replies[1], [])
        XCTAssertEqual(StandardEnvironment.application.info.theme, .dark, "the application's, over the system's")

        CoreLink().setTheme(.light)
        XCTAssertEqual(StandardEnvironment.application.info.theme, .dark, "a system report leaves it held")

        acts.perform(HostActCall(act: .useTheme, arguments: [.nothing], completion: 2))
        XCTAssertEqual(toolkit.themes, [.dark, nil])
        XCTAssertEqual(StandardEnvironment.application.info.theme, .light, "the system's again")
    }

    /// The application's accent stands where the toolkit takes it - a platform whose user chooses none - over the
    /// accent the platform reports, until the application gives it back; where the toolkit does not, the user's
    /// stays in force.
    func testTheApplicationsAccentStandsWhereThePlatformTakesIt() {
        let (toolkit, answers) = (Toolkit(), Answers())
        let acts = performer(toolkit, answers)
        defer { acts.perform(HostActCall(act: .useAccentColor, arguments: [.nothing], completion: nil)) }
        let (brick, own, user) = (Color.firebrick, Color(hex: 0x0A84FF), Color(hex: 0x00AA55))
        CoreLink().setAccentColor(own)

        acts.perform(HostActCall(act: .useAccentColor, arguments: [brick.memberValue], completion: 1))
        XCTAssertEqual(toolkit.accents, [brick])
        XCTAssertEqual(answers.replies[1], [])
        XCTAssertEqual(StandardEnvironment.application.info.accentColor, brick, "the application's, where it was taken")
        CoreLink().setAccentColor(own)
        XCTAssertEqual(StandardEnvironment.application.info.accentColor, brick, "a platform's report leaves it held")

        acts.perform(HostActCall(act: .useAccentColor, arguments: [.nothing], completion: 2))
        XCTAssertEqual(toolkit.accents, [brick, nil])
        XCTAssertEqual(StandardEnvironment.application.info.accentColor, own, "the platform's again")

        toolkit.takesAccent = false
        CoreLink().setAccentColor(user)
        acts.perform(HostActCall(act: .useAccentColor, arguments: [brick.memberValue], completion: 3))
        XCTAssertEqual(StandardEnvironment.application.info.accentColor, user, "the user's, where the platform has one")
    }

    // MARK: - Files

    private let report = ChosenFile(address: "C:\\Reports\\Report.html", name: "Report.html")

    func testReplacingBytesRequiresASelectionAndOnlyOneWriter() throws {
        let (files, answers) = (Files(), Answers())
        let acts = HostActPerformer(toolkit: Toolkit(), files: files, answers: answers, tree: { nil })
        func write(_ n: Int) {
            acts.perform(HostActCall(act: .replaceFile, arguments: [report.memberValue, .bytes([2])], completion: n))
        }
        write(1)
        XCTAssertEqual(answers.replies[1], [DocumentWriteError.accessLost.memberValue])
        XCTAssertNil(files.finishWrite)
        acts.perform(HostActCall(act: .openFiles, arguments: HostActCall.usersWindow + [[FileType]().memberValue, .bool(false)], completion: 2))
        files.shown[0].answered(.success([report]))
        write(3)
        write(4)
        XCTAssertEqual(answers.replies[4], [DocumentWriteError.conflict.memberValue])
        try XCTUnwrap(files.finishWrite)(.readOnly)
        XCTAssertEqual(answers.replies[3], [DocumentWriteError.readOnly.memberValue])
        write(5)
        try XCTUnwrap(files.finishWrite)(.outcomeUnknown)
        XCTAssertEqual(answers.replies[5], [DocumentWriteError.outcomeUnknown.memberValue])
    }

    /// A write whose caller stopped waiting - its window closed, its run superseded - goes on to the provider's answer:
    /// a write asked meanwhile, the user's next edit saved, is a conflict, and once it ends the file takes the next.
    func testAWriteItsCallerLeftEndsBeforeTheFileTakesAnother() throws {
        let (files, answers) = (Files(), Answers())
        let acts = HostActPerformer(toolkit: Toolkit(), files: files, answers: answers, tree: { nil })
        func write(_ n: Int, _ bytes: [UInt8]) {
            acts.perform(HostActCall(act: .replaceFile, arguments: [report.memberValue, .bytes(bytes)], completion: n))
        }
        acts.perform(HostActCall(act: .openFiles, arguments: HostActCall.usersWindow + [[FileType]().memberValue, .bool(false)], completion: 1))
        files.shown[0].answered(.success([report]))
        write(2, [1])
        acts.perform(HostActCall(act: .cancelCall, arguments: [.number(2)], completion: nil))
        write(3, [1, 2])
        XCTAssertEqual(answers.replies[3], [DocumentWriteError.conflict.memberValue], "the first write still runs")

        try XCTUnwrap(files.finishWrite)(nil)
        files.finishWrite = nil
        write(4, [1, 2])
        XCTAssertNil(answers.replies[4], "the file took the next write")
        try XCTUnwrap(files.finishWrite)(nil)
        XCTAssertEqual(answers.replies[4], [Optional<DocumentWriteError>.none.memberValue])
    }

    /// A file chosen in one run of the application is not held by the next: its write is refused as access lost
    /// until the user chooses the file again.
    func testAFileChosenInAnEarlierRunIsNotHeld() throws {
        let (files, answers) = (Files(), Answers())
        let earlier = HostActPerformer(toolkit: Toolkit(), files: files, answers: answers, tree: { nil })
        earlier.perform(HostActCall(act: .openFiles, arguments: HostActCall.usersWindow + [[FileType]().memberValue, .bool(false)], completion: 1))
        files.shown[0].answered(.success([report]))

        let later = HostActPerformer(toolkit: Toolkit(), files: files, answers: answers, tree: { nil })
        later.perform(HostActCall(act: .replaceFile, arguments: [report.memberValue, .bytes([1])], completion: 2))
        XCTAssertEqual(answers.replies[2], [DocumentWriteError.accessLost.memberValue])
        XCTAssertNil(files.finishWrite, "nothing reached the provider")
    }

    /// A file dialog waits its turn among the questions, and a question behind it waits for it; its caller hears the
    /// files chosen, or why the toolkit failed.
    func testAFileDialogWaitsItsTurnAmongTheQuestions() throws {
        let (toolkit, files, answers) = (Toolkit(), Files(), Answers())
        let acts = HostActPerformer(toolkit: toolkit, files: files, answers: answers, tree: { nil })

        acts.perform(HostActCall(act: .confirm, arguments: HostActCall.usersWindow + [.string("Delete?")], completion: 1))
        acts.perform(HostActCall(act: .openFiles, arguments: HostActCall.usersWindow + [[FileType]().memberValue, .bool(true)], completion: 2))
        acts.perform(HostActCall(act: .alert, arguments: HostActCall.usersWindow + [.string("Done")], completion: 3))
        acts.perform(HostActCall(
            act: .saveFile, arguments: HostActCall.usersWindow + [[UInt8]([7]).memberValue, .string("Report"), [FileType]().memberValue],
            completion: 4))
        XCTAssertTrue(files.shown.isEmpty, "the dialog waits for the question")

        toolkit.shown[0].answered(.success(.init(accepted: true)))
        XCTAssertEqual(files.shown.map(\.dialog.kind), [.openSeveral], "then shows")
        XCTAssertEqual(toolkit.shown.count, 1, "and the question behind it waits for it")

        files.shown[0].answered(.success([report]))
        XCTAssertEqual(answers.replies[2], [[report].memberValue])
        toolkit.shown[1].answered(.success(.init(accepted: true)))
        XCTAssertEqual(files.shown.map(\.dialog.contents), [[], [7]])

        files.shown[1].answered(.failure(ActFailure("the disk is full")))
        XCTAssertEqual(answers.failures[4], "the disk is full")
    }

    /// A share sheet waits its turn among the questions; its caller hears whether the user shared, and a sheet whose
    /// window went answers that they did not.
    func testAShareSheetWaitsItsTurnAndAnswersWhetherShared() throws {
        let (toolkit, answers) = (Toolkit(), Answers())
        let acts = performer(toolkit, answers)

        acts.perform(HostActCall(act: .confirm, arguments: HostActCall.usersWindow + [.string("Send?")], completion: 1))
        acts.perform(HostActCall(
            act: .share, arguments: HostActCall.usersWindow + [.string("Notes"), .string("https://example.com")],
            completion: 2))
        acts.perform(HostActCall(act: .share, arguments: HostActCall.usersWindow + [.nothing, .nothing], completion: 3))
        XCTAssertTrue(toolkit.shares.isEmpty, "the sheet waits for the question")
        XCTAssertEqual(answers.failures[3], "the act offers nothing to share")

        toolkit.shown[0].answered(.success(.init(accepted: true)))
        XCTAssertEqual(toolkit.shares.map(\.shared), [HostShare(text: "Notes", address: "https://example.com")])
        XCTAssertEqual(toolkit.shares[0].shared.together, "Notes\nhttps://example.com")
        toolkit.shares[0].answered(.success(.targetSelected))
        XCTAssertEqual(answers.replies[2], [ShareResult.targetSelected.memberValue])

        acts.perform(HostActCall(act: .share, arguments: HostActCall.usersWindow + [.nothing, .string("https://swift.org")], completion: 4))
        acts.dismissAll()
        XCTAssertEqual(answers.replies[4], [ShareResult.unconfirmed.memberValue], "a vanished window confirms no choice")
    }

    /// A question whose dialog went with its window is asked again in the next: answered there, its caller hears
    /// it, and the dialog that went answers nothing. A file dialog stands in the platform's own window, which
    /// answers the next, and is not asked again.
    func testAQuestionWhoseDialogWentIsAskedAgain() throws {
        let (toolkit, files, answers) = (Toolkit(), Files(), Answers())
        let acts = HostActPerformer(toolkit: toolkit, files: files, answers: answers, tree: { nil })
        acts.perform(HostActCall(act: .confirm, arguments: HostActCall.usersWindow + [.string("Delete?")], completion: 1))

        acts.askAgain()
        XCTAssertEqual(toolkit.shown.map(\.question.title), ["Delete?", "Delete?"])
        toolkit.shown[0].answered(.success(.init(accepted: true)))
        XCTAssertNil(answers.replies[1], "the dialog that went answers nothing")
        toolkit.shown[1].answered(.success(.init(accepted: false)))
        XCTAssertEqual(answers.replies[1], [.bool(false)])

        acts.perform(HostActCall(act: .openFiles, arguments: HostActCall.usersWindow + [[FileType]().memberValue, .bool(true)], completion: 2))
        acts.askAgain()
        XCTAssertEqual(files.shown.count, 1, "a file dialog is not asked again")
    }

    /// Every question waiting - the one showing and those behind it - is answered as dismissed once the window it
    /// was asked in goes for good: a confirmation not accepted, a file dialog with nothing chosen; none waits on.
    func testEveryQuestionWaitingIsDismissedWhenTheWindowGoes() throws {
        let (toolkit, files, answers) = (Toolkit(), Files(), Answers())
        let acts = HostActPerformer(toolkit: toolkit, files: files, answers: answers, tree: { nil })
        acts.perform(HostActCall(act: .confirm, arguments: HostActCall.usersWindow + [.string("Delete?")], completion: 1))
        acts.perform(HostActCall(act: .openFiles, arguments: HostActCall.usersWindow + [[FileType]().memberValue, .bool(true)], completion: 2))

        acts.dismissAll()
        toolkit.shown[0].answered(.success(.init(accepted: true)))

        XCTAssertEqual(answers.replies[1], [.bool(false)], "not accepted, and the late answer counts for nothing")
        XCTAssertEqual(answers.replies[2], [[ChosenFile]().memberValue], "nothing chosen")
        acts.perform(HostActCall(act: .alert, arguments: HostActCall.usersWindow + [.string("Next")], completion: 3))
        XCTAssertEqual(toolkit.shown.last?.question.title, "Next", "the next shows at once")
    }

    /// What was asked over a window that went - a question, a file dialog - is answered as the user dismissing it
    /// does, as nobody is left to answer it, and the next asks at once; what was asked over a window still open
    /// waits on, and an answer the dialog of a window gone gives later counts for nothing.
    func testWhatWasAskedOverAWindowThatWentIsDismissed() throws {
        let (toolkit, files, answers) = (Toolkit(), Files(), Answers())
        let acts = HostActPerformer(toolkit: toolkit, files: files, answers: answers, tree: { nil })
        let (notes, drafts) = (Self.windows.first, Self.windows.second)
        acts.perform(HostActCall(act: .confirm, arguments: HostActCall.usersWindow + [.string("Delete?")], completion: 1))
        files.window = drafts
        acts.perform(HostActCall(act: .openFiles, arguments: HostActCall.usersWindow + [[FileType]().memberValue, .bool(true)], completion: 2))

        acts.windowsOpen([notes, drafts])
        XCTAssertNil(answers.replies[1], "its window stands: it waits on")

        acts.windowsOpen([drafts])
        toolkit.shown[0].answered(.success(.init(accepted: true)))
        XCTAssertEqual(answers.replies[1], [.bool(false)], "not accepted; the late answer counts for nothing")
        XCTAssertEqual(files.shown.count, 1, "the next asks at once")

        acts.windowsOpen([drafts])
        XCTAssertNil(answers.replies[2], "its window stands")
        acts.windowsOpen([])
        XCTAssertEqual(answers.replies[2], [[ChosenFile]().memberValue], "nothing chosen")
    }

    /// A link the user chose opens its address as a launched one opens, and answers no one.
    func testALinksAddressOpensAsALaunchedOne() {
        let (files, answers) = (Files(), Answers())
        let acts = HostActPerformer(toolkit: Toolkit(), files: files, answers: answers, tree: { nil })

        acts.open(link: "https://www.swift.org/about")

        XCTAssertEqual(files.launched, ["https://www.swift.org/about"])
        XCTAssertTrue(answers.replies.isEmpty && answers.failures.isEmpty, "no caller to answer")
    }

    /// AN ADDRESS NAMING NO SCHEME LAUNCHES NOTHING, wherever it was chosen - an empty one, one read against nothing:
    /// a launch of it answers that nothing took it, the toolkit never asked, and a link the user chose holding one
    /// opens nothing.
    func testAnAddressNamingNoSchemeLaunchesNothing() {
        let (files, answers) = (Files(), Answers())
        let acts = HostActPerformer(toolkit: Toolkit(), files: files, answers: answers, tree: { nil })

        acts.perform(HostActCall(act: .launchAddress, arguments: [.string("")], completion: 1))
        acts.perform(HostActCall(act: .launchAddress, arguments: [.string("docs/intro")], completion: 2))
        acts.perform(HostActCall(act: .launchAddress, arguments: [.string(":swift")], completion: 3))
        acts.open(link: "")

        XCTAssertEqual(files.launched, [], "the toolkit never asked")
        XCTAssertEqual(answers.replies[1], [.bool(false)])
        XCTAssertEqual(answers.replies[2], [.bool(false)])
        XCTAssertEqual(answers.replies[3], [.bool(false)])
        XCTAssertTrue(answers.failures.isEmpty, "nothing taking it is an answer, not a failure")

        acts.perform(HostActCall(act: .launchAddress, arguments: [.string("mailto:team@stateui.dev")], completion: 4))
        XCTAssertEqual(files.launched, ["mailto:team@stateui.dev"], "one naming its scheme is the toolkit's")
    }

    /// A file is read and launched, and an address launched, as the toolkit answers.
    func testAFileIsReadAndLaunchedAndAnAddressLaunched() {
        let (files, answers) = (Files(), Answers())
        let acts = HostActPerformer(toolkit: Toolkit(), files: files, answers: answers, tree: { nil })
        files.contents = [report: [60, 104, 49, 62]]

        acts.perform(HostActCall(act: .readFile, arguments: [report.memberValue], completion: 1))
        acts.perform(HostActCall(
            act: .readFile, arguments: [ChosenFile(address: "gone", name: "gone").memberValue], completion: 2))
        acts.perform(HostActCall(act: .launchFile, arguments: [report.memberValue], completion: 3))
        acts.perform(HostActCall(act: .launchAddress, arguments: [.string("https://www.swift.org")], completion: 4))
        acts.perform(HostActCall(act: .readFile, arguments: [], completion: 5))

        XCTAssertEqual(answers.replies[1], [.bytes([60, 104, 49, 62])])
        XCTAssertEqual(answers.failures[2], "no file 'gone'")
        XCTAssertEqual(answers.replies[3], [.bool(true)])
        XCTAssertEqual(answers.replies[4], [.bool(false)])
        XCTAssertEqual(files.launched, ["Report.html", "https://www.swift.org"])
        XCTAssertEqual(answers.failures[5], "the act names no file")
    }

    /// A read says the most bytes it takes, which reaches the toolkit as it is said - nothing for a whole file, and
    /// none below nought.
    func testAReadSaysTheMostBytesItTakes() {
        let (files, answers) = (Files(), Answers())
        let acts = HostActPerformer(toolkit: Toolkit(), files: files, answers: answers, tree: { nil })
        files.contents = [report: [60, 104, 49, 62]]

        acts.perform(HostActCall(act: .readFile, arguments: [report.memberValue, .number(2)], completion: 1))
        acts.perform(HostActCall(act: .readFile, arguments: [report.memberValue, .nothing], completion: 2))
        acts.perform(HostActCall(act: .readFile, arguments: [report.memberValue, .number(-3)], completion: 3))

        XCTAssertEqual(files.maxima, [2, nil, 0])
        XCTAssertEqual(answers.replies[1], [.bytes([60, 104])], "the first two bytes")
        XCTAssertEqual(answers.replies[2], [.bytes([60, 104, 49, 62])], "the whole file")
        XCTAssertEqual(answers.replies[3], [.bytes([])], "none")
    }

    func testAReadLimitIsBoundedBeforeItsCheckedIntegerConversion() {
        let (files, answers) = (Files(), Answers())
        let acts = HostActPerformer(toolkit: Toolkit(), files: files, answers: answers, tree: { nil })
        files.contents = [report: [1, 2, 3]]
        for (index, number) in [Double.nan, .infinity, -.infinity, .greatestFiniteMagnitude].enumerated() {
            acts.perform(HostActCall(act: .readFile, arguments: [report.memberValue, .number(number)], completion: index + 1))
        }
        let bound = Int(exactly: 0x1p52 as Double) ?? 0
        XCTAssertEqual(files.maxima, [0, bound, 0, bound])
        XCTAssertEqual(answers.replies[1], [.bytes([])])
        XCTAssertEqual(answers.replies[3], [.bytes([])])
    }

    /// A host with no toolkit for files fails every act for files by name and the host's.
    func testAHostWithNoFilesFailsTheirActsByName() {
        let answers = Answers()
        let acts = performer(Toolkit(), answers)

        for (completion, act) in [ActKey.openFiles, .saveFile, .readFile, .launchFile, .launchAddress].enumerated() {
            acts.perform(HostActCall(act: act, arguments: [], completion: completion))
            XCTAssertEqual(answers.failures[completion], "the Test host does not perform the act '\(act.name)'")
        }
    }
}

/// A toolkit for files the tests answer for: the dialogs shown, the files it reads, what it launched.
@MainActor
private final class Files: FileToolkit {
    var shown: [(dialog: HostFileDialog, answered: (Result<[ChosenFile], ActFailure>) -> Void)] = []
    /// The window a dialog asks in.
    var window = HostActPerformerTests.window
    var finishWrite: ((DocumentWriteError?) -> Void)?

    func replace(_ file: ChosenFile, contents: [UInt8], answered: @escaping (DocumentWriteError?) -> Void) {
        finishWrite = answered
    }

    var contents: [ChosenFile: [UInt8]] = [:]
    var launched: [String] = []

    func show(
        _ dialog: HostFileDialog, over window: MountedElement?,
        answered: @escaping (Result<[ChosenFile], ActFailure>) -> Void
    ) -> MountedElement? {
        shown.append((dialog, answered))
        return window ?? self.window
    }

    /// The most bytes each read asked for, in turn; nil for a whole file.
    var maxima: [Int?] = []

    func read(_ file: ChosenFile, atMost maximum: Int?, answered: @escaping (Result<[UInt8], ActFailure>) -> Void) {
        maxima.append(maximum)
        let read = contents[file].map { bytes in maximum.map { Array(bytes.prefix($0)) } ?? bytes }
        answered(read.map { .success($0) } ?? .failure(ActFailure("no file '\(file.name)'")))
    }

    func launch(_ file: ChosenFile, answered: @escaping (Bool) -> Void) {
        launched.append(file.name)
        answered(true)
    }

    func launch(address: String, answered: @escaping (Bool) -> Void) {
        launched.append(address)
        answered(false)
    }
}
