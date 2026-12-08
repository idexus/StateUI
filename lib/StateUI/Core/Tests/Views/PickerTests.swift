// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A picker selects a value, not a place: the list crosses as the values' captions, the selection as the selected
/// value's place in it worked out at each build, and a selection the user makes comes back as its value.
@MainActor
final class PickerTests: XCTestCase {
    private enum Span: CaseIterable, Hashable {
        case day, week, month
    }

    func testTheSelectionCrossesAsTheSelectedValuesPlace() {
        let span = State(Span.week)
        let node = Picker(Span.allCases, selection: span.projectedValue) { "\($0)".capitalized }.node.built

        XCTAssertEqual(node.properties["options"], .strings(["Day", "Week", "Month"]))
        XCTAssertEqual(node.properties["selectedIndex"], .number(1))
    }

    /// A value shows by its description unless the picker is given a caption.
    func testAValueShowsByItsDescriptionUnlessCaptioned() {
        let node = Picker([3, 6, 12], selection: State(6).projectedValue).node

        XCTAssertEqual(node.properties["options"], .strings(["3", "6", "12"]))
    }

    /// The list may change its order: the selection stays the value it was.
    func testTheSelectionFollowsItsValueWhereTheListMovesIt() {
        let span = State(Span.week)
        let renders = Renders()
        renders.render(Picker(Span.allCases, selection: span.projectedValue).id("p").node)

        let moved = renders.render(Picker([.month, .day, .week], selection: span.projectedValue).id("p").node)
        XCTAssertEqual(moved.properties["selectedIndex"], .number(2), "week, now last")

        let reversed = renders.render(Picker([.week, .day], selection: span.projectedValue).id("p").node)
        XCTAssertEqual(reversed.properties["selectedIndex"], .number(0), "week, now first")
    }

    /// Nothing is selected while the state holds nil, or a value the list does not hold.
    func testNothingIsSelectedForNoValueOrOneOutsideTheList() {
        let none = State<Span?>(nil)
        XCTAssertEqual(
            Picker(Span.allCases, selection: none.projectedValue).node.built.properties["selectedIndex"], .number(-1))

        let outside = State(Span.month)
        XCTAssertEqual(
            Picker([Span.day, .week], selection: outside.projectedValue).node.built.properties["selectedIndex"],
                       .number(-1))
    }

    /// The user's selection comes back as the value at its place; a place outside the list changes nothing.
    func testASelectionComesBackAsItsValue() {
        let span = State<Span?>(nil)
        let renders = Renders()
        let patch = renders.render(Picker(Span.allCases, selection: span.projectedValue).node)

        let changed = patch.events?["selectedIndexChanged"] ?? -1
        renders.fire(changed, with: [.number(2)])
        XCTAssertEqual(span.wrappedValue, .month)

        renders.fire(changed, with: [.number(7)])
        XCTAssertEqual(span.wrappedValue, .month, "no value there")
    }

    /// A CHOICE THAT SELECTS NOTHING NEW SAYS NOTHING: the value already selected chosen again - at its place, or an equal
    /// value at another - and a place no value stands at write nothing and wake no handler; another value is heard once.
    func testAChoiceThatSelectsNothingNewSaysNothing() {
        let letter = State("A")
        var heard: [String] = []
        let renders = Renders()
        let patch = renders.render(
            Picker(["A", "B", "A"], selection: letter.projectedValue).onSelectionChanged {
                heard.append(letter.wrappedValue)
            }.node)
        let changed = patch.events?["selectedIndexChanged"] ?? -1

        renders.fire(changed, with: [.number(0)])
        renders.fire(changed, with: [.number(2)])
        renders.fire(changed, with: [.number(7)])
        XCTAssertEqual(heard, [], "nothing new selected, nothing heard")

        renders.fire(changed, with: [.number(1)])
        XCTAssertEqual(heard, ["B"], "another value heard once")
    }

    /// A choice that selects nothing new takes no gate: a handler that ignores what comes while it runs is free, and
    /// the next real choice runs it.
    func testAChoiceThatSelectsNothingNewTakesNoGate() {
        let letter = State("A")
        let gate = Gate(.ignoreWhileRunning)
        let renders = Renders()
        let patch = renders.render(
            Picker(["A", "B"], selection: letter.projectedValue).onSelectionChanged(gate: gate) {
                try await Task.sleep(for: .seconds(60))
            }.node)
        let changed = patch.events?["selectedIndexChanged"] ?? -1
        defer {
            renders.render(Text("gone").node)
            stateUIRunJobs()
        }

        renders.fire(changed, with: [.number(0)])
        stateUIRunJobs()
        XCTAssertFalse(gate.isBusy, "the value it holds chosen again takes no gate")

        renders.fire(changed, with: [.number(1)])
        stateUIRunJobs()
        XCTAssertTrue(gate.isBusy, "another value runs the handler through it")
    }

    /// A picker of a state reports the selection too, after writing its value.
    func testAPickerOfAStateReportsTheSelectionAfterWritingIt() {
        let span = State(Span.day)
        var seen: [Span] = []
        let renders = Renders()
        let patch = renders.render(
            Picker(Span.allCases, selection: span.projectedValue).onSelectionChanged {
                seen.append(span.wrappedValue)
            }.node)

        renders.fire(patch.events?["selectedIndexChanged"] ?? -1, with: [.number(1)])
        XCTAssertEqual(seen, [.week])
    }
}
