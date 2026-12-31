// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A handle is pinned by the differ and unpinned by it: these tests drive the differ for real and read where each
// handle stands after every render - on none, on one, on several.

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class ControlHandleTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        _ = drainedActs()
    }

    // MARK: - Kept in a state, handed to a child

    /// A view built again keeps the handle its state holds: the same object, so a handler captured at the first
    /// build acts through the handle the latest build pinned.
    func testAHandleKeptInAStateIsTheSameObjectAcrossBuilds() throws {
        let renders = Renders()
        let tag = State(wrappedValue: 0)
        let seen = Handles()

        renders.render(stack([Owning(tag: tag.projectedValue, seen: seen).node], id: "kept"))
        tag.wrappedValue = 1
        renders.render(
            stack([Owning(tag: tag.projectedValue, seen: seen).node], id: "kept"), changed: Renderer.shared.pendingChanges)

        XCTAssertEqual(seen.editors.count, 2, "the body ran twice")
        XCTAssertTrue(seen.editors[0] === seen.editors[1], "and read one handle")
        XCTAssertEqual(try seen.editors[0].address.target, .values([.string("kept"), .number(1), .string("field")]))
    }

    /// Pinning writes no state: the render that pins a handle leaves nothing changed behind it, and the view
    /// owning the handle is built once.
    func testPinningWritesNoStateAndWakesNoBody() throws {
        let renders = Renders()
        let tag = State(wrappedValue: 0)
        let seen = Handles()

        renders.render(stack([Owning(tag: tag.projectedValue, seen: seen).node], id: "quiet"))

        XCTAssertTrue(Renderer.shared.pendingChanges.isEmpty, "pinning is no write")
        XCTAssertFalse(Renderer.shared.needsRender)
        XCTAssertEqual(seen.editors.count, 1)
    }

    /// A child handed the same handle is carried as its parent builds again; handed another, it is built with the
    /// one it is handed, and the first stands on no view.
    func testAChildUsesTheHandleItIsHanded() throws {
        let renders = Renders()
        let picksRight = State(wrappedValue: false)
        let tag = State(wrappedValue: 0)
        let builds = Builds()
        let left = Control<TextField>()
        let right = Control<TextField>()
        func tree() -> Node {
            stack([Lending(left: left, right: right, picksRight: picksRight.projectedValue, tag: tag.projectedValue,
                builds: builds).node], id: "lent")
        }

        renders.render(tree())
        XCTAssertEqual(builds.count, 1)
        let place = try left.address.target

        tag.wrappedValue = 1
        renders.render(tree(), changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(builds.count, 1, "handed the same handle, the child is carried")

        picksRight.wrappedValue = true
        renders.render(tree(), changed: Renderer.shared.pendingChanges)

        XCTAssertEqual(builds.count, 2, "handed another, it is built with it")
        XCTAssertEqual(try right.address.target, place, "which stands where the first did")
        XCTAssertThrowsError(try left.address.target) { XCTAssertEqual($0 as? StateUIError, .controlOnNoView) }
    }

    // MARK: - A handle moved on a standing field

    /// A standing field given another handle answers through the new one alone: its first handle is on no view,
    /// though the field never left.
    func testAnotherHandleOnAStandingFieldTakesTheFirstOff() throws {
        let renders = Renders()
        let draft = State("Draft")
        let old = Control<TextField>()
        let replacement = Control<TextField>()
        func field(_ handle: Control<TextField>) -> Node {
            TextField(draft.projectedValue).id("editor").control(handle).node
        }

        let first = renders.render(field(old))
        let place = try old.address.target
        XCTAssertEqual(place, .values([.string("editor")]))

        let again = renders.render(field(replacement))

        XCTAssertEqual(again.id, first.id)
        XCTAssertFalse(again.replace, "the host hears an update of the standing field")
        XCTAssertEqual(try replacement.address.target, place)
        XCTAssertThrowsError(try old.address.target) { XCTAssertEqual($0 as? StateUIError, .controlOnNoView) }
    }

    /// A standing field whose handle is taken off keeps standing, and the handle is on no view.
    func testAHandleTakenOffAStandingFieldIsOnNoView() throws {
        let renders = Renders()
        let handle = Control<TextField>()

        let first = renders.render(TextField("Draft").id("bare").control(handle).node)
        _ = try handle.address.target
        let again = renders.render(TextField("Draft").id("bare").node)

        XCTAssertEqual(again.id, first.id)
        XCTAssertFalse(again.replace)
        XCTAssertThrowsError(try handle.address.target) { XCTAssertEqual($0 as? StateUIError, .controlOnNoView) }
    }

    /// A field that leaves takes its handle with it, and one that comes back is another element the handle is
    /// pinned on anew.
    func testAHandleFollowsTheFieldThatLeavesAndReturns() throws {
        let renders = Renders()
        let handle = Control<TextField>()
        func tree(showing: Bool) -> Node {
            stack(showing ? [TextField("Draft").control(handle).node] : [], id: "comes")
        }

        renders.render(tree(showing: true))
        let first = try handle.address.target
        renders.render(tree(showing: false))
        XCTAssertThrowsError(try handle.address.target) { XCTAssertEqual($0 as? StateUIError, .controlOnNoView) }
        renders.render(tree(showing: true))

        XCTAssertNotEqual(try handle.address.target, first, "the field that came back is a new element")
    }

    /// The handle a parent pins on a composed view it carries moves with what the parent writes: the view's body
    /// does not run, and the first handle is on no view.
    func testAHandleWrittenOnACarriedViewMoves() throws {
        let renders = Renders()
        let builds = Builds()
        let first = Control<Framed>()
        let second = Control<Framed>()

        renders.render(stack([Framed(builds: builds).control(first).node], id: "carried"))
        let place = try first.address.target
        renders.render(stack([Framed(builds: builds).control(second).node], id: "carried"))

        XCTAssertEqual(builds.count, 1, "the view is carried")
        XCTAssertEqual(try second.address.target, place)
        XCTAssertThrowsError(try first.address.target) { XCTAssertEqual($0 as? StateUIError, .controlOnNoView) }
    }

    /// A handle written on a view standing under an anchor - one that shows this root or that, with something
    /// that outlives the branch - stands on the view the anchor holds, never on the anchor.
    func testAHandleWrittenOnAnAnchoredViewStandsOnTheViewItHolds() throws {
        let renders = Renders()
        let narrow = true
        let watched = ViewScope {
            if narrow { VStack { Text("Narrow") } } else { HStack { Text("Wide") } }
        }
        .onChanged(1) {}
        let handle = Self.handle(for: watched)
        let anchored = watched.control(handle)

        renders.render(stack([anchored.node], id: "anchored"))

        XCTAssertEqual(anchored.node.built.type, NodeType.anchor, "the view stands under an anchor")
        XCTAssertEqual(handle.address.pins.map(\.type), [NodeType.stack], "and the handle on what the anchor holds")
    }

    // MARK: - On none, on one, on several

    /// One handle on none, one, two, one and none of the views: on none an act throws and nothing is said; on two
    /// both stand, it is said once though nobody acts, and an act throws; back on one, the survivor answers.
    func testAHandleOnSeveralViewsIsSaidOnceAndAnswersAgainOnOne() throws {
        let renders = Renders()
        let handle = Control<ZStack>()
        let other = Control<ZStack>()
        func tree(_ wearing: [String]) -> Node {
            stack(wearing.map { ZStack().id($0).control(handle).node } + [ZStack().id("apart").control(other).node],
                id: "several")
        }
        let apart = MemberValue.values([.string("several"), .string("apart")])

        renders.render(tree([]))
        XCTAssertThrowsError(try handle.address.target) { XCTAssertEqual($0 as? StateUIError, .controlOnNoView) }
        XCTAssertFalse(hasComplained("several/"), "a handle on no view is no slip")

        renders.render(tree(["a"]))
        XCTAssertEqual(try handle.address.target, .values([.string("several"), .string("a")]))

        renders.render(tree(["a", "b"]))
        XCTAssertThrowsError(try handle.address.target) { XCTAssertEqual($0 as? StateUIError, .controlOnSeveralViews) }
        XCTAssertTrue(hasComplained("pinned on 2 views (several/a, several/b)"), "said though nobody acted")
        XCTAssertEqual(try other.address.target, apart, "another handle is its own")

        renders.render(tree(["b", "a"]))
        XCTAssertThrowsError(try handle.address.target) { XCTAssertEqual($0 as? StateUIError, .controlOnSeveralViews) }

        renders.render(tree(["b"]))
        XCTAssertEqual(try handle.address.target, .values([.string("several"), .string("b")]), "the survivor answers")

        renders.render(tree([]))
        XCTAssertThrowsError(try handle.address.target) { XCTAssertEqual($0 as? StateUIError, .controlOnNoView) }
        XCTAssertEqual(try other.address.target, apart)
    }

    /// A view carried without being built keeps the handle its body pinned: a second view taking the same handle
    /// is a second pin, and with the second gone the carried one answers again.
    func testAHandleInACarriedViewCountsAmongSeveral() throws {
        let renders = Renders()
        let builds = Builds()
        let handle = Control<ZStack>()
        func tree(second: Bool) -> Node {
            stack([Wearing(handle: handle, builds: builds).node] + (second ? [ZStack().control(handle).node] : []),
                id: "skipped")
        }

        renders.render(tree(second: false))
        let place = try handle.address.target
        renders.render(tree(second: true))

        XCTAssertEqual(builds.count, 1, "the first view is carried")
        XCTAssertThrowsError(try handle.address.target) { XCTAssertEqual($0 as? StateUIError, .controlOnSeveralViews) }

        renders.render(tree(second: false))
        XCTAssertEqual(builds.count, 1)
        XCTAssertEqual(try handle.address.target, place, "the carried view's pin outlived the second")
    }

    // MARK: - The pins are the tree's

    /// After every render a handle is pinned on exactly the elements of the standing tree that wear it, whatever
    /// was built, carried, replaced or dropped on the way: seeded rounds of slots that each show nothing, a field,
    /// a field under a name, another kind of view in the same place, a composed view pinning a handle itself or
    /// handed one by its parent, each wearing one of three handles or none.
    func testEveryRenderLeavesAHandlePinnedWhereTheTreeWearsIt() throws {
        var random = SplitMix(seed: 0x00C0_FFEE)
        let renders = Renders()
        let builds = Builds()
        let fields = (0..<3).map { _ in Control<TextField>() }
        let stacks = (0..<3).map { _ in Control<ZStack>() }
        let frames = (0..<3).map { _ in Control<Framed>() }

        let nests = (0..<3).map { _ in Control<Nesting>() }

        func slot(_ index: Int) -> Node? {
            let wears = Int.random(in: 0...3, using: &random)
            switch Int.random(in: 0...7, using: &random) {
            case 0: return nil
            case 7:
                // A view whose body's root is another view wearing a handle, the element inside wearing a third.
                let inside = Int.random(in: 0...3, using: &random)
                let own = Int.random(in: 0...3, using: &random)
                let nesting = Nesting(
                    inside: inside == 3 ? nil : frames[inside], own: own == 3 ? nil : stacks[own], builds: builds)
                return wears == 3 ? nesting.id("c\(index)").node : nesting.control(nests[wears]).id("c\(index)").node
            case 1: return wears == 3 ? TextField("f").node : TextField("f").control(fields[wears]).node
            case 2: return wears == 3 ? TextField("n").id("n\(index)").node
                : TextField("n").id("n\(index)").control(fields[wears]).node
            case 3: return wears == 3 ? ZStack().id("n\(index)").node : ZStack().id("n\(index)").control(stacks[wears]).node
            case 4: return wears == 3 ? Framed(builds: builds).node : Wearing(handle: stacks[wears], builds: builds).node
            case 5: return wears == 3 ? Framed(builds: builds).id("c\(index)").node
                : Framed(builds: builds).control(frames[wears]).id("c\(index)").node
            default: return stack(
                [wears == 3 ? ZStack().node : ZStack().control(stacks[wears]).node], id: "inner\(index)")
            }
        }

        for round in 0..<400 {
            renders.render(stack((0..<5).compactMap(slot), id: "seeded"))

            let worn = renders.wearing()
            let addresses = fields.map(\.address) + stacks.map(\.address) + frames.map(\.address) + nests.map(\.address)
            for address in addresses {
                let standing = (worn[ObjectIdentifier(address)] ?? []).map { "\($0)" }.sorted()
                XCTAssertEqual(address.pins.map { "\($0.place)" }.sorted(), standing, "round \(round)")
            }
            if testRun?.failureCount ?? 0 > 0 { break }
        }
    }

    /// A view whose body's root is another view wearing a handle: the handle written between the two is pinned on
    /// the element both make, beside the one the parent wrote and the element's own - three handles on one
    /// control - and each follows what its own writer writes next.
    func testAHandleOnAViewThatIsAnotherViewsRootIsPinnedOnTheirElement() throws {
        let renders = Renders()
        let builds = Builds()
        let outer = Control<Nesting>()
        let inside = (first: Control<Framed>(), second: Control<Framed>())
        let own = Control<ZStack>()
        func tree(_ worn: Control<Framed>?, outer: Control<Nesting>?) -> Node {
            let nesting = Nesting(inside: worn, own: own, builds: builds)
            return stack([outer.map { nesting.control($0).id("nest").node } ?? nesting.id("nest").node], id: "nested")
        }
        let place: [ElementID] = [.named("nested"), .named("nest")]

        renders.render(tree(inside.first, outer: outer))
        XCTAssertEqual(inside.first.address.pins.map(\.place), [place], "the handle between the two views")
        XCTAssertEqual(outer.address.pins.map(\.place), [place])
        XCTAssertEqual(own.address.pins.map(\.place), [place])

        renders.render(tree(inside.second, outer: outer))
        XCTAssertTrue(inside.first.address.pins.isEmpty, "the view inside wears another handle now")
        XCTAssertEqual(inside.second.address.pins.map(\.place), [place])
        XCTAssertEqual(outer.address.pins.count, 1)

        renders.render(tree(inside.second, outer: nil))
        XCTAssertTrue(outer.address.pins.isEmpty, "the parent wrote none this time")
        XCTAssertEqual(inside.second.address.pins.map(\.place), [place], "which is nothing to the handle inside")

        renders.render(tree(nil, outer: nil))
        XCTAssertTrue(inside.second.address.pins.isEmpty)
        XCTAssertEqual(own.address.pins.map(\.place), [place])

        renders.render(stack([], id: "nested"))
        XCTAssertTrue(own.address.pins.isEmpty)
    }

    /// A resync describes everything and matches everything: each handle stays one pin, where it stood.
    func testAResyncKeepsEachPin() throws {
        let renders = Renders()
        let panel = Control<ZStack>()
        let builds = Builds()
        let inner = Control<ZStack>()
        let tree = stack([ZStack().control(panel).node, Wearing(handle: inner, builds: builds).node], id: "root")

        renders.render(tree)
        let wore = renders.wearing()
        renders.renderFromScratch(tree)

        XCTAssertEqual(panel.address.pins.map(\.place), [[.named("root"), .numbered(1)]])
        XCTAssertEqual(inner.address.pins.map(\.place), [[.named("root"), .numbered(2)]])
        XCTAssertEqual(renders.wearing(), wore, "the tree wears what it wore")
    }

    /// Two instances of one composed view are two elements, and the handle each keeps in its state is pinned on its
    /// own - a handle is an instance's, where a name is everyone's.
    func testTwoInstancesOfAViewKeepAHandleEach() throws {
        let renders = Renders()
        let first = Panelled(), second = Panelled()

        renders.render(stack([first.node, second.node], id: "root"))

        XCTAssertFalse(first.panel === second.panel)
        XCTAssertEqual(try first.panel.address.target, .values([.string("root"), .number(1)]))
        XCTAssertEqual(try second.panel.address.target, .values([.string("root"), .number(2)]))
    }

    /// A model keeps a handle beside its state as a view does, and the handle is pinned on the field a view puts
    /// it on - the walk never enters the model, which the view's `@State` keeps.
    func testAModelsHandleIsPinnedOnTheFieldItIsPutOn() throws {
        let renders = Renders()
        let page = FormPage()

        renders.render(stack([page.node], id: "root"))

        XCTAssertEqual(try page.form.field.address.target, .values([.string("root"), .number(1)]))
    }

    // MARK: - Who keeps whom

    /// A handle keeps no tree: what a pinned element holds is let go with the tree, the handle still held.
    func testAHandleKeepsNoTreeAlive() {
        let handle = Control<ZStack>()
        weak var held: Held?

        do {
            let renders = Renders()
            let strong = Held()
            held = strong
            renders.render(stack([ZStack().control(handle).onCreated { _ = strong }.node], id: "let-go"))
            XCTAssertEqual(handle.address.pins.count, 1)
        }

        XCTAssertNil(held, "the tree went, and the handle held nothing of it")
    }

    /// A tree wearing a handle keeps the handle's address, never the handle: let go by its owner, the handle is
    /// gone while its control still stands.
    func testATreeWearingAHandleKeepsNoHandleAlive() {
        let renders = Renders()
        weak var handle: Control<ZStack>?

        do {
            let strong = Control<ZStack>()
            handle = strong
            renders.render(stack([ZStack().control(strong).node], id: "worn"))
        }

        XCTAssertNil(handle, "nothing in the tree holds the handle")
        XCTAssertEqual(renders.wearing().count, 1, "though the element still wears its address")
    }

    /// A view that leaves lets go of the handle its state kept: with the view gone, nothing holds it.
    func testAViewThatLeavesLetsItsHandleGo() {
        let renders = Renders()
        let tag = State(wrappedValue: 0)
        let seen = Handles()
        weak var handle: Control<TextField>?

        renders.render(stack([Owning(tag: tag.projectedValue, seen: seen).node], id: "owner"))
        handle = seen.editors.first
        seen.editors.removeAll()
        XCTAssertNotNil(handle)

        renders.render(stack([], id: "owner"))

        XCTAssertNil(handle, "its state went with the view, and the handle with it")
    }

    // MARK: - The act

    /// `focus()` through a handle on one field is queued with where the field stands; through one on no view or
    /// on several it throws, and nothing is queued.
    func testFocusIsSentForOneViewAndNeverForNoneOrSeveral() async throws {
        let renders = Renders()
        let old = Control<TextField>()
        let handle = Control<TextField>()
        func tree(_ ids: [String], _ wearing: Control<TextField>) -> Node {
            stack(ids.map { TextField("Draft").id($0).control(wearing).node }, id: "act")
        }

        renders.render(tree(["one"], old))
        renders.render(tree(["one"], handle))
        _ = drainedActs()

        let focusing = Task.immediate { @MainActor in try await handle.focus() }
        let queued = drainedActs()
        XCTAssertEqual(queued.map(\.name), ["FocusElement.focus"])
        XCTAssertEqual(queued.first?.arguments, [.values([.string("act"), .string("one")])])
        for id in queued.compactMap(\.completion) {
            ReplyBuffer.current = .finished([.bool(false)])
            _ = Renderer.shared.dispatch(id)
        }
        stateUIRunJobs()
        let took = try await focusing.value
        XCTAssertFalse(took, "a field that refuses the focus answers false, and nothing throws")

        await assertThrows(.controlOnNoView) { try await old.focus() }

        renders.render(tree(["one", "two"], handle))
        await assertThrows(.controlOnSeveralViews) { try await handle.focus() }

        XCTAssertTrue(drainedActs().isEmpty, "an act that could not name its one view is never queued")
    }

    /// A handle for a view of `view`'s type, which a test of a generic view cannot spell.
    private static func handle<Shown: View>(for view: Shown) -> Control<Shown> { Control<Shown>() }

    /// The act throws `expected` before it suspends: one that was queued instead is answered here, so a test of a
    /// missing throw fails and never waits for a host.
    private func assertThrows(
        _ expected: StateUIError, _ act: @escaping @MainActor () async throws -> Bool, line: UInt = #line
    ) async {
        let attempt = Task.immediate { @MainActor in try await act() }
        for id in drainedActs().compactMap(\.completion) {
            XCTFail("the act was queued where it must throw \(expected)", line: line)
            ReplyBuffer.current = .finished([.bool(false)])
            _ = Renderer.shared.dispatch(id)
        }
        stateUIRunJobs()
        do {
            _ = try await attempt.value
            XCTFail("the act must throw \(expected)", line: line)
        } catch {
            XCTAssertEqual(error as? StateUIError, expected, line: line)
        }
    }

    /// EVERY WALK ENDS ALIKE: the handles a clean walk pinned are let go of, and those the last tree wore.
    func testACleanWalkFinishesItsPins() {
        let differ = Differ()
        let tag = State(wrappedValue: 0)
        let seen = Handles()
        let page = Owning(tag: tag.projectedValue, seen: seen)

        var root = differ.reconcile(
            nil, with: stack([page.node], id: "page")).node
        XCTAssertTrue(differ.repinned.isEmpty)

        for value in 1...64 {
            Renderer.shared.clearInvalidation()
            tag.wrappedValue = value
            root = differ.revisit(
                root, changed: Renderer.shared.pendingChanges).node
        }

        XCTAssertEqual(seen.editors.count, 65)
        XCTAssertEqual(differ.repinned.count, 0,
                       "the clean walks kept their control addresses")

        differ.release(root)
        XCTAssertTrue(differ.repinned.isEmpty,
                      "the last tree left its pins on the differ")
    }
}

/// The handles a view's body read, in the order it ran.
@MainActor
private final class Handles {
    var editors: [Control<TextField>] = []
}

/// How many times a body ran.
private final class Builds {
    var count = 0
}

/// Something a tree's handler holds, to see whether the tree is still held.
private final class Held: Sendable {}

/// A view keeping a handle in its state, as an application does, and reading a state so a write builds it again.
private struct Owning: View {
    @State private var editor = Control<TextField>()
    @Binding var tag: Int
    let seen: Handles

    var body: some View {
        seen.editors.append(editor)
        return VStack {
            Text("\(tag)")
            TextField("Draft").id("field").control(editor)
        }
    }
}

/// A view handed a handle, pinning it on a field of its own.
private struct Lent: View {
    let editor: Control<TextField>
    let builds: Builds

    var body: some View {
        builds.count += 1
        return TextField("Draft").control(editor)
    }
}

/// A view handing a child one of two handles, and reading a state of its own.
private struct Lending: View {
    let left: Control<TextField>
    let right: Control<TextField>
    @Binding var picksRight: Bool
    @Binding var tag: Int
    let builds: Builds

    var body: some View {
        let shown = "\(tag)"
        return VStack {
            Text(shown)
            Lent(editor: picksRight ? right : left, builds: builds)
        }
    }
}

/// A composed view a parent pins a handle on.
private struct Framed: View {
    var own: Control<ZStack>?
    let builds: Builds

    var body: some View {
        builds.count += 1
        return own.map { AnyView(ZStack().control($0)) } ?? AnyView(ZStack())
    }
}

/// A composed view keeping a handle of its own for its panel.
private struct Panelled: View {
    @State var panel = Control<ZStack>()

    var body: some View {
        ZStack().control(panel)
    }
}

/// A model: its words, and the handle of the field that shows them.
@MainActor
private final class Form {
    @State var name = ""
    @State private var editor = Control<TextField>()

    var field: Control<TextField> { editor }
}

/// A page showing its model's words in a field wearing the model's handle.
private struct FormPage: View {
    @State var form = Form()

    var body: some View {
        TextField(form.$name).control(form.field)
    }
}

/// A composed view pinning the handle it is handed on its own root.
private struct Wearing: View {
    let handle: Control<ZStack>
    let builds: Builds

    var body: some View {
        builds.count += 1
        return ZStack().control(handle)
    }
}

/// A composed view whose body's root is another composed view, wearing the handle it is handed; the element both
/// make wears a handle of its own.
private struct Nesting: View {
    let inside: Control<Framed>?
    let own: Control<ZStack>?
    let builds: Builds

    var body: some View {
        let framed = Framed(own: own, builds: builds)
        return inside.map { AnyView(framed.control($0)) } ?? AnyView(framed)
    }
}
