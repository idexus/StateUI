// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
import StateUI
@testable import StateUITesting

@MainActor
final class ScopedIdentityTests: XCTestCase {
    final class Lifetime {
        var created = 0
        var destroyed = 0
    }

    struct Editor: View {
        @State var count = 0
        let life: Lifetime

        var body: some View {
            Button("Edit \(count)") { count += 1 }
                .accessibilityIdentifier("edit")
                .onCreated { life.created += 1 }
                .onDestroying { life.destroyed += 1 }
        }
    }

    func testMovingBetweenAStackAndAGridPreservesLocalStateInBothDirections() async throws {
        let inGrid = State(wrappedValue: false)
        let life = Lifetime()
        let window = try await TestWindow(motionLaw: .none) {
            HStack {
                VStack {
                    if !inGrid.wrappedValue { Editor(life: life).id("note") }
                }
                Grid {
                    if inGrid.wrappedValue { Editor(life: life).id("note") }
                }
            }
            .identityScope(keeping: ["note"])
        }
        let editor = try window.element("edit")
        let generation = try editor.presentation().generation
        for count in 1...2 {
            try await editor.perform(.activate)
            inGrid.wrappedValue.toggle()
            try await window.flush()
            XCTAssertEqual(try editor.presentation().generation, generation)
            XCTAssertEqual(try editor.value(TextElementContract.text), "Edit \(count)")
        }
        XCTAssertEqual(life.created, 1)
        XCTAssertEqual(life.destroyed, 0)
        try await window.close()
        XCTAssertEqual(life.destroyed, 1)
    }

    func testSeparateScopesMayUseTheSameKeyAndAnEntirePanelMayLeave() async throws {
        let moving = State(wrappedValue: false)
        let life = Lifetime()
        let other = Lifetime()
        let window = try await TestWindow(motionLaw: .none) {
            VStack {
                SplitView(.horizontal) {
                    if !moving.wrappedValue {
                        VStack { Editor(life: life).id(1) }.id("transient-pane")
                    }
                    VStack {
                        if moving.wrappedValue { Editor(life: life).id(1) }
                    }.id("permanent-pane")
                }.identityScope(keeping: [1])
                VStack {
                    Button("Independent") {}.id(1)
                        .accessibilityIdentifier("independent")
                        .onCreated { other.created += 1 }
                        .onDestroying { other.destroyed += 1 }
                }.identityScope(keeping: [1])
            }
        }
        let edit = try window.element("edit")
        let independent = try window.element("independent")
        let original = try edit.mounted()
        let originalOther = try independent.mounted()
        try await edit.perform(.activate)
        for side in [true, false] {
            moving.wrappedValue = side
            try await window.flush()
            XCTAssertTrue(try edit.mounted() === original)
            XCTAssertTrue(try independent.mounted() === originalOther)
            XCTAssertEqual(try edit.value(TextElementContract.text), "Edit 1")
        }
        try await window.close()
        XCTAssertEqual(life.created, 1)
        XCTAssertEqual(life.destroyed, 1)
        XCTAssertEqual(other.created, 1)
        XCTAssertEqual(other.destroyed, 1)
    }

    func testMovingParkingAndClosingAnEditor() async throws {
        let side = State(wrappedValue: 0)
        let opened = State(wrappedValue: true)
        let life = Lifetime()
        let window = try await TestWindow(motionLaw: .none) {
            SplitView(.horizontal) {
                SplitView(.vertical) {
                    if side.wrappedValue == 0 { Editor(life: life).id("document") }
                }
                SplitView(.vertical) {
                    if side.wrappedValue == 1 { Editor(life: life).id("document") }
                }
            }
            .identityScope(keeping: opened.wrappedValue ? ["document"] : [])
        }
        let editor = try window.element("edit")
        let first = try editor.mounted()
        try await editor.perform(.activate)
        for position in [1, 0, 2, 1] {
            side.wrappedValue = position
            try await window.flush()
            XCTAssertTrue(try editor.mounted() === first)
            XCTAssertEqual(try editor.value(TextElementContract.text), "Edit 1")
            if position == 2 {
                XCTAssertThrowsError(try editor.send(.activate), "the parked button cannot run its action")
            }
            XCTAssertEqual(life.created, 1)
            XCTAssertEqual(life.destroyed, 0)
        }
        side.wrappedValue = 2
        opened.wrappedValue = false
        try await window.flush()
        XCTAssertThrowsError(try window.element("edit"))
        XCTAssertThrowsError(try editor.send(.activate), "a handle obtained before closing is no route to a revoked action")
        XCTAssertEqual(life.destroyed, 1)
        try await window.close()
        XCTAssertEqual(life.destroyed, 1)
    }

    /// A READER MOVED BETWEEN BRANCHES IS BUILT FOR WHERE IT STANDS NOW.
    func testAReaderMovedBetweenBranchesIsBuiltForWhereItStandsNow() async throws {
        let below = State(wrappedValue: false)
        let room = TestLayout(size: Size(width: 200, height: 200))
        let window = try await TestWindow(configuration: .init(layout: room), motionLaw: .none) {
            VStack {
                VStack { if !below.wrappedValue { WhereItStands().id("note") } }.width(200).height(80)
                VStack { if below.wrappedValue { WhereItStands().id("note") } }.width(200).height(120)
            }
            .identityScope(keeping: ["note"])
        }
        XCTAssertEqual(try window.element("words").value(TextElementContract.text), "0")
        below.wrappedValue = true
        try await window.flush()
        XCTAssertEqual(try window.element("words").value(TextElementContract.text), "80", "eighty down, in the second stack")
        try await window.close()
    }

    private struct WhereItStands: View {
        var body: some View {
            GeometryReader { geometry in
                Text("\(Int(geometry.frame(in: .global).y))").accessibilityIdentifier("words")
            }
        }
    }

    /// A SHEET STILL ANSWERS, or is gone, once the kept view that shows it is set aside.
    func testASheetOfAViewSetAsideIsNoDeadSheet() async throws {
        let (shown, asking) = (State(wrappedValue: true), State(wrappedValue: true))
        var answered = 0
        let window = try await TestWindow(motionLaw: .none) {
            VStack {
                if shown.wrappedValue {
                    VStack { Text("Inspector") }.id("inspector")
                        .sheet(isPresented: asking.projectedValue) {
                            Button("Done") { answered += 1 }.accessibilityIdentifier("done")
                        }
                }
            }
            .identityScope(keeping: ["inspector"])
        }
        shown.wrappedValue = false
        try await window.flush()
        if let done = try? window.element("done") {
            try await done.perform(.activate)
            XCTAssertEqual(answered, 1, "the sheet is on top and dead")
        }
        try await window.close()
    }
}
