// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// What `.safeAreaInset(edge:spacing:_:)` and `.scrollEdge(_:at:)` write: an inset holding its view, or an
/// arrangement's own; a word on the edges, held after the view's children.
@MainActor
final class SafeAreaInsetTests: XCTestCase {
    /// AN INSET HOLDS THE VIEW FIRST, THEN ITS LAYER: its edge always, its spacing only where said, and the view's
    /// page values passing through it.
    func testAnInsetHoldsTheViewFirstThenItsLayer() throws {
        let node = Text("Body").safeAreaInset(edge: .top, spacing: 8) { Text("Heading") }.node
        XCTAssertEqual(node.type, SafeAreaInsetContract.nodeType)
        XCTAssertEqual(node.children.map(\.type), [TextContract.nodeType, ZStackContract.nodeType])
        XCTAssertEqual(node.children[1].children.map(\.type), [TextContract.nodeType], "the layer holds the view")
        XCTAssertEqual(node.properties[SafeAreaInsetContract.edge.token], SafeAreaEdge.top.memberValue)
        XCTAssertEqual(node.properties[SafeAreaInsetContract.spacing.token], .number(8))
        XCTAssertTrue(node.wrapsPageContent, "the view's page values pass through it")

        let unsaid = Text("Body").safeAreaInset(edge: .bottom) { Text("Foot") }.node
        XCTAssertNil(unsaid.properties[SafeAreaInsetContract.spacing.token], "no spacing said: the platform's")
    }

    /// INSETS STAND FROM THE LAST WRITTEN OUTWARD: the last holds the one written before it, across edges too.
    func testInsetsStandFromTheLastWrittenOutward() {
        let node = Text("Body")
            .safeAreaInset(edge: .top) { Text("Heading") }
            .safeAreaInset(edge: .start) { Text("Rail") }
            .node
        XCTAssertEqual(node.properties[SafeAreaInsetContract.edge.token], SafeAreaEdge.start.memberValue, "outermost")
        let inner = node.children[0]
        XCTAssertEqual(inner.type, SafeAreaInsetContract.nodeType)
        XCTAssertEqual(inner.properties[SafeAreaInsetContract.edge.token], SafeAreaEdge.top.memberValue)
        XCTAssertEqual(inner.children[0].type, TextContract.nodeType, "the view innermost")
    }

    /// AN INSET AROUND AN ARRANGEMENT IS THE ARRANGEMENT'S OWN: the arrangement stays where a page stands, the inset
    /// held after its pages with its layer alone - written on the stack or on a view whose body is one.
    func testAnInsetAroundAnArrangementIsItsOwn() {
        let path = State(wrappedValue: [Int]())
        let stack = NavigationStack(path.projectedValue) { Text("Root") } destination: { Text("\($0)") }
            .safeAreaInset(edge: .top, spacing: 0) { Text("Banner") }
            .safeAreaInset(edge: .bottom) { Text("Status") }
            .node
        XCTAssertEqual(stack.type, NavigationStackContract.nodeType, "still the arrangement")
        let insets = stack.children.filter { $0.type == SafeAreaInsetContract.nodeType }
        XCTAssertEqual(insets.count, 2, "both its own")
        XCTAssertEqual(insets.map { $0.children.count }, [1, 1], "each holding its layer alone")
        XCTAssertEqual(insets.map { $0.properties[SafeAreaInsetContract.edge.token] },
                       [SafeAreaEdge.top.memberValue, SafeAreaEdge.bottom.memberValue], "in the order written")
        XCTAssertTrue(stack.children.last?.type == SafeAreaInsetContract.nodeType, "after the root page")
    }

    /// A WORD ON SCROLL EDGES IS HELD AFTER THE VIEW'S CHILDREN, with no view: its edges, its treatment said or lent
    /// by a state, which drives it rather than describing it.
    func testAWordOnScrollEdgesIsHeldAfterTheViewsChildren() throws {
        let node = VStack { Text("Row") }.scrollEdge(.hard, at: .top).node
        let word = try XCTUnwrap(node.children.last)
        XCTAssertEqual(word.type, ScrollEdgeContract.nodeType)
        XCTAssertTrue(word.children.isEmpty)
        XCTAssertEqual(word.properties[ScrollEdgeContract.edges.token], SafeAreaEdges.top.memberValue)
        XCTAssertEqual(word.properties[ScrollEdgeContract.treatment.token], ScrollEdgeTreatment.hard.memberValue)

        let edge = State(wrappedValue: ScrollEdgeTreatment.none)
        let lent = try XCTUnwrap(VStack { Text("Row") }.scrollEdge(edge.projectedValue).node.children.last)
        XCTAssertNotNil(lent.driven[ScrollEdgeContract.treatment.token], "driven by the state")
        XCTAssertNil(lent.properties[ScrollEdgeContract.treatment.token], "carried, not described")
        XCTAssertEqual(lent.properties[ScrollEdgeContract.edges.token], SafeAreaEdges.vertical.memberValue,
                       "the top and the bottom unless said")
    }

    /// AN ARRANGEMENT'S INSET STAYS THE ELEMENT IT IS AS PAGES ARE PUSHED AND POPPED.
    func testAnArrangementsInsetStaysItselfAsPagesComeAndGo() throws {
        let path = State(wrappedValue: [1])
        let renders = Renders()
        func tree() -> Node {
            NavigationStack(path.projectedValue) { Text("Root") } destination: { Text("\($0)") }
                .safeAreaInset(edge: .top) { Text("Banner") }
                .node
        }
        let inset = { () -> ElementID? in
            renders.elements.first { $0.type == SafeAreaInsetContract.nodeType }?.id
        }
        renders.render(tree())
        let first = try XCTUnwrap(inset())
        path.wrappedValue = [1, 2, 3]
        renders.render(tree())
        XCTAssertEqual(inset(), first, "pushed")
        path.wrappedValue = []
        renders.render(tree())
        XCTAssertEqual(inset(), first, "popped")
    }
}
