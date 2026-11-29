// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A render merged with what its handlers wrote before the message left: one patch, as the host must take it.
@MainActor
final class MergedPatchTests: XCTestCase {
    /// Clearing and then restating a property in one message sends its final value and sorts the remaining clears.
    func testRestatingAClearedPropertyKeepsOnlyTheFinalClears() {
        let renders = Renders()
        renders.render(Text("row").opacity(0.3).scale(0.5).padding(4).node)
        let earlier = renders.render(Text("row").padding(4).node)
        let later = renders.render(Text("row").opacity(0.8).node)
        XCTAssertTrue(earlier.clearedProperties.contains(.opacity))
        XCTAssertEqual(later.clearedProperties, [.padding])
        let merged = earlier.merging(later)
        XCTAssertEqual(merged.properties[.opacity], later.properties[.opacity])
        XCTAssertNotNil(merged.properties[.opacity])
        XCTAssertEqual(merged.clearedProperties, [.padding, .scale])
    }

    /// A new element arrives at its settled values without a transition for a value first set or removed in that message.
    func testAChildBornAndEditedInOneMessageArrivesAtItsFinalValues() throws {
        let renders = Renders()
        renders.render(VStack {}.node)
        let arrival = renders.render(VStack { Text("row").opacity(0.3).scale(0.8).id("row") }.node)
        let edit = renders.render(VStack { Text("row").opacity(0.9).id("row") }.node)
        let delta = try XCTUnwrap(edit.child("row"))
        XCTAssertNotNil(delta.describedMotions[.opacity])
        XCTAssertEqual(delta.clearedProperties, [.scale])
        let result = arrival.merging(edit)
        let child = try XCTUnwrap(result.child("row"))
        XCTAssertEqual(result.arrangement, [.named("row")])
        XCTAssertEqual(child.properties[.opacity], delta.properties[.opacity])
        XCTAssertEqual(child.properties[.text], .string("row"))
        XCTAssertNil(child.properties[.scale])
        XCTAssertTrue(child.clearedProperties.isEmpty)
        XCTAssertTrue(child.describedMotions.isEmpty)
    }

    /// A later arrangement drops edits to removed children and preserves earlier edits on the surviving children in their final order.
    func testRearrangingChildrenAfterASparseEditKeepsOnlyTheSurvivors() {
        let renders = Renders()
        func tree(_ rows: [(String, String)]) -> Node {
            stack(rows.map { label($0.1, id: $0.0) }, id: "root")
        }
        renders.render(tree([("one", "old"), ("two", "old"), ("three", "old")]))
        let edit = renders.render(tree([("one", "gone"), ("two", "kept"), ("three", "old")]))
        XCTAssertNil(edit.arrangement)
        XCTAssertEqual(edit.child("one")?.properties[.text], .string("gone"))
        let rearrangement = renders.render(tree([("three", "last edit"), ("two", "kept")]))
        let merged = edit.merging(rearrangement)
        XCTAssertEqual(merged.arrangement, [.named("three"), .named("two")])
        XCTAssertEqual(merged.child("two")?.properties[.text], .string("kept"))
        XCTAssertEqual(merged.child("three")?.properties[.text], .string("last edit"))
    }

    /// A control leaving its disabled state in a settling pass carries the motion back to its resting scale.
    func testAPropertyClearedDuringSettlingCarriesItsReturnMotion() throws {
        let enabled = State(wrappedValue: false)
        let renders = Renders()
        func tree(release: Bool) -> Node {
            VStack {
                Button("Save").isEnabled(enabled.wrappedValue)
                    .controlState(.disabled) { $0.scale(0.9) }.id("save")
                if release { Text("ready").onCreated { enabled.wrappedValue = true } }
            }.node
        }
        let first = renders.settled(tree(release: false))
        XCTAssertNotNil(first.child("save")?.properties[.scale])
        let released = try XCTUnwrap(renders.settled(tree(release: true)).child("save"))
        XCTAssertTrue(enabled.wrappedValue)
        XCTAssertEqual(released.clearedProperties, [.scale])
        XCTAssertEqual(released.describedMotions[.scale]?.law, .standard)
    }

    /// A named child removed and recreated in a single render starts with the properties of its new life.
    func testRecreatingANamedChildWithinOnePatchDiscardsItsFormerProperties() throws {
        let stage = State(wrappedValue: 0)
        let renders = Renders()
        func tree() -> Node {
            VStack {
                switch stage.wrappedValue {
                case 0: Button("first").opacity(0.25).id("action")
                case 1: Text("restart").onCreated { stage.wrappedValue = 2 }
                default: Button("second").id("action")
                }
            }.node
        }
        let first = try XCTUnwrap(renders.settled(tree()).child("action"))
        XCTAssertNotNil(first.properties[.opacity])
        stage.wrappedValue = 1
        let settled = renders.settled(tree(), changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(stage.wrappedValue, 2)
        XCTAssertEqual(settled.arrangement, [.named("action")])
        let child = try XCTUnwrap(settled.child("action"))
        XCTAssertEqual(child.properties[.text], .string("second"))
        XCTAssertTrue(settled.replace || child.replace || child.clearedProperties.contains(.opacity),
                      "The host still holds the original button and its opacity.")
    }
}
