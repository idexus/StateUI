// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// The later of two modifiers setting one property takes its place, whether either is a value or a state.
@MainActor
final class ModifierOrderTests: XCTestCase {
    /// A value written after a state for the same property takes the property: the panel stands at 100 and a change
    /// of the state it replaced moves nothing - for a length read as the panel is described, and for a property the
    /// host's channel carries.
    func testAValueAfterAStateTakesTheProperty() throws {
        let length = State(wrappedValue: GridLength.fixed(30))
        let width = State(wrappedValue: 50.0)
        let renders = Renders()
        let split = renders.render(SplitView(.horizontal) {
            Rectangle().splitLength(length.projectedValue).splitLength(.fixed(100)).id("a")
            Rectangle().width(width.projectedValue).width(100).id("b")
        }.node)
        XCTAssertEqual(split.child("a")?.properties[ViewContract.splitLength.token], GridLength.fixed(100).memberValue)
        XCTAssertEqual(split.child("b")?.properties[VisualElementContract.width.token], .number(100))
        XCTAssertNil(split.child("b")?.driven?[VisualElementContract.width.token], "no channel left following the state")
        length.wrappedValue = .fixed(60)
        let update = renders.revisit(changed: [ObjectIdentifier(length.storage)])
        XCTAssertNil(update.child("a")?.properties[ViewContract.splitLength.token], "a change of the state it replaced")
    }

    /// The later of two modifiers setting one member wins whichever road each took - a value, a state the host
    /// carries, a state read as the element is described: after a value, a state holds it; after a state, a value;
    /// after a state, another state - the first one's carriage and reading gone.
    func testTheLaterOfTwoModifiersWinsWhicheverRoadEachTook() throws {
        let first = State(wrappedValue: 30.0), second = State(wrappedValue: 40.0)
        let firstLength = State(wrappedValue: GridLength.fixed(30)), secondLength = State(wrappedValue: GridLength.fixed(40))
        let renders = Renders()
        let patch = renders.render(SplitView(.horizontal) {
            Rectangle().width(100).width(first.projectedValue).splitLength(.fixed(100))
                .splitLength(firstLength.projectedValue).id("state after value")
            Rectangle().width(first.projectedValue).width(second.projectedValue)
                .splitLength(firstLength.projectedValue).splitLength(secondLength.projectedValue).id("state after state")
        }.node)

        let afterValue = try XCTUnwrap(patch.child("state after value"))
        XCTAssertNotNil(afterValue.driven?[VisualElementContract.width.token], "the state carries the width")
        XCTAssertEqual(afterValue.properties[ViewContract.splitLength.token], GridLength.fixed(30).memberValue)
        let afterState = try XCTUnwrap(patch.child("state after state"))
        XCTAssertEqual(afterState.properties[ViewContract.splitLength.token], GridLength.fixed(40).memberValue)
        let node = Rectangle().splitLength(firstLength.projectedValue).splitLength(secondLength.projectedValue).node
        XCTAssertEqual(node.describedReads.count, 1, "one reading, the second state's")
        XCTAssertTrue(node.describedReads.first?.source === secondLength.storage)

        firstLength.wrappedValue = .fixed(60)
        let update = renders.revisit(changed: [ObjectIdentifier(firstLength.storage)])
        XCTAssertNil(update.child("state after state")?.properties[ViewContract.splitLength.token],
                     "the first state reads nothing for the panel the second took")
    }

    /// What a parent writes on a composed view comes after the view's own body: a value written on the view takes
    /// a member its body carries from a state, and a state written on it takes one its body wrote as a value.
    func testWhatAParentWritesOnAViewComesAfterItsBody() throws {
        let width = State(wrappedValue: 50.0)
        let renders = Renders()
        let patch = renders.render(VStack {
            Carried(width: width.projectedValue).width(100).id("value over a state")
            Written().width(width.projectedValue).id("state over a value")
        }.node)

        let value = try XCTUnwrap(patch.child("value over a state"))
        XCTAssertEqual(value.properties[VisualElementContract.width.token], .number(100))
        XCTAssertNil(value.driven?[VisualElementContract.width.token], "no channel left following the state")
        XCTAssertNotNil(patch.child("state over a value")?.driven?[VisualElementContract.width.token])
    }

    /// A style's value stands under a control's own: a state the control carries a member from keeps it.
    func testAStylesValueLeavesAControlsStateStanding() throws {
        let width = State(wrappedValue: 50.0)
        let sheet = StyleSheet { Style<Button>().width(10) }
        let patch = Renders().render(VStack { Button("Go").width(width.projectedValue).id("go") }.node, styles: sheet)
        XCTAssertNotNil(patch.child("go")?.driven?[VisualElementContract.width.token], "the control's state stands")
    }

    /// A value a body adds on a later render takes the member from the state it carried - the carriage taken away
    /// in the patch - and taking the value away gives the member back to the state.
    func testAValueAddedLaterTakesTheMemberAndGivesItBack() throws {
        let width = State(wrappedValue: 50.0)
        let fixed = State(wrappedValue: false)
        let renders = Renders()
        func tree() -> Node {
            VStack {
                if fixed.wrappedValue {
                    Rectangle().width(width.projectedValue).width(100).id("a")
                } else {
                    Rectangle().width(width.projectedValue).id("a")
                }
            }.node
        }
        XCTAssertNotNil(renders.render(tree()).child("a")?.driven?[VisualElementContract.width.token])

        fixed.wrappedValue = true
        let valued = try XCTUnwrap(renders.render(tree()).child("a"))
        XCTAssertEqual(valued.properties[VisualElementContract.width.token], .number(100))
        XCTAssertNotNil(valued.driven, "the carriage updated")
        XCTAssertNil(valued.driven?[VisualElementContract.width.token], "the carriage taken away")

        fixed.wrappedValue = false
        XCTAssertNotNil(renders.render(tree()).child("a")?.driven?[VisualElementContract.width.token], "given back")
    }

    /// A state whose carriage a later value took is carried by nothing: it has no channel, and a write of it
    /// describes nothing again.
    func testAStateALaterValueTookIsCarriedByNothing() throws {
        let width = State(wrappedValue: 50.0)
        let renders = Renders()
        _ = renders.render(VStack { Rectangle().width(width.projectedValue).width(100).id("a") }.node)

        XCTAssertNil(width.projectedValue.motionChannel, "no channel")
        width.wrappedValue = 80
        let update = renders.revisit(changed: [ObjectIdentifier(width.storage)])
        XCTAssertNil(update.child("a"), "nothing described again")
    }
}

/// A view whose body carries its width from a state.
private struct Carried: View {
    @Binding var width: Double
    var body: some View { Rectangle().width($width) }
}

/// A view whose body writes its width as a value.
private struct Written: View {
    var body: some View { Rectangle().width(30) }
}

