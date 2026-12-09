// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// An answer the test gives when it chooses: the policy waits for it as a user's dialog would.
@MainActor
private final class Answer {
    private var waiting: CheckedContinuation<Bool, Never>?
    private(set) var asked: [SplitCloseRequest<SplitLayoutFixture.Item>] = []

    /// The answers the asker took: it goes on in the job that takes one, so what it does with it has happened.
    private var taken = 0

    /// Whether the policy waits for an answer now.
    var isWaiting: Bool { waiting != nil }

    func policy(_ request: SplitCloseRequest<SplitLayoutFixture.Item>) async -> Bool {
        asked.append(request)
        let yes = await withCheckedContinuation { waiting = $0 }
        taken += 1
        return yes
    }

    /// Gives the answer and waits until the asker took it: on a busy machine it goes on after any count of yields.
    func give(_ yes: Bool) async {
        guard let waiting else { return }
        self.waiting = nil
        let before = taken
        waiting.resume(returning: yes)
        for _ in 0..<20_000 {
            guard taken == before else { break }
            try? await Task.sleep(nanoseconds: 200_000)
        }
    }
}

/// A close the user asks for goes through the workspace's answer; an answer closes only what still stands as asked.
@MainActor
final class SplitWorkspaceCloseTests: XCTestCase {
    private typealias F = SplitLayoutFixture

    /// The workspaces a test chose in, standing while it runs: a workspace taken away closes nothing.
    private var standing: [Renders] = []

    // A test case outlives its run: what it keeps standing goes with the test, so no later test meets its readers.
    override func tearDown() async throws {
        standing = []
    }

    private typealias Policy = @MainActor (SplitCloseRequest<F.Item>) async -> Bool

    private func workspace(_ binding: Binding<F.Layout>, _ policy: Policy?) -> Node {
        let shown = SplitWorkspace(binding) { tab in SplitTab("\(tab.item)") { Text("\(tab.item)") } }
        guard let policy else { return ZStack { shown }.node }
        return ZStack { shown.onCloseRequested(policy) }.node
    }

    /// The workspace's element as it renders now.
    private func holder(_ state: State<F.Layout>, _ policy: Policy? = nil, _ renders: Renders = Renders()) throws -> HostPatch {
        try XCTUnwrap(renders.render(workspace(state.projectedValue, policy)).children.first {
            $0.type == SplitWorkspaceContract.nodeType
        })
    }

    /// The `…` menu of the group `group` in `holder`.
    private func menu(of group: SplitNodeID, in holder: HostPatch) throws -> HostPatch {
        let arrangement = try XCTUnwrap(holder.properties[.arrangement].flatMap(SplitWorkspaceArrangement.init(memberValue:)))
        var menu: ElementID?
        func walk(_ node: SplitWorkspaceNode) {
            switch node {
            case .group(let found): if found.node == group { menu = found.menu }
            case .branch(let branch): branch.children.forEach { walk($0.content) }
            }
        }
        walk(arrangement.root)
        return try XCTUnwrap(holder.subtree.first { $0.id == menu })
    }

    /// Chooses the `…` menu entry `words` of the group `group`, as the workspace stands now.
    @discardableResult
    private func choose(_ words: String, of group: SplitNodeID, _ state: State<F.Layout>, answer: Answer?) throws -> Bool {
        guard let answer else { return try choose(words, of: group, state, policy: nil) }
        let policy: Policy = { await answer.policy($0) }
        return try choose(words, of: group, state, policy: policy)
    }

    /// Chooses the `…` menu entry `words` of the group `group` of a workspace answering closes by `policy`.
    @discardableResult
    private func choose(_ words: String, of group: SplitNodeID, _ state: State<F.Layout>, policy: Policy?) throws -> Bool {
        let renders = Renders()
        standing.append(renders)
        let panel = try menu(of: group, in: holder(state, policy, renders))
        let entry = try XCTUnwrap(panel.subtree.first { $0.properties[.text] == .string(words) })
        return renders.fire(try XCTUnwrap(entry.events?[ClickElementContract.clicked.token]))
    }

    /// Yields until `done` holds: what a task on the main actor does next comes after any count of yields on a busy
    /// machine.
    private func settle(until done: () -> Bool = { true }) async {
        for _ in 0..<20 { await Task.yield() }
        for _ in 0..<20_000 {
            guard !done() else { break }
            try? await Task.sleep(nanoseconds: 200_000)
        }
    }

    func testWithNoAnswerAskedTheUsersCloseClosesWithOneWrite() throws {
        let state = State(F.studio())
        var writes = 0
        state.storage.keep = { _ in writes += 1 }
        let bottom = state.wrappedValue.groups(in: state.wrappedValue.regions[1])[0]
        let tasks = try XCTUnwrap(state.wrappedValue.selected(in: bottom))
        XCTAssertTrue(try choose("Close tab", of: bottom, state, answer: nil))
        XCTAssertEqual(writes, 1)
        XCTAssertFalse(state.wrappedValue.openTabs.contains { $0.id == tasks })
    }

    func testANoKeepsTheTabAndAYesClosesIt() async throws {
        let state = State(F.studio())
        var writes = 0
        state.storage.keep = { _ in writes += 1 }
        let answer = Answer()
        let bottom = state.wrappedValue.groups(in: state.wrappedValue.regions[1])[0]
        let tasks = try XCTUnwrap(state.wrappedValue.selected(in: bottom))

        XCTAssertTrue(try choose("Close tab", of: bottom, state, answer: answer))
        await settle { answer.isWaiting }
        XCTAssertEqual(answer.asked.map(\.tabs), [[tasks]])
        XCTAssertEqual(answer.asked.first?.items, [.tool(1)])
        XCTAssertEqual(writes, 0, "nothing closes while the answer waits")
        await answer.give(false)
        await settle()
        XCTAssertEqual(writes, 0, "a no keeps it")

        XCTAssertTrue(try choose("Close tab", of: bottom, state, answer: answer))
        await settle { answer.isWaiting }
        await answer.give(true)
        await settle()
        XCTAssertEqual(writes, 1, "a yes closes it with one write")
        XCTAssertFalse(state.wrappedValue.openTabs.contains { $0.id == tasks })
    }

    func testALateYesClosesNothingThatMovedOrWasMadeAgain() async throws {
        let state = State(F.studio())
        var writes = 0
        state.storage.keep = { _ in writes += 1 }
        let answer = Answer()
        let bottom = state.wrappedValue.groups(in: state.wrappedValue.regions[1])[0]
        let side = state.wrappedValue.groups(in: state.wrappedValue.regions[2])[0]
        let tasks = try XCTUnwrap(state.wrappedValue.selected(in: bottom))

        XCTAssertTrue(try choose("Close tab", of: bottom, state, answer: answer))
        await settle { answer.isWaiting }
        try state.wrappedValue.move(.tab(tasks), to: .group(side))
        let moved = writes
        await answer.give(true)
        await settle()
        XCTAssertEqual(writes, moved, "the tab left the panel it was asked about: the yes closes nothing")
        XCTAssertTrue(state.wrappedValue.openTabs.contains { $0.id == tasks })

        XCTAssertTrue(try choose("Close tab", of: side, state, answer: answer))
        await settle { answer.isWaiting }
        var again = F.studio()
        try again.move(.tab(tasks), to: .group(side))
        state.wrappedValue = again
        let replaced = writes
        await answer.give(true)
        await settle()
        XCTAssertEqual(writes, replaced, "a layout made again with the same numbers is another layout")
        XCTAssertTrue(state.wrappedValue.openTabs.contains { $0.id == tasks })
    }

    func testAPanelClosesOnOneAnswerCoveringEveryTabItHolds() async throws {
        let state = State(F.studio())
        var writes = 0
        state.storage.keep = { _ in writes += 1 }
        let answer = Answer()
        let bottom = state.wrappedValue.groups(in: state.wrappedValue.regions[1])[0]
        let held = state.wrappedValue.tabIDs(in: bottom)

        XCTAssertTrue(try choose("Close panel", of: bottom, state, answer: answer))
        await settle { answer.isWaiting }
        XCTAssertEqual(answer.asked.map(\.tabs), [held], "one question for the whole panel")
        await answer.give(true)
        await settle()
        XCTAssertEqual(writes, 1)
        XCTAssertTrue(held.allSatisfy { tab in !state.wrappedValue.openTabs.contains { $0.id == tab } })

        let side = state.wrappedValue.groups(in: state.wrappedValue.regions[2])[0]
        XCTAssertTrue(try choose("Close panel", of: side, state, answer: answer))
        await settle { answer.isWaiting }
        _ = try state.wrappedValue.open(.tool(9), at: .group(side))
        let grown = writes
        await answer.give(true)
        await settle()
        XCTAssertEqual(writes, grown, "a panel holding another tab since asked about closes nothing")
    }

    /// A turn of the device while the answer waits shows the other arrangement, by the binding's own road; the yes
    /// closes what was asked about - a note, a panel holding a tab the other arrangement leaves out, a tool - in
    /// both arrangements, with one write, and turning back shows it closed too.
    func testAYesAfterATurnClosesWhatWasAskedAbout() async throws {
        let cases: [(entry: String, name: String, closes: [String])] = [
            ("Close tab", "the editors", ["readme"]),
            ("Close panel", "the left panel", ["files", "search"]),
            ("Close tab", "the bottom", ["tasks"]),
        ]
        for (entry, name, closes) in cases {
            let state = State(F.twoArrangements())
            let answer = Answer()
            let layout = state.wrappedValue
            let asked = closes.compactMap { key in layout.seeds.first { $0.value == key }?.key }
            let group = try XCTUnwrap(asked.first.flatMap(layout.group(of:)), name)
            XCTAssertEqual(asked.count, closes.count, "\(name): the openings asked about")
            XCTAssertTrue(try choose(entry, of: group, state, answer: answer))
            await settle { answer.isWaiting }
            XCTAssertTrue(state.projectedValue.showSplitVariant(.portrait), "\(name): turned")
            var writes = 0
            state.storage.keep = { _ in writes += 1 }
            await answer.give(true)
            await settle()
            XCTAssertEqual(writes, 1, "\(entry) of \(name), turned while asked: one write")
            XCTAssertTrue(asked.allSatisfy { tab in !state.wrappedValue.openTabs.contains { $0.id == tab } }, "\(name): closed")
            XCTAssertTrue(state.projectedValue.showSplitVariant(.landscape), "\(name): turned back")
            XCTAssertTrue(asked.allSatisfy { tab in !state.wrappedValue.allGroups.contains { state.wrappedValue.tabIDs(in: $0).contains(tab) } },
                          "\(name): closed in the arrangement it was asked in too")
        }
    }

    /// A workspace taken away while its answer waits closes nothing when the yes comes: what it asked went with it.
    func testAYesAfterTheWorkspaceLeftClosesNothing() async throws {
        let state = State(F.studio())
        let answer = Answer()
        let bottom = state.wrappedValue.groups(in: state.wrappedValue.regions[1])[0]
        let renders = Renders()
        let shown = try holder(state, { await answer.policy($0) }, renders)
        let entry = try XCTUnwrap(menu(of: bottom, in: shown).subtree.first { $0.properties[.text] == .string("Close tab") })
        XCTAssertTrue(renders.fire(try XCTUnwrap(entry.events?[ClickElementContract.clicked.token])))
        await settle { answer.isWaiting }
        XCTAssertEqual(answer.asked.count, 1, "asked")
        renders.render(ZStack { Text("Elsewhere") }.node)
        var writes = 0
        state.storage.keep = { _ in writes += 1 }
        await answer.give(true)
        await settle()
        XCTAssertEqual(writes, 0, "the workspace left: its close went with it")
    }

    /// The groups the workspace shows now - a maximized panel alone, or every one - as its arrangement places them.
    private func shownGroups(_ state: State<F.Layout>) throws -> [SplitNodeID] {
        let arrangement = try XCTUnwrap(holder(state).properties[.arrangement].flatMap(SplitWorkspaceArrangement.init(memberValue:)))
        var shown: [SplitNodeID] = []
        func walk(_ node: SplitWorkspaceNode) {
            switch node {
            case .group(let group): shown.append(group.node)
            case .branch(let branch): branch.children.forEach { walk($0.content) }
            }
        }
        walk(arrangement.root)
        return shown
    }

    /// One edit a user could make before choosing a close: a tab moved, a panel split or maximized, the other
    /// arrangement shown, a tab closed. One the layout refuses changes nothing.
    private func edit(_ layout: inout F.Layout, _ random: inout SplitMix) {
        let groups = layout.allGroups
        guard let group = groups.randomElement(using: &random) else { return }
        let tabs = layout.tabIDs(in: group)
        switch Int.random(in: 0..<5, using: &random) {
        case 0:
            guard let tab = tabs.randomElement(using: &random), let other = groups.randomElement(using: &random) else { return }
            try? layout.move(.tab(tab), to: .group(other))
        case 1: _ = try? layout.split(group, toward: Bool.random(using: &random) ? .end : .bottom)
        case 2: try? layout.maximize(group)
        case 3: layout.show(layout.variant == .landscape ? .portrait : .landscape)
        default:
            guard let tab = tabs.randomElement(using: &random) else { return }
            try? layout.close(.tab(tab))
        }
    }

    /// Every close the `…` menu offers changes the layout with one write, whatever came before it - moves, splits,
    /// a maximized panel, the other arrangement, tabs closed: an entry that does nothing is a promise broken.
    func testEveryCloseTheMenuOffersClosesWhateverCameBefore() throws {
        var random = SplitMix(seed: 0x5157_0001)
        var tried = 0
        for round in 0..<60 {
            let state = State(F.twoArrangements())
            for _ in 0..<Int.random(in: 0...8, using: &random) { edit(&state.wrappedValue, &random) }
            let layout = state.wrappedValue
            let shown = try shownGroups(state).filter { !layout.tabIDs(in: $0).isEmpty }
            guard let group = shown.randomElement(using: &random) else { continue }
            let entry = Bool.random(using: &random) ? "Close tab" : "Close panel"
            let words = try menu(of: group, in: holder(state)).subtree.compactMap { $0.properties[.text]?.string }
            XCTAssertTrue(words.contains(entry), "round \(round): \(entry) is offered")
            var writes = 0
            state.storage.keep = { _ in writes += 1 }
            XCTAssertTrue(try choose(entry, of: group, state, policy: nil))
            XCTAssertEqual(writes, 1, "round \(round): \(entry) of a panel of \(layout.tabIDs(in: group).count) tabs, "
                + "\(layout.variant), \(layout.allGroups.count) panels")
            tried += 1
        }
        XCTAssertGreaterThan(tried, 40, "the rounds reached a close")
    }

    /// A panel whose last tab closed offers no close: it would close nothing.
    func testAnEmptyPanelOffersNoClose() throws {
        let state = State(F.studio())
        let side = state.wrappedValue.groups(in: state.wrappedValue.regions[2])[0]
        XCTAssertTrue(try choose("Close tab", of: side, state, answer: nil))
        XCTAssertTrue(state.wrappedValue.tabIDs(in: side).isEmpty, "the region keeps its panel, empty")
        let words = try menu(of: side, in: holder(state)).subtree.compactMap { $0.properties[.text]?.string }
        XCTAssertFalse(words.contains("Close tab") || words.contains("Close panel"), "\(words)")
    }

    /// An answer written at once in its closure, as an application answering from what it knows writes it, closes
    /// as soon as the close it answers runs.
    func testAnAnswerGivenAtOnceCloses() async throws {
        let state = State(F.studio())
        var writes = 0
        state.storage.keep = { _ in writes += 1 }
        let bottom = state.wrappedValue.groups(in: state.wrappedValue.regions[1])[0]
        XCTAssertTrue(try choose("Close panel", of: bottom, state, policy: { request in !request.tabs.isEmpty }))
        await settle { writes == 1 }
        XCTAssertEqual(writes, 1)
        XCTAssertTrue(state.wrappedValue.tabIDs(in: bottom).isEmpty)
    }
}
