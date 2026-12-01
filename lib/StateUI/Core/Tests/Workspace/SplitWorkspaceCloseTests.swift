// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// An answer the test gives when it chooses: the policy waits for it as a user's dialog would.
@MainActor
private final class Answer {
    private var waiting: CheckedContinuation<Bool, Never>?
    private(set) var asked: [SplitCloseRequest<SplitLayoutFixture.Item>] = []

    func policy(_ request: SplitCloseRequest<SplitLayoutFixture.Item>) async -> Bool {
        asked.append(request)
        return await withCheckedContinuation { waiting = $0 }
    }

    func give(_ yes: Bool) {
        waiting?.resume(returning: yes)
        waiting = nil
    }
}

/// A close the user asks for goes through the workspace's answer; an answer closes only what still stands as asked.
@MainActor
final class SplitWorkspaceCloseTests: XCTestCase {
    private typealias F = SplitLayoutFixture

    private func workspace(_ binding: Binding<F.Layout>, _ answer: Answer?) -> Node {
        let shown = SplitWorkspace(binding) { tab in SplitTab("\(tab.item)") { Text("\(tab.item)") } }
        guard let answer else { return ZStack { shown }.node }
        return ZStack { shown.onCloseRequested { await answer.policy($0) } }.node
    }

    /// Chooses the `…` menu entry `words` of the group `group`, as the workspace stands now.
    @discardableResult
    private func choose(_ words: String, of group: SplitNodeID, _ state: State<F.Layout>, answer: Answer?) throws -> Bool {
        let renders = Renders()
        let holder = try XCTUnwrap(renders.render(workspace(state.projectedValue, answer)).children.first {
            $0.type == SplitWorkspaceContract.nodeType
        })
        let arrangement = try XCTUnwrap(holder.properties[.arrangement].flatMap(SplitWorkspaceArrangement.init(memberValue:)))
        var menu: ElementID?
        func walk(_ node: SplitWorkspaceNode) {
            switch node {
            case .group(let found): if found.node == group { menu = found.menu }
            case .branch(let branch): branch.children.forEach { walk($0.content) }
            }
        }
        walk(arrangement.root)
        let panel = try XCTUnwrap(holder.subtree.first { $0.id == menu })
        let entry = try XCTUnwrap(panel.subtree.first { $0.properties[.text] == .string(words) })
        return renders.fire(try XCTUnwrap(entry.events?[ClickElementContract.clicked.token]))
    }

    private func settle() async {
        for _ in 0..<20 { await Task.yield() }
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
        await settle()
        XCTAssertEqual(answer.asked.map(\.tabs), [[tasks]])
        XCTAssertEqual(answer.asked.first?.items, [.tool(1)])
        XCTAssertEqual(writes, 0, "nothing closes while the answer waits")
        answer.give(false)
        await settle()
        XCTAssertEqual(writes, 0, "a no keeps it")

        XCTAssertTrue(try choose("Close tab", of: bottom, state, answer: answer))
        await settle()
        answer.give(true)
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
        await settle()
        try state.wrappedValue.move(.tab(tasks), to: .group(side))
        let moved = writes
        answer.give(true)
        await settle()
        XCTAssertEqual(writes, moved, "the tab left the panel it was asked about: the yes closes nothing")
        XCTAssertTrue(state.wrappedValue.openTabs.contains { $0.id == tasks })

        XCTAssertTrue(try choose("Close tab", of: side, state, answer: answer))
        await settle()
        var again = F.studio()
        try again.move(.tab(tasks), to: .group(side))
        state.wrappedValue = again
        let replaced = writes
        answer.give(true)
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
        await settle()
        XCTAssertEqual(answer.asked.map(\.tabs), [held], "one question for the whole panel")
        answer.give(true)
        await settle()
        XCTAssertEqual(writes, 1)
        XCTAssertTrue(held.allSatisfy { tab in !state.wrappedValue.openTabs.contains { $0.id == tab } })

        let side = state.wrappedValue.groups(in: state.wrappedValue.regions[2])[0]
        XCTAssertTrue(try choose("Close panel", of: side, state, answer: answer))
        await settle()
        _ = try state.wrappedValue.open(.tool(9), at: .group(side))
        let grown = writes
        answer.give(true)
        await settle()
        XCTAssertEqual(writes, grown, "a panel holding another tab since asked about closes nothing")
    }
}
