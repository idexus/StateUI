// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A composed view is described again when what it was built with changed, or
// when a state it read changed - and CARRIED, subtree and all, otherwise. Its
// inputs are its stored properties, compared by what they are: a value by
// equality, a lent state by the storage it lends, an object by identity, and a
// closure never - whatever cannot be compared counts as changed.
//
// These count the builds, because that is the only way to tell.

import XCTest
@_spi(Host) @testable import StateUI

private final class Builds {
    var count = 0
}

/// A composed view over one value, counting how often its content runs.
private struct Caption: View {
    let text: String
    let builds: Builds

    var body: some View {
        builds.count += 1
        return Text(text)
    }
}

/// The same, handed a closure - an input nothing can compare.
private struct Pressed: View {
    let text: String
    let builds: Builds
    let tapped: () -> Void

    var body: some View {
        builds.count += 1
        return Button(text).onClicked { tapped() }
    }
}

/// A composed view that READS what it is lent.
private struct Shown: View {
    @Binding var text: String
    let builds: Builds

    var body: some View {
        builds.count += 1
        return Text(text)
    }
}

/// The same, handed one property of a state.
private struct ShownPart: View {
    let text: Binding<String>
    let builds: Builds

    var body: some View {
        builds.count += 1
        return Text(text.wrappedValue)
    }
}

/// A composed view that hands what it is lent straight on, reading nothing.
private struct Typed: View {
    @Binding var text: String
    let builds: Builds

    var body: some View {
        builds.count += 1
        return TextField($text)
    }
}

/// What the handlers of a tap said, in the order they ran.
private final class Heard {
    var said: [String] = []
}

/// A composed view whose own body hears the tap a parent may hear too.
private struct Listening: View {
    let heard: Heard
    let builds: Builds

    var body: some View {
        builds.count += 1
        return Text("listening").onTapped { heard.said.append("body") }
    }
}

/// A composed view a style can be written for, so its parent may write control states on it.
private struct Badge: View, StyleTarget {
    static var nodeType: NodeType { .text }

    let builds: Builds

    var body: some View {
        builds.count += 1
        return Text("badge")
    }
}

/// The same, its own body declaring the state a pointer over it holds.
private struct HoveredBadge: View, StyleTarget {
    static var nodeType: NodeType { .text }

    let builds: Builds

    var body: some View {
        builds.count += 1
        return Text("badge").controlState(.hovered) { $0.opacity(0.5) }
    }
}

/// A composed view that may show one root or another, so what outlives its branch stands on an anchor.
private struct Branching: View {
    let builds: Builds

    var body: some View {
        builds.count += 1
        return shown
    }

    @ViewBuilder private var shown: some View {
        if builds.count > 0 { Text("either") } else { Text("or") }
    }
}

/// One element of a list a view is lent a property of.
private struct Row: Equatable, Sendable {
    var title: String
}

@MainActor
final class CarriedViewTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
    }

    private var changed: Set<ObjectIdentifier> { Renderer.shared.pendingChanges }

    // MARK: - What it was built with

    func testAComposedViewBuiltWithTheSameInputsIsCarried() {
        let renders = Renders()
        let builds = Builds()

        func tree(_ n: Int) -> Node {
            VStack {
                Text("n \(n)")
                Caption(text: "fixed", builds: builds)
            }.node
        }

        renders.render(tree(1))
        XCTAssertEqual(builds.count, 1)

        let patch = renders.render(tree(2))
        XCTAssertEqual(
            builds.count, 1,
            "the stack was described again and the caption's inputs had not moved")
        XCTAssertEqual(patch.children.count, 1, "only the label travels")
    }

    func testAComposedViewBuiltWithANewValueIsDescribedAgain() {
        let renders = Renders()
        let builds = Builds()

        func tree(_ n: Int) -> Node {
            VStack {
                Text("n \(n)")
                Caption(text: "caption \(n)", builds: builds)
            }.node
        }

        renders.render(tree(1))
        let patch = renders.render(tree(2))
        XCTAssertEqual(builds.count, 2, "a value it was built with moved")
        XCTAssertEqual(texts(in: patch).last, .string("caption 2"))
    }

    /// A view lent ANOTHER ELEMENT'S PROPERTY is described again: `$rows[0].title`
    /// and `$rows[1].title` are two parts of one state, each the whole road from it.
    func testAViewLentAnotherElementsPropertyIsDescribedAgain() {
        let renders = Renders()
        let builds = Builds()
        let rows = State([Row(title: "a"), Row(title: "b")])

        func tree(_ selected: Int) -> Node {
            VStack {
                Text("row \(selected)")
                ShownPart(text: rows.projectedValue[selected].title, builds: builds)
            }.node
        }

        renders.render(tree(0))
        let patch = renders.render(tree(1))
        XCTAssertEqual(builds.count, 2, "the view was carried with the first row's title, lent the second's")
        XCTAssertEqual(texts(in: patch).last, .string("b"))
    }

    func testAClosureHandedToAComposedViewCountsAsChanged() {
        let renders = Renders()
        let builds = Builds()

        func tree(_ n: Int) -> Node {
            VStack {
                Text("n \(n)")
                Pressed(text: "fixed", builds: builds) {}
            }.node
        }

        renders.render(tree(1))
        renders.render(tree(2))
        XCTAssertEqual(
            builds.count, 2,
            "a closure cannot be compared, so the view is built as if it had changed")
    }

    // MARK: - What it read

    func testAStateReadInACarriedViewRebuildsItWhenTheStateMoves() {
        let renders = Renders()
        let builds = Builds()
        let text = State("a")
        let other = State(0)

        func tree() -> Node {
            VStack {
                Text("other \(other.wrappedValue)")
                Shown(text: text.projectedValue, builds: builds)
            }.node
        }

        renders.render(tree())
        XCTAssertEqual(builds.count, 1)

        // The stack is the reader of `other` and is described again for it;
        // the view under it is lent the same storage, so it is carried.
        other.wrappedValue = 1
        renders.revisit(changed: changed)
        XCTAssertEqual(builds.count, 1, "the same storage is lent, so nothing here moved")

        // The view READ the text, so it is the reader of it - and the stack,
        // which reads no text, is left alone.
        Renderer.shared.clearInvalidation()
        text.wrappedValue = "b"
        let patch = renders.revisit(changed: changed)
        XCTAssertEqual(builds.count, 2, "the view read what moved")
        XCTAssertEqual(texts(in: patch).first, .string("b"))
    }

    func testAStateHandedOnByACarriedViewRendersNobodyWhenItMoves() {
        let renders = Renders()
        let builds = Builds()
        let text = State("a")
        let other = State(0)

        func tree() -> Node {
            VStack {
                Text("other \(other.wrappedValue)")
                Typed(text: text.projectedValue, builds: builds)
            }.node
        }

        renders.render(tree())
        other.wrappedValue = 1
        renders.revisit(changed: changed)
        XCTAssertEqual(builds.count, 1, "lent the same storage, the field is carried")

        Renderer.shared.clearInvalidation()
        text.wrappedValue = "b"
        XCTAssertFalse(
            Renderer.shared.needsRender,
            "a state handed on is read by nobody, so a write to it asks for nothing")
    }

    // MARK: - What was written on it

    func testAHandlerWrittenOnACarriedViewIsTheNewestOne() throws {
        let renders = Renders()
        let builds = Builds()
        var heard: [Int] = []

        func tree(_ n: Int) -> Node {
            VStack {
                Text("n \(n)")
                Caption(text: "fixed", builds: builds)
                    .onTapped { heard.append(n) }
            }.node
        }

        let first = renders.render(tree(1))
        let id = try XCTUnwrap(first.children.last?.events?["tapped"])

        renders.render(tree(2))
        XCTAssertEqual(builds.count, 1, "the caption is carried")

        XCTAssertTrue(renders.fire(id))
        XCTAssertEqual(
            heard, [2],
            "the handler the parent wrote LAST is the one that runs - a handler captures "
                + "what the parent's closure computed, and that closure ran again")
    }

    func testACarriedViewKeepsTheHandlersItsBodyWrote() throws {
        let renders = Renders()
        let builds = Builds()
        let heard = Heard()

        func tree(_ n: Int) -> Node {
            VStack {
                Text("n \(n)")
                Listening(heard: heard, builds: builds)
                    .onTapped { heard.said.append("parent \(n)") }
            }.node
        }

        let first = renders.render(tree(1))
        let id = try XCTUnwrap(first.children.last?.events?["tapped"])

        renders.render(tree(2))
        XCTAssertEqual(builds.count, 1, "the view is carried")

        XCTAssertTrue(renders.fire(id))
        XCTAssertEqual(heard.said, ["body", "parent 2"], "its body's handler, then the parent's newest")
    }

    func testAChangedModifierOnACarriedViewReachesThePatch() {
        let renders = Renders()
        let builds = Builds()

        func tree(_ n: Int) -> Node {
            VStack {
                Caption(text: "fixed", builds: builds)
                    .opacity(Double(n) / 10)
            }.node
        }

        renders.render(tree(5))
        let patch = renders.render(tree(6))
        XCTAssertEqual(
            patch.children.first?.properties["opacity"], .number(0.6),
            "what is written ON the view is the parent's to change, carried or not")
    }

    func testALawWrittenOnACarriedViewIsTheNewestOne() {
        let renders = Renders()
        let builds = Builds()
        let phase = State(wrappedValue: 0.0)
        let (slow, quick) = (MotionLaw.eased(.milliseconds(900)), MotionLaw.eased(.milliseconds(120)))

        func tree(_ law: MotionLaw) -> Node {
            VStack { Caption(text: "fixed", builds: builds).motionLaw(law, for: phase.projectedValue) }.node
        }

        renders.render(tree(slow))
        renders.render(tree(slow))
        XCTAssertEqual(builds.count, 1, "the same law written again: the caption is carried")

        renders.render(tree(quick))
        let key = ObjectIdentifier(phase.projectedValue.storage)
        XCTAssertEqual(Renderer.shared.motionDeclarations.declared(for: key, part: nil), .one(quick))
    }

    func testALawForAnotherStateAtAGoneOnesIdentityIsAnotherWriting() {
        let law = MotionLaw.eased(.milliseconds(900))
        let standing = State(wrappedValue: 1.0)
        var gone: State<Double>? = State(wrappedValue: 0.0)
        let reused = MotionDeclarations.Key(state: ObjectIdentifier(standing.projectedValue.storage), part: nil)
        let old = gone!.projectedValue.law(law)
        var kept = Node(contract: TextContract.self)
        kept.motionDeclarations = [MotionDeclarations.Declaration(key: reused, mover: old.mover, owner: old.owner)]
        gone = nil

        var fresh = Node(contract: TextContract.self)
        fresh.motionDeclarations = [standing.projectedValue.law(law)]

        XCTAssertFalse(fresh.sameWriting(as: kept), "a carry would keep the gone state's law")
        _ = gone
    }

    func testAnInteractionWrittenOnACarriedViewIsTheNewestOne() throws {
        let renders = Renders()
        let builds = Builds()

        func tree(_ orientations: Orientations) -> Node {
            VStack { Caption(text: "fixed", builds: builds).interaction(.drag(orientations)) }.node
        }

        renders.render(tree(.vertical))
        let patch = renders.render(tree(.horizontal))
        guard case .replace(let program)? = patch.children.first?.interaction else {
            return XCTFail("the interaction the parent wrote last never reached the host")
        }
        XCTAssertEqual(program.drag, HostDrag(orientations: .horizontal, begins: .immediately))
    }

    func testAValueAskedAsACarriedViewIsDescribedIsTheNewestOne() {
        let renders = Renders()
        let builds = Builds()

        func tree(_ n: Int) -> Node {
            VStack {
                Caption(text: "fixed", builds: builds).opacity(1)
                    .setValue(VisualElementContract.opacity, whenDescribed: { Double(n) / 10 })
            }.node
        }

        renders.render(tree(5))
        let patch = renders.render(tree(6))
        XCTAssertEqual(patch.children.first?.properties["opacity"], .number(0.6))
    }

    func testAControlStateWrittenOnACarriedViewIsTheNewestOne() {
        let renders = Renders()
        let builds = Builds()

        func tree(_ n: Int) -> Node {
            VStack { Badge(builds: builds).controlState(.normal) { $0.opacity(Double(n) / 10) } }.node
        }

        renders.render(tree(3))
        renders.render(tree(3))
        XCTAssertEqual(builds.count, 1, "the same state written again: the badge is carried")

        let patch = renders.render(tree(6))
        XCTAssertEqual(patch.children.first?.properties["opacity"], .number(0.6))
    }

    func testAListenerWrittenOnACarriedViewIsTheNewestOne() throws {
        let renders = Renders()
        let builds = Builds()
        var heard: [Int] = []

        func tree(_ n: Int) -> Node {
            VStack { Badge(builds: builds).onControlStateChanged([.pressed]) { _ in heard.append(n) } }.node
        }

        let first = renders.render(tree(1))
        let pressed = try XCTUnwrap(first.children.first?.events?["pressed"])
        renders.render(tree(2))

        Renderer.shared.clearInvalidation()
        XCTAssertTrue(renders.fire(pressed))
        renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(heard, [2], "the listener the parent wrote last is the one that hears")
    }

    func testAHandlerWrittenBesideAStatesFactIsTheNewestOne() throws {
        let renders = Renders()
        let builds = Builds()
        var heard: [Int] = []

        func tree(_ n: Int) -> Node {
            VStack {
                Badge(builds: builds).controlState(.hovered) { $0.opacity(0.5) }.onPointerEntered { heard.append(n) }
            }.node
        }

        let first = renders.render(tree(1))
        let entered = try XCTUnwrap(first.children.first?.events?[.pointerEntered])
        renders.render(tree(2))

        Renderer.shared.clearInvalidation()
        XCTAssertTrue(renders.fire(entered))
        let hovered = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(heard, [2], "the parent's newest handler, once")
        XCTAssertEqual(hovered.children.first?.properties["opacity"], .number(0.5), "and the view hovered")
    }

    func testAHandlerWrittenOnAViewWhoseBodyDeclaresTheStateIsTheNewestOne() throws {
        let renders = Renders()
        let builds = Builds()
        var heard: [Int] = []

        func tree(_ n: Int) -> Node {
            VStack { HoveredBadge(builds: builds).onPointerEntered { heard.append(n) } }.node
        }

        let first = renders.render(tree(1))
        let entered = try XCTUnwrap(first.children.first?.events?[.pointerEntered])
        renders.render(tree(2))

        Renderer.shared.clearInvalidation()
        XCTAssertTrue(renders.fire(entered))
        let hovered = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(heard, [2], "the parent's newest handler, once")
        XCTAssertEqual(hovered.children.first?.properties["opacity"], .number(0.5), "and the view hovered")
    }

    func testAHandlerWrittenOnACarriedViewStandingOnAnAnchorIsTheNewestOne() throws {
        let renders = Renders()
        let builds = Builds()
        var heard: [Int] = []

        func tree(_ n: Int) -> Node {
            VStack { Branching(builds: builds).onDestroying {}.onTapped { heard.append(n) } }.node
        }

        let first = renders.render(tree(1))
        XCTAssertEqual(first.children.first?.type, .anchor)
        let tapped = try XCTUnwrap(first.children.first?.children.first?.events?["tapped"])
        renders.render(tree(2))
        XCTAssertEqual(builds.count, 1, "carried")

        XCTAssertTrue(renders.fire(tapped))
        XCTAssertEqual(heard, [2], "the handler the parent wrote last")
    }

    func testAPhaseWrittenOnACarriedPageViewIsTheNewestOne() throws {
        let renders = Renders()
        let builds = Builds()
        var heard: [Int] = []

        func tree(_ n: Int) -> Node { Node.page(Caption(text: "fixed", builds: builds).onAppearing { heard.append(n) }) }

        let first = renders.render(tree(1))
        let appearing = try XCTUnwrap(first.events?[.appearing])
        renders.render(tree(2))

        XCTAssertTrue(renders.fire(appearing))
        XCTAssertEqual(heard, [2], "the phase the parent wrote last")
    }

    // MARK: - Identity and the message

    func testMovingCarriedViewsReportsOnlyTheirPositions() {
        let renders = Renders()
        let builds = Builds()

        func row(_ text: String) -> Node {
            Caption(text: text, builds: builds).id(text).node
        }

        renders.render(stack([row("a"), row("b")], id: "root"))
        XCTAssertEqual(builds.count, 2)

        let patch = renders.render(stack([row("b"), row("a")], id: "root"))
        XCTAssertEqual(builds.count, 2, "swapping two rows builds neither")
        XCTAssertTrue(patch.arranged)
        XCTAssertEqual(
            patch.children.map(\.id), [.named("b"), .named("a")],
            "the list itself says they swapped")
    }

    func testAResyncDescribesWhatACarriedViewWouldOmit() {
        let renders = Renders()
        let builds = Builds()

        func tree() -> Node {
            stack([Caption(text: "a", builds: builds).id("a").node], id: "root")
        }

        renders.render(tree())
        let resync = renders.renderFromScratch(tree())
        XCTAssertEqual(builds.count, 2, "a complete message builds everything")
        XCTAssertEqual(resync.child("a")?.properties["text"], .string("a"))
    }

    private func texts(in patch: HostPatch) -> [MemberValue] {
        var found: [MemberValue] = []

        func walk(_ patch: HostPatch) {
            if let text = patch.properties[.text] { found.append(text) }
            patch.children.forEach(walk)
        }

        walk(patch)
        return found
    }
}
