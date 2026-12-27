// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What a handle performs: each act queued with where its control stands and what its contract declares, an act
// the control does not take refused before anything is sent, and a list's item found in the list standing now.

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class ControlActsTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        _ = Renderer.shared.takeChanges()
        _ = drainedActs()
    }

    // MARK: - Each act, as its contract declares it

    /// Every act a handle offers is queued under its contract's name with where the control stands first and its
    /// own arguments after; what the host answers comes back as the act declares.
    func testEachActIsQueuedWithWhereItsControlStandsAndItsArguments() async throws {
        let renders = Renders()
        let field = Control<TextField>()
        let web = Control<WebView>()
        let map = Control<Map>()
        let panel = Control<Rectangle>()
        let city = MapRegion(center: MapLocation(latitude: 50.0617, longitude: 19.9373), radiusMeters: 1_500)
        renders.render(stack([
            TextField("Draft").id("field").control(field).node,
            WebView("https://example.com").id("web").control(web).node,
            Map(region: city).id("map").control(map).node,
            Rectangle().id("panel").control(panel).node,
        ], id: "acts"))
        _ = drainedActs()
        func place(_ id: String) -> MemberValue { .values([.string("acts"), .string(id)]) }

        var sent = try await performing { try await field.unfocus() }
        XCTAssertEqual(sent.queued.map(\.name), ["FocusElement.unfocus"])
        XCTAssertEqual(sent.queued.first?.arguments, [place("field")])

        sent = try await performing { try await web.goBack() }
        XCTAssertEqual(sent.queued.map(\.name), ["WebView.goBack"])
        XCTAssertEqual(sent.queued.first?.arguments, [place("web")])

        sent = try await performing { try await web.goForward() }
        XCTAssertEqual(sent.queued.map(\.name), ["WebView.goForward"])

        sent = try await performing { try await web.reload() }
        XCTAssertEqual(sent.queued.map(\.name), ["WebView.reload"])

        sent = try await performing { try await map.show(city) }
        XCTAssertEqual(sent.queued.map(\.name), ["Map.moveToRegion"])
        XCTAssertEqual(sent.queued.first?.arguments, [place("map")] + MemberValues.encode(city))

        let answered = try await performing(answering: [.string("2")]) { try await web.evaluateJavaScript("1 + 1") }
        XCTAssertEqual(answered.queued.map(\.name), ["WebView.evaluateJavaScript"])
        XCTAssertEqual(answered.queued.first?.arguments, [place("web"), .string("1 + 1")])
        XCTAssertEqual(answered.answer, "2")

        let silent = try await performing(answering: [.nothing]) { try await web.evaluateJavaScript("void 0") }
        XCTAssertEqual(silent.answer, "", "a page that answered nothing answers the empty text")

        let asked = Task.immediate { @MainActor in try await panel.presentationSample() }
        let queued = drainedActs()
        XCTAssertEqual(queued.map(\.name), ["View.presentationSample"])
        XCTAssertEqual(queued.first?.arguments, [place("panel")])
        answer(queued, with: .failed("not yet laid out"))
        do {
            _ = try await asked.value
            XCTFail("a failed act must throw")
        } catch {
            XCTAssertEqual(error as? StateUIError, .notPerformed(act: "View.presentationSample", reason: "not yet laid out"))
        }
    }

    /// An application's own control performs its own act through the same public call, its argument and its answer
    /// typed as its contract declares - written here entirely in public API, as an application writes it.
    func testAnApplicationsOwnControlPerformsItsActThroughTheSamePublicCall() async throws {
        let renders = Renders()
        let dial = Control<Dial>()
        renders.render(stack([Dial().control(dial).node], id: "root"))
        _ = drainedActs()

        let turned = try await performing(answering: [.string("at 90")]) { try await dial.turn(by: 90) }

        XCTAssertEqual(turned.queued.map(\.name), ["Test.Dial.turn"])
        XCTAssertEqual(turned.queued.first?.arguments, [.values([.string("root"), .number(1)]), .number(90)])
        XCTAssertEqual(turned.answer, "at 90")
    }

    // MARK: - An act the control does not take

    /// An act the pinned control's contract does not declare is refused before anything is sent: one of a contract
    /// the control does not wear, one its own contract never listed, and any act on a view made through no
    /// contract. An act of a tier the control wears is sent.
    func testAnActTheControlDoesNotTakeIsRefusedBeforeItIsSent() async throws {
        let renders = Renders()
        let field = Control<TextField>()
        let dial = Control<Dial>()
        let bare = Control<Bare>()
        renders.render(stack([
            TextField("Draft").id("field").control(field).node, Dial().id("dial").control(dial).node,
            Bare().id("bare").control(bare).node,
        ], id: "refused"))
        _ = drainedActs()

        await assertThrows(.notAnAct(act: "WebView.reload", control: "TextField")) {
            try await field.call(WebViewContract.reload)
        }
        await assertThrows(.notAnAct(act: "FocusElement.focus", control: "Test.Dial")) {
            _ = try await dial.call(FocusElementContract.focus)
        }
        await assertThrows(.notAnAct(act: "Test.Dial.unlisted", control: "Test.Dial")) {
            try await dial.call(DialContract.unlisted)
        }
        await assertThrows(.notAnAct(act: "View.presentationSample", control: "Test.Bare")) {
            _ = try await bare.call(ViewContract.presentationSample)
        }
        XCTAssertTrue(drainedActs().isEmpty, "nothing was sent")

        let sent = try await performing { try await field.call(FocusElementContract.unfocus) }
        XCTAssertEqual(sent.queued.map(\.name), ["FocusElement.unfocus"], "an act of a tier the field wears is sent")
    }

    // MARK: - A list's handle

    func testAnAmbiguousScrollNeverReachesTheHost() async throws {
        let renders = Renders()
        let list = Control<ItemsView<Int>>()
        renders.render(stack([ItemsView([1, 1, 2]) { Text("Row \($0)") }.control(list).node], id: "rows"))
        _ = drainedActs()
        do {
            _ = try await performing { try await list.scroll(to: 1) }
            XCTFail("an ambiguous item was scrolled to")
        } catch let error as StateUIError {
            XCTAssertEqual(error, .ambiguousItem("1"))
        }
        let sent = try await performing { try await list.scroll(to: 2) }
        XCTAssertEqual(sent.queued.map(\.name), ["ItemsView.scrollTo"])
        withExtendedLifetime(renders) {}
    }


    /// A list's handle scrolls to an item by the identity the list's items have, in view or not: the act carries
    /// the token the list wrote for it and where it is to stand.
    func testAListsHandleNamesTheItemAsTheListWroteIt() async throws {
        let renders = Renders()
        let list = Control<ItemsView<Int>>()
        let patch = renders.render(stack([
            ItemsView(0..<1_000) { Text("Row \($0)") }.id("list").control(list).node,
        ], id: "rows"))
        _ = drainedActs()
        let written = try XCTUnwrap(patch.child("list")?.properties[ItemsViewContract.items.token])

        let sent = try await performing { try await list.scroll(to: 500, alignment: .start) }

        XCTAssertEqual(sent.queued.map(\.name), ["ItemsView.scrollTo"])
        let arguments = try XCTUnwrap(sent.queued.first?.arguments)
        XCTAssertEqual(arguments.first, .values([.string("rows"), .string("list")]))
        guard case .string(let token)? = arguments.dropFirst().first else { return XCTFail("\(arguments)") }
        XCTAssertEqual(texts(in: written).filter { $0 == token }.count, 1, "the token is one the list wrote, once")
        XCTAssertEqual(texts(in: written).firstIndex(of: token), texts(in: written).firstIndex { $0.hasSuffix("i1") }
            .map { $0 + 500 }, "and the one of the five hundred and first item")
        XCTAssertEqual(arguments.last, MemberValues.encode(ScrollAlignment.start).first)

        await assertThrows(.noItem("1000")) { try await list.scroll(to: 1_000) }
        XCTAssertTrue(drainedActs().isEmpty, "an item the list does not hold is never asked of the host")
    }

    /// The item is looked for in the list standing now: one the list held before its items changed is missing, one
    /// it holds since is found - and a list left standing as its parent builds again still finds its own.
    func testAListsHandleFindsTheItemInTheListStandingNow() async throws {
        let renders = Renders()
        let list = Control<ItemsView<Int>>()
        let messages = State(wrappedValue: [101, 102])
        func tree() -> Node {
            stack([Conversation(messages: messages.projectedValue, list: list).id("talk").node], id: "now")
        }
        renders.render(tree())
        _ = drainedActs()

        var sent = try await performing { try await list.scroll(to: 102, alignment: .end) }
        XCTAssertEqual(sent.queued.map(\.name), ["ItemsView.scrollTo"])

        // The parent builds again and the conversation is left standing: its list answers as it did.
        renders.render(tree())
        sent = try await performing { try await list.scroll(to: 101) }
        XCTAssertEqual(sent.queued.count, 1, "a list left standing keeps finding its items")

        messages.wrappedValue = [201, 202]
        renders.render(tree(), changed: Renderer.shared.pendingChanges)

        await assertThrows(.noItem("102")) { try await list.scroll(to: 102) }
        sent = try await performing { try await list.scroll(to: 202) }
        XCTAssertEqual(sent.queued.count, 1, "an item of the new source is found")
    }

    /// A handle on two lists throws that before it looks for any item, held or not; with one of them gone the
    /// other's own items are found again, and never the ones of the list that left.
    func testAHandleOnTwoListsThrowsBeforeItLooksForTheItem() async throws {
        let renders = Renders()
        let list = Control<ItemsView<Int>>()
        func tree(_ shown: [String]) -> Node {
            stack(shown.map { id in
                (id == "low" ? ItemsView(0..<10) { Text("\($0)") } : ItemsView(100..<110) { Text("\($0)") })
                    .id(id).control(list).node
            }, id: "two")
        }
        renders.render(tree(["low", "high"]))
        _ = drainedActs()

        await assertThrows(.controlOnSeveralViews) { try await list.scroll(to: 5) }
        await assertThrows(.controlOnSeveralViews) { try await list.scroll(to: 999) }

        renders.render(tree(["low"]))
        var sent = try await performing { try await list.scroll(to: 5) }
        XCTAssertEqual(sent.queued.first?.arguments.first, .values([.string("two"), .string("low")]))
        await assertThrows(.noItem("105")) { try await list.scroll(to: 105) }

        renders.render(tree(["low", "high"]))
        renders.render(tree(["high"]))
        sent = try await performing { try await list.scroll(to: 105) }
        XCTAssertEqual(sent.queued.first?.arguments.first, .values([.string("two"), .string("high")]))
        await assertThrows(.noItem("5")) { try await list.scroll(to: 5) }
    }

    /// A list showing its empty view holds no item, and its handle says so; scrolling asks nothing of the view
    /// standing in its place.
    func testAnEmptyListHoldsNoItem() async throws {
        let renders = Renders()
        let list = Control<ItemsView<Int>>()
        renders.render(stack([
            ItemsView([Int]()) { Text("Row \($0)") }.emptyView { Text("Nothing yet") }.id("list").control(list).node,
        ], id: "empty"))
        _ = drainedActs()

        await assertThrows(.noItem("1")) { try await list.scroll(to: 1) }
        await assertThrows(.notAnAct(act: "ItemsView.scrollTo", control: "Text")) {
            try await list.call(ItemsViewContract.scrollTo, "1", ScrollAlignment.start)
        }
        XCTAssertTrue(drainedActs().isEmpty)
    }

    /// A handle kept after its list left is on no view, and keeps nothing of the list alive: not what its rows'
    /// content captured, so neither the rows' closures nor the source holding them.
    func testAHandleKeptAfterItsListLeftHoldsNothingOfIt() async throws {
        let renders = Renders()
        let list = Control<ItemsView<Int>>()
        weak var captured: Witness?
        do {
            let witness = Witness()
            captured = witness
            renders.render(stack([
                ItemsView(0..<50) { row in Text("Row \(row) \(witness.word)") }.id("list").control(list).node,
            ], id: "kept"))
        }
        XCTAssertNotNil(captured, "the standing list holds what its rows captured")
        _ = try await performing { try await list.scroll(to: 7) }

        renders.render(stack([], id: "kept"))

        XCTAssertNil(captured, "the handle keeps neither the rows' content nor the source")
        await assertThrows(.controlOnNoView) { try await list.scroll(to: 7) }
        XCTAssertTrue(list.address.pins.isEmpty)
    }

    /// A list's content may capture the list's own handle: the two keep one another no longer than the list stands.
    func testAListsContentMayCaptureItsHandle() {
        let renders = Renders()
        weak var kept: Control<ItemsView<Int>>?
        func list() -> Node {
            let handle = Control<ItemsView<Int>>()
            kept = handle
            return ItemsView([1]) { _ in Text("pinned on \(handle.address.pins.count)") }.control(handle).node
        }

        renders.render(stack([list()], id: "kept"))
        XCTAssertNotNil(kept, "the standing list's content holds the handle")
        renders.render(stack([], id: "kept"))
        XCTAssertNil(kept, "the content and the handle went with the list")
    }

    // MARK: - A change of the presentation

    /// A presentation change through a handle on no view, or on several, throws before its writes: they are not
    /// run and no render carries a change. On one view the writes run at once and the next render carries the
    /// change with where that view stands.
    func testAPresentationChangeChecksItsTargetBeforeItsWrites() throws {
        let renders = Renders()
        let panel = Control<Rectangle>()
        func tree(_ ids: [String]) -> Node {
            stack(ids.map { Rectangle().id($0).control(panel).node }, id: "board")
        }
        var ran = 0

        XCTAssertThrowsError(try panel.presentationChange { ran += 1 }) {
            XCTAssertEqual($0 as? StateUIError, .controlOnNoView)
        }
        renders.render(tree(["one", "two"]))
        XCTAssertThrowsError(try panel.presentationChange { ran += 1 }) {
            XCTAssertEqual($0 as? StateUIError, .controlOnSeveralViews)
        }
        XCTAssertEqual(ran, 0, "the writes are not run")
        XCTAssertTrue(Renderer.shared.takeChanges().isEmpty, "and no render carries a change")

        renders.render(tree(["two"]))
        _ = try panel.presentationChange { ran += 1 }

        XCTAssertEqual(ran, 1, "before the call returns")
        XCTAssertEqual(Renderer.shared.takeChanges().map(\.place), [[.named("board"), .named("two")]])
    }

    /// A change names the states a host carries that its writes sent, and one made inside another's writes is the
    /// outer one's too: each handle's change answers for what moved under its own view.
    func testAChangeMadeInsideAnothersWritesIsTheOutersToo() throws {
        let renders = Renders()
        let board = Control<Stack>()
        let card = Control<Rectangle>()
        let fade = State(wrappedValue: 1.0)
        let shift = State(wrappedValue: 0.0)
        renders.render(
            VStack { Rectangle().translationX(shift.projectedValue).id("card").control(card) }
                .opacity(fade.projectedValue).id("board").control(board).node)
        _ = Renderer.shared.takeChanges()

        _ = try board.presentationChange {
            fade.wrappedValue = 0.4
            _ = try? card.presentationChange { shift.wrappedValue = 36 }
        }

        let carried = Renderer.shared.takeChanges()
        XCTAssertEqual(carried.map(\.place), [[.named("board"), .named("card")], [.named("board")]], "the inner one first")
        XCTAssertEqual(carried.map { $0.states.map(\.state) }, [[shift.number], [fade.number, shift.number].sorted()])
        XCTAssertNil(Renderer.shared.board.recording, "no change being made, nothing is noted")
    }

    // MARK: - Support

    /// Starts `act`, takes what it queued and answers each call with `values`; what was queued, and what the act
    /// returned.
    private func performing<Answer: Sendable>(
        answering values: [MemberValue] = [], _ act: @escaping @MainActor () async throws -> Answer
    ) async throws -> (queued: [HostActCall], answer: Answer) {
        let attempt = Task.immediate { @MainActor in try await act() }
        let queued = drainedActs()
        answer(queued, with: .finished(values))
        return (queued, try await attempt.value)
    }

    /// Every text in `value`, in the order written.
    private func texts(in value: MemberValue) -> [String] {
        switch value {
        case .string(let text): [text]
        case .strings(let texts): texts
        case .values(let values): values.flatMap(texts(in:))
        default: []
        }
    }

    /// Answers each of `calls` with `reply`, as a host does.
    private func answer(_ calls: [HostActCall], with reply: Reply) {
        for id in calls.compactMap(\.completion) {
            ReplyBuffer.current = reply
            _ = Renderer.shared.dispatch(id)
        }
        stateUIRunJobs()
    }

    /// The act throws `expected` before it suspends: one that was queued instead is answered here, so a test of a
    /// missing throw fails and never waits for a host.
    private func assertThrows(
        _ expected: StateUIError, _ act: @escaping @MainActor () async throws -> Void, line: UInt = #line
    ) async {
        let attempt = Task.immediate { @MainActor in try await act() }
        let queued = drainedActs()
        if !queued.isEmpty {
            XCTFail("the act was queued where it must throw \(expected)", line: line)
            answer(queued, with: .failed("answered by the test"))
        }
        do {
            try await attempt.value
            XCTFail("the act must throw \(expected)", line: line)
        } catch {
            XCTAssertEqual(error as? StateUIError, expected, line: line)
        }
    }
}

/// What a row's content captures, to see whether anything still holds it.
private final class Witness {
    let word = "kept"
}

/// A conversation: a list of the messages it is handed, wearing the handle it is handed.
private struct Conversation: View {
    @Binding var messages: [Int]
    let list: Control<ItemsView<Int>>

    var body: some View {
        ItemsView(messages) { Text("Message \($0)") }.control(list)
    }
}

/// A control of an application's own, declared the way an application declares one.
private enum DialContract: ElementContract {
    static let nodeType: NodeType = "Test.Dial"
    static let tiers: [any Tier.Type] = [ViewContract.self]

    static let turn = ElementAct<Self, Double, String>("turn")
    static let unlisted = ElementAct<Self, Void, Void>("unlisted")

    static let members: [any ContractMember] = [turn]
}

/// The control's view: its node from its contract.
private struct Dial: ElementView {
    var node = Node(contract: DialContract.self)
}

extension Control where Target == Dial {
    /// Turns the dial, and answers where it stands.
    fileprivate func turn(by degrees: Double) async throws -> String {
        try await call(DialContract.turn, degrees)
    }
}

/// A view made through no contract.
private struct Bare: ElementView {
    var node = Node(type: "Test.Bare")
}
