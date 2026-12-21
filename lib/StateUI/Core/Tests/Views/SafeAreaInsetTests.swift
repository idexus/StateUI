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

    /// AN INSET IS THE VIEW ITS PARENT PLACES: what is written after it - a panel's length, a grid row, a margin, a
    /// visibility lent by a state - stays on it as it is described, and each of two nested insets keeps its own.
    func testAnInsetKeepsTheViewMembersWrittenAfterIt() throws {
        let shown = State(wrappedValue: true)
        let renders = Renders()
        renders.render(SplitView(.horizontal) {
            Grid { Text("Files") }
                .safeAreaInset(edge: .top, spacing: 0) { Text("Heading") }
                .margin(4)
                .safeAreaInset(edge: .bottom, spacing: 0) { Text("Status") }
                .splitLength(.fixed(240))
                .isVisible(shown.projectedValue)
            Grid {
                Text("Cell")
                Grid { Text("Row") }
                    .safeAreaInset(edge: .start) { Text("Rail") }
                    .gridRow(1)
            }
            ZStack {
                Text("Behind")
                Text("Corner")
                    .safeAreaInset(edge: .end) { Text("Tool") }
                    .area(.proportional(Rect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)))
            }
        }.node)
        let insets = renders.elements.filter { $0.type == SafeAreaInsetContract.nodeType }
        XCTAssertEqual(insets.count, 4)
        let edge = { (node: RenderedNode) in node.properties[SafeAreaInsetContract.edge.token] }
        let outer = try XCTUnwrap(insets.first { edge($0) == SafeAreaEdge.bottom.memberValue })
        let inner = try XCTUnwrap(insets.first { edge($0) == SafeAreaEdge.top.memberValue })
        let rail = try XCTUnwrap(insets.first { edge($0) == SafeAreaEdge.start.memberValue })

        XCTAssertNotNil(outer.properties[ViewContract.splitLength.token], "the panel's length on the outer inset")
        XCTAssertNotNil(outer.driven[VisualElementContract.isVisible.token], "its visibility, lent by a state")
        XCTAssertNil(outer.properties[ViewContract.margin.token], "the margin is the inner one's")
        XCTAssertNotNil(inner.properties[ViewContract.margin.token], "the margin on the inner inset")
        XCTAssertNotNil(rail.properties[ViewContract.gridRow.token], "the grid row on the rail's inset")
        let tool = try XCTUnwrap(insets.first { edge($0) == SafeAreaEdge.end.memberValue })
        XCTAssertNotNil(tool.properties[ViewContract.area.token], "the area on the tool's inset")
    }

    /// AN INSET AROUND AN ARRANGEMENT TAKES NONE OF THE ARRANGEMENT'S MEMBERS: the stack keeps its own, and a view's
    /// member written after the inset stays written on the stack, which takes none, rather than moving onto the inset.
    func testAnArrangementsInsetTakesNoneOfItsMembers() throws {
        let path = State(wrappedValue: [Int]())
        let renders = Renders()
        renders.render(
            NavigationStack(path.projectedValue) { Text("Root") } destination: { Text("\($0)") }
                .barBackground(.red)
                .safeAreaInset(edge: .top) { Text("Banner") }
                .margin(4)
                .node)
        let stack = try XCTUnwrap(renders.elements.first { $0.type == NavigationStackContract.nodeType })
        let inset = try XCTUnwrap(renders.elements.first { $0.type == SafeAreaInsetContract.nodeType })
        XCTAssertNotNil(stack.properties[BarElementContract.barBackground.token], "the stack's bar")
        XCTAssertNil(inset.properties[BarElementContract.barBackground.token], "not its inset's")
        XCTAssertNil(inset.properties[ViewContract.margin.token], "a margin written on the stack never on its inset")
        XCTAssertNil(stack.properties[ViewContract.margin.token], "and left out of the stack, which fills its page")
    }

    /// AN ARRANGEMENT'S INSETS STAY THE ELEMENTS THEY ARE AS A BAR'S ACTION COMES AND GOES BEFORE THEM: a group of
    /// the bar written before them, there one moment and gone the next, takes no inset's place, nor its layer's.
    func testAnArrangementsInsetsStayThemselvesAsABarsActionComesAndGoes() throws {
        let path = State(wrappedValue: [Int]())
        let renders = Renders()
        func tree(sharing: Bool) -> Node {
            NavigationStack(path.projectedValue) { Text("Root") } destination: { Text("\($0)") }
                .toolbar { if sharing { Button("Share") {} } }
                .safeAreaInset(edge: .top) { Text("Announcement") }
                .safeAreaInset(edge: .bottom) { Text("Status") }
                .node
        }
        func insets() -> [ElementID] {
            renders.elements.filter { $0.type == SafeAreaInsetContract.nodeType }.flatMap { [$0.id] + $0.children.map(\.id) }
        }
        renders.render(tree(sharing: false))
        let first = insets()
        XCTAssertEqual(first.count, 4, "two insets, each with its layer")
        renders.render(tree(sharing: true))
        XCTAssertEqual(insets(), first, "an action came before them")
        renders.render(tree(sharing: false))
        XCTAssertEqual(insets(), first, "and went")
    }

    /// AN INSET'S LAYER STAYS ITSELF AS THE VIEW IT HOLDS TAKES OR GIVES UP AN IDENTITY: only the view is made anew.
    func testAnInsetsLayerStaysItselfAsItsViewChangesIdentity() throws {
        let renders = Renders()
        func tree(named: Bool) -> Node {
            VStack {
                (named ? AnyView(Text("Body").id("body")) : AnyView(Text("Body")))
                    .safeAreaInset(edge: .bottom) { Text("Composer") }
            }.node
        }
        func layer() -> ElementID? {
            renders.elements.first { $0.type == SafeAreaInsetContract.nodeType }?.children.last?.id
        }
        renders.render(tree(named: false))
        let first = try XCTUnwrap(layer())
        renders.render(tree(named: true))
        XCTAssertEqual(layer(), first, "the view took an identity")
        renders.render(tree(named: false))
        XCTAssertEqual(layer(), first, "and gave it up")
    }

    /// AN INSET'S OWN LAYER WEARS NO STYLE OF THE APPLICATION'S: a style every ZStack wears dims no inset, while a
    /// ZStack the author writes in it wears it.
    func testAnInsetsOwnLayerWearsNoStyleOfTheSheet() throws {
        let sheet = StyleSheet { Style<ZStack>().opacity(0.5) }
        let renders = Renders()
        renders.render(VStack {
            Text("Body").safeAreaInset(edge: .bottom) { Text("Composer") }
            Text("Body").safeAreaInset(edge: .top) { ZStack { Text("Heading") } }
        }.node, styles: sheet)
        let insets = renders.elements.filter { $0.type == SafeAreaInsetContract.nodeType }
        XCTAssertEqual(insets.count, 2)
        for inset in insets {
            XCTAssertNil(inset.children.last?.properties[VisualElementContract.opacity.token], "the inset's own layer")
        }
        let authored = try XCTUnwrap(insets.last?.children.last?.children.first)
        XCTAssertEqual(authored.type, ZStackContract.nodeType)
        XCTAssertNotNil(authored.properties[VisualElementContract.opacity.token], "the author's ZStack wears it")
    }

    /// TWO INSETS ON ONE EDGE OF A STACK STAY THE ELEMENTS THEY ARE through a push, a pop of several and a
    /// replacement, each its own.
    func testTwoInsetsOnOneEdgeStayThemselvesThroughNavigation() throws {
        let path = State(wrappedValue: [Int]())
        let renders = Renders()
        func tree() -> Node {
            NavigationStack(path.projectedValue) { Text("Root") } destination: { Text("\($0)") }
                .safeAreaInset(edge: .top) { Text("Announcement") }
                .safeAreaInset(edge: .top) { Text("Filter") }
                .node
        }
        func insets() -> [ElementID] {
            renders.elements.filter { $0.type == SafeAreaInsetContract.nodeType }.flatMap { [$0.id] + $0.children.map(\.id) }
        }
        renders.render(tree())
        let first = insets()
        XCTAssertEqual(Set(first).count, 4, "two insets and their layers, each its own")
        for next in [[1, 2, 3], [1], [5]] {
            path.wrappedValue = next
            renders.render(tree())
            XCTAssertEqual(insets(), first, "through \(next)")
        }
    }

    /// A VIEW WHOSE BODY IS A STACK, A STACK OF ANY TYPE AND A CHOICE BETWEEN STACKS EACH KEEP THE STACK WHERE A PAGE
    /// STANDS, the inset its own.
    func testAnInsetAroundAComposedOrErasedArrangementIsItsOwn() {
        let path = State(wrappedValue: [Int]())
        let stack = NavigationStack(path.projectedValue) { Text("Root") } destination: { Text("\($0)") }
        let composed = Holder(stack: stack).safeAreaInset(edge: .top) { Text("Banner") }
        let erased = AnyView(stack).safeAreaInset(edge: .top) { Text("Banner") }
        for (what, view) in [("composed", AnyView(composed)), ("erased", AnyView(erased))] {
            let renders = Renders()
            renders.render(Node.page(view))
            let arranged = renders.elements.first { $0.type == NavigationStackContract.nodeType }
            XCTAssertNotNil(arranged, "\(what): the stack stands")
            XCTAssertEqual(arranged?.children.filter { $0.type == SafeAreaInsetContract.nodeType }.count, 1,
                           "\(what): its inset its own")
            XCTAssertNil(renders.elements.first { $0.type == SafeAreaInsetContract.nodeType && $0.children.count == 2 },
                         "\(what): nothing wrapped")
        }
    }

    /// A SPACING WRITTEN, THEN UNSAID, GOES BACK TO THE PLATFORM'S: the inset and its layer stay themselves.
    func testASpacingUnsaidGoesBackToThePlatforms() throws {
        let renders = Renders()
        func tree(_ spacing: Double?) -> Node {
            VStack { Text("Body").safeAreaInset(edge: .bottom, spacing: spacing) { Text("Composer") } }.node
        }
        renders.render(tree(8))
        let inset = try XCTUnwrap(renders.elements.first { $0.type == SafeAreaInsetContract.nodeType })
        let ids = [inset.id] + inset.children.map(\.id)
        XCTAssertEqual(inset.properties[SafeAreaInsetContract.spacing.token], .number(8))
        let patch = renders.render(tree(nil))
        let again = try XCTUnwrap(renders.elements.first { $0.type == SafeAreaInsetContract.nodeType })
        XCTAssertNil(again.properties[SafeAreaInsetContract.spacing.token], "unsaid")
        XCTAssertTrue(patch.subtree.contains { $0.clearedProperties.contains(SafeAreaInsetContract.spacing.token) },
                      "the host told to clear it")
        XCTAssertEqual([again.id] + again.children.map(\.id), ids, "the same inset")
    }

    /// WORDS ON SCROLL EDGES STAND APART, each the element it is, in the order written - two on one view, one
    /// lent by a state among them.
    func testWordsOnScrollEdgesStandApart() {
        let edge = State(wrappedValue: ScrollEdgeTreatment.none)
        let node = VStack { Text("Row") }
            .scrollEdge(.hard, at: .top)
            .scrollEdge(edge.projectedValue, at: .bottom)
            .scrollEdge(.automatic, at: .top)
            .node
        let words = node.children.filter { $0.type == ScrollEdgeContract.nodeType }
        XCTAssertEqual(words.count, 3, "each its own")
        XCTAssertTrue(words.allSatisfy(\.isDeclaration), "each a declaration")
        XCTAssertEqual(Set(Node.numberingDeclarations(node.children).filter(\.isDeclaration).compactMap(\.key)).count, 3,
                       "each on a path of its own on its owner")
        XCTAssertEqual(words.map { $0.properties[ScrollEdgeContract.edges.token] },
                       [SafeAreaEdges.top.memberValue, SafeAreaEdges.bottom.memberValue, SafeAreaEdges.top.memberValue])
        XCTAssertNotNil(words[1].driven[ScrollEdgeContract.treatment.token], "the second lent by a state")
    }

    /// DECLARATIONS WRITTEN BY A VIEW'S BODY AND BY ITS CALLER STAY APART ON THE ONE OWNER THEY LAND ON: an inset
    /// the body writes on its stack and one the caller writes on the view, two words on scroll edges the same way,
    /// and insets written after a branching stack's anchor - each keeps its element through renders and navigation.
    func testDeclarationsFromABodyAndItsCallerStayApart() throws {
        let path = State(wrappedValue: [Int]())
        let other = State(wrappedValue: false)
        let trees: [(String, () -> Node)] = [
            ("insets", { Announced(path: path.projectedValue).safeAreaInset(edge: .top) { Text("Composer") }.node }),
            ("words", { Worded().scrollEdge(.none, at: .bottom).node }),
            ("anchored", {
                Node(type: "Window", children: [ViewScope {
                    if other.wrappedValue {
                        NavigationStack(path.projectedValue) { Text("Other") } destination: { Text("\($0)") }
                    } else {
                        NavigationStack(path.projectedValue) { Text("Root") } destination: { Text("\($0)") }
                    }
                }
                .onCreated {}
                .safeAreaInset(edge: .top) { Text("Announcement") }
                .safeAreaInset(edge: .top) { Text("Filter") }
                .node])
            }),
        ]
        for (what, tree) in trees {
            path.wrappedValue = []
            let renders = Renders()
            func declared() -> [ElementID] {
                renders.elements.filter {
                    $0.type == SafeAreaInsetContract.nodeType || $0.type == ScrollEdgeContract.nodeType
                }.map(\.id)
            }
            renders.render(tree())
            let first = declared()
            XCTAssertEqual(first.count, 2, "\(what): two declarations")
            renders.render(tree())
            XCTAssertEqual(declared(), first, "\(what): described again")
            path.wrappedValue = [1, 2]
            renders.render(tree())
            XCTAssertEqual(declared(), first, "\(what): pushed")
        }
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

/// A view whose body is the stack it is handed.
private struct Holder: View {
    let stack: NavigationStack
    var body: some View { stack }
}

/// A view whose body is a stack with an inset of its own.
private struct Announced: View {
    let path: Binding<[Int]>
    var body: some View {
        NavigationStack(path) { Text("Root") } destination: { Text("\($0)") }
            .safeAreaInset(edge: .top) { Text("Announcement") }
    }
}

/// A view whose body says a word on its scroll edges.
private struct Worded: View {
    var body: some View {
        VStack { Text("Row") }.scrollEdge(.hard, at: .top)
    }
}
