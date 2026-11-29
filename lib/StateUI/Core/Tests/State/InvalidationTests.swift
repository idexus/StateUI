// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A render that knows WHICH state changed rebuilds the views that read it and
// leaves the rest of the tree alone. These count the builds, because a body
// that runs when it should not - and one that fails to run when it should -
// look identical in the patch.
//
// The mechanism under test is in ReadScope.swift (reads), Renderer
// (changes and the choice of path) and Differ.revisit (the walk). The promise
// the whole thing rests on: a view is built again when its own recorded reads
// moved OR when its parent, built again, hands it other inputs - never skipped
// on a guess, and carried where nothing it stands on moved.

import XCTest
@_spi(Host) @testable import StateUI

/// Counts how often a body ran. A class, so the Mirror walk that collects
/// state boxes leaves it alone.
private final class Builds {
    var count = 0
}

/// A composed view reading ONE of two states it is handed, by a decision the
/// test flips - the `decision ? first : second` shape.
private final class Chooses: View {
    let first: State<Int>
    let second: State<Int>
    @State var decision = true

    init(first: State<Int>, second: State<Int>) {
        self.first = first
        self.second = second
    }

    var body: some View {
        AnyView(node: label("\(decision ? first.wrappedValue : second.wrappedValue)"))
    }
}

/// A composed view that reads a state it is HANDED - a live reader of it for
/// as long as it stands in a tree.
private struct Shows: View {
    let state: State<Int>

    var body: some View {
        AnyView(node: label("\(state.wrappedValue)"))
    }
}

/// A composed view that reads its own `@State` and counts its builds.
private struct Tile: View {
    let builds: Builds
    let tag: String
    @State var n = 0

    var body: some View {
        builds.count += 1
        return AnyView(node: label("\(tag)\(n)"))
    }
}

/// A parent whose body builds a Tile afresh each time it runs.
private struct Panel: View {
    let builds: Builds
    let child: Builds
    @State var title = "t"

    var body: some View {
        builds.count += 1
        return AnyView(node: stack([label(title), Tile(builds: child, tag: "c").node]))
    }
}

/// A parent that hands its own state to the child as a plain value.
private struct Handing: View {
    let builds: Builds
    let child: Builds
    @State var title = "t"

    var body: some View {
        builds.count += 1
        return AnyView(node: stack([label(title), Tile(builds: child, tag: title).node]))
    }
}

/// Owns a flag it never reads - only lends. The reader is what depends on it.
private struct FlagOwner: View {
    let builds: Builds
    let reader: Builds
    @State var flag = false

    var body: some View {
        builds.count += 1
        return AnyView(node: stack([FlagReader(builds: reader, flag: $flag).node]))
    }
}

private struct FlagReader: View {
    let builds: Builds
    @Binding var flag: Bool

    var body: some View {
        builds.count += 1
        return AnyView(node: label("\(flag)"))
    }
}

/// A button whose taps are the proof that handlers survive being carried.
///
/// The handler captures the view's own `@State` box, exactly as an
/// application's does - a write through it is tracked, so the walk after a
/// tap has something to act on.
private struct TapCounter: View {
    @State var count = 0

    var body: some View {
        Button("Count: \(count)").onClicked { count += 1 }
    }
}

/// Its body's ROOT depends on its own state - a Button in one state, a Text
/// in the other. No stored class here: in the test package a handler closure
/// capturing a plain class inside a `body` getter hops to MainActor
/// silently, so state stays in `@State` boxes the way an application holds it.
private struct Switcher: View {
    @State var editing = false
    @State var taps = 0

    var body: some View {
        if editing {
            Button("done").onClicked { taps += 1 }
        } else {
            Text("view \(taps)")
        }
    }
}

/// A builder `if` with no `else`, and a sibling AFTER it - the case `Node.key`
/// exists for: matched by position alone, the sibling would move whenever the
/// branch appears.
private struct Fields: View {
    @State var editing = false

    var body: some View {
        VStack {
            if editing {
                Text("banner")
            }

            Text("sibling")
        }
    }
}

/// A `ForEach` whose length IS the state, each row named with `.id()`.
private struct RowList: View {
    @State var n = 2

    var body: some View {
        VStack {
            ForEach(0..<n) { i in
                Text("row \(i)").id("r\(i)")
            }
        }
    }
}

/// A view holding another, each with state of its own - the walk has to find
/// a dirty view DEEP under clean ancestors, not only beside the root.
private struct Outer: View {
    let builds: Builds
    let innerBuilds: Builds
    let innerCount: State<Int>
    @State var title = "t"

    var body: some View {
        builds.count += 1
        return AnyView(node: stack([label(title), Inner(builds: innerBuilds, count: innerCount).node]))
    }
}

private struct Inner: View {
    let builds: Builds
    let count: State<Int>

    var body: some View {
        builds.count += 1
        return AnyView(node: label("inner \(count.wrappedValue)"))
    }
}

/// A view holding the choice its content shows - the shape a tabbed sample
/// page has - so the state is read inside the container the view is made of,
/// once the view's body has returned.
private struct Tabbed: View {
    @State var showing = 0

    var body: some View {
        Grid {
            Text("one").isVisible(showing == 0).gridRow(1).id("one")
            Text("two").isVisible(showing == 1).gridRow(1).id("two")
        }
    }
}

/// How often each of two views stacked on one element built its body, and the inner one's write - a class, so the
/// views hold it without being walked for state.
@MainActor
private final class StackedBuilds {
    var outer = 0
    var inner = 0
    var raise: () -> Void = {}
}

/// A view whose body is another view, reading nothing of its own.
private struct Holding: View {
    let builds: StackedBuilds

    var body: some View {
        builds.outer += 1
        return Raising(builds: builds)
    }
}

/// A view of its own state, which it reads.
private struct Raising: View {
    let builds: StackedBuilds
    @State private var level = 0

    var body: some View {
        builds.inner += 1
        let level = $level
        builds.raise = { level.wrappedValue += 1 }
        return Text("\(self.level)")
    }
}

/// A view between the outer and the inner, of its own state, which it hands the inner one.
private struct Middle: View {
    let builds: StackedBuilds
    let middleBuilds: StackedBuilds
    @State private var step = 0

    var body: some View {
        middleBuilds.outer += 1
        let step = $step
        middleBuilds.raise = { step.wrappedValue += 1 }
        return Raising(builds: builds).id(self.step)
    }
}

/// Three views stacked on one element: the outer reading nothing, the middle and the inner each their own.
private struct Three: View {
    let builds: StackedBuilds
    let middleBuilds: StackedBuilds
    let outerBuilds: StackedBuilds

    var body: some View {
        outerBuilds.outer += 1
        return Middle(builds: builds, middleBuilds: middleBuilds)
    }
}

/// What an outer view provides to the view its body ends on.
@MainActor
private final class Greeting {
    @State var words = "hello"
}

/// A view providing a greeting to the inner view its body ends on, reading nothing of it.
private struct Providing: View {
    let builds: StackedBuilds
    let greeting: Greeting

    var body: some View {
        builds.outer += 1
        return Greeted(builds: builds).environment(greeting)
    }
}

/// A view reading what it was provided, and a state of its own.
private struct Greeted: View {
    let builds: StackedBuilds
    @Environment var greeting: Greeting
    @State private var level = 0

    var body: some View {
        builds.inner += 1
        let level = $level
        builds.raise = { level.wrappedValue += 1 }
        return Text("\(greeting.words) \(self.level)")
    }
}

@MainActor
final class InvalidationTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
    }

    /// What a test hands the walk: the changes the writes since the last
    /// render left with the renderer.
    private var changed: Set<ObjectIdentifier> { Renderer.shared.pendingChanges }

    // MARK: - The clean walk

    /// THE VIEW A BODY ENDS ON IS BUILT FOR ITS OWN STATE ALONE: the two stand on one element, and a write to what
    /// the inner one read builds the inner body again, never the outer one, which read nothing of it.
    func testTheViewABodyEndsOnIsBuiltForItsOwnStateAlone() {
        let renders = Renders()
        let builds = StackedBuilds()
        renders.render(Holding(builds: builds).node)
        XCTAssertEqual([builds.outer, builds.inner], [1, 1])

        builds.raise()
        let patch = renders.revisit(changed: changed)

        XCTAssertEqual(builds.inner, 2, "the inner body, for what it read")
        XCTAssertEqual(builds.outer, 1, "and not the outer one, which read nothing of it")
        XCTAssertEqual(patch.subtree.first { $0.type == .text }?.properties[.text], .string("1"))
    }

    /// OF THREE VIEWS ON ONE ELEMENT, a write builds from the outermost that read it: the middle one's builds it and
    /// the inner one, never the outer; the inner one's builds it alone.
    func testOfThreeViewsAWriteBuildsFromTheOutermostThatReadIt() {
        let renders = Renders()
        let (inner, middle, outer) = (StackedBuilds(), StackedBuilds(), StackedBuilds())
        renders.render(Three(builds: inner, middleBuilds: middle, outerBuilds: outer).node)

        inner.raise()
        _ = renders.revisit(changed: changed)
        Renderer.shared.clearInvalidation()
        XCTAssertEqual([outer.outer, middle.outer, inner.inner], [1, 1, 2], "the inner one's state: it alone")

        middle.raise()
        _ = renders.revisit(changed: changed)
        XCTAssertEqual([outer.outer, middle.outer], [1, 2], "the middle one's: it and what it holds, never the outer")
    }

    /// A VIEW BUILT ALONE SEES WHAT THE VIEWS OUTSIDE IT PROVIDED, as it did when they built it.
    func testAViewBuiltAloneSeesWhatTheViewsOutsideItProvided() {
        let renders = Renders()
        let builds = StackedBuilds()
        renders.render(Providing(builds: builds, greeting: Greeting()).node)

        builds.raise()
        let patch = renders.revisit(changed: changed)

        XCTAssertEqual([builds.outer, builds.inner], [1, 2])
        XCTAssertEqual(patch.subtree.first { $0.type == .text }?.properties[.text], .string("hello 1"))
    }

    func testAChangedStateRebuildsOnlyTheViewThatReadIt() {
        let renders = Renders()
        let a = Builds(), b = Builds()
        let left = Tile(builds: a, tag: "L")
        let right = Tile(builds: b, tag: "R")

        renders.render(stack([left.node, right.node], id: "root"))
        XCTAssertEqual(a.count, 1)
        XCTAssertEqual(b.count, 1)

        right.n = 42

        let patch = renders.revisit(changed: changed)

        XCTAssertEqual(a.count, 1, "nothing the left tile reads has changed")
        XCTAssertEqual(b.count, 2, "the right tile read what moved")
        XCTAssertEqual(patch.child(.numbered(2))?.properties["text"], .string("R42"))
        XCTAssertNil(patch.child(.numbered(1)), "the message says nothing about the left tile")
    }

    func testACleanWalkWithNothingDirtyBuildsNothing() {
        let renders = Renders()
        let a = Builds()
        let tile = Tile(builds: a, tag: "x")

        renders.render(stack([tile.node], id: "root"))

        let patch = renders.revisit(changed: [])

        XCTAssertEqual(a.count, 1)
        XCTAssertTrue(patch.isEmpty, "a walk that found nothing says nothing")
    }

    func testAParentRebuiltCarriesAChildBuiltWithTheSameInputs() {
        let renders = Renders()
        let parent = Builds(), child = Builds()
        let panel = Panel(builds: parent, child: child)

        renders.render(stack([panel.node], id: "root"))
        XCTAssertEqual(parent.count, 1)
        XCTAssertEqual(child.count, 1)

        panel.title = "T"

        renders.revisit(changed: changed)

        // A rebuilt parent writes a FRESH placeholder for its child, with
        // freshly computed inputs - and the child compares them against the
        // ones it stands on. The same inputs, nothing read that moved: the
        // child is carried.
        XCTAssertEqual(parent.count, 2)
        XCTAssertEqual(child.count, 1)
    }

    func testAParentRebuiltRebuildsAChildItHandsSomethingNew() {
        let renders = Renders()
        let parent = Builds(), child = Builds()
        let panel = Handing(builds: parent, child: child)

        renders.render(stack([panel.node], id: "root"))
        panel.title = "T"
        let patch = renders.revisit(changed: changed)

        // The child was built with the title, and the title moved.
        XCTAssertEqual(parent.count, 2)
        XCTAssertEqual(child.count, 2)
        XCTAssertEqual(
            patch.child(.numbered(1))?.child(.numbered(3))?.properties["text"], .string("T0"))
    }

    func testAParentsRebuildSendsOnlyWhatChanged() {
        let renders = Renders()
        let parent = Builds(), child = Builds()
        let panel = Panel(builds: parent, child: child)

        renders.render(stack([panel.node], id: "root"))

        panel.title = "T"
        let patch = renders.revisit(changed: changed)

        // The child was CARRIED - built with the same inputs - so the message
        // carries the title's label and nothing else.
        XCTAssertEqual(child.count, 1)
        XCTAssertEqual(
            patch.child(.numbered(1))?.child(.numbered(2))?.properties["text"], .string("T"))
        XCTAssertNil(
            patch.child(.numbered(1))?.child(.numbered(3))?.properties["text"],
            "the child's text did not change, so the rebuild sent nothing for it")
    }

    func testABindingWriteDirtiesTheReaderNotTheOwner() {
        let renders = Renders()
        let owner = Builds(), reader = Builds()
        let view = FlagOwner(builds: owner, reader: reader)

        renders.render(stack([view.node], id: "root"))
        XCTAssertEqual(owner.count, 1)
        XCTAssertEqual(reader.count, 1)

        view.flag = true

        let patch = renders.revisit(changed: changed)

        XCTAssertEqual(owner.count, 1, "the owner lends the flag and never reads it")
        XCTAssertEqual(reader.count, 2, "the reader's build read it through the binding")
        XCTAssertEqual(
            patch.child(.numbered(1))?.child(.numbered(2))?.properties["text"], .string("true"))
    }

    func testHandlersSurviveTheCleanWalk() {
        let renders = Renders()
        let view = TapCounter()

        let first = renders.render(stack([view.node], id: "root"))
        let id = first.child(.numbered(1))?.events?["clicked"]
        XCTAssertNotNil(id)

        // Walks that carry the button over untouched.
        renders.revisit(changed: [])
        renders.revisit(changed: [])

        XCTAssertTrue(renders.fire(id!), "a carried element keeps its handlers registered")

        // The tap wrote tracked state, so the walk that follows knows exactly
        // which view to build again - the whole loop, closed.
        let patch = renders.revisit(changed: changed)
        XCTAssertEqual(patch.child(.numbered(1))?.properties["text"], .string("Count: 1"))
    }

    // MARK: - Builder paths under the clean walk

    /// A view's own state, read inside the container it is made of.
    ///
    /// The read happens when the DIFFER runs the container's content, which is
    /// after the body that wrote it has returned - and it is the VIEW's read:
    /// the view is built again when the state moves, and the panels move with
    /// it, on the page it is shown on.
    ///
    /// What it looks like when the read is recorded nowhere: the panels stand
    /// still while everything with state of its own beside them - a tab strip
    /// reading the same value through a binding - moves.
    func testAViewsStateReadInsideItsContainerMovesThePanels() {
        let renders = Renders()
        let page = Tabbed()

        let first = renders.render(Node.page(page))
        let grid = first.children.first
        XCTAssertEqual(grid?.child("one")?.properties["isVisible"], .bool(true))
        XCTAssertEqual(grid?.child("two")?.properties["isVisible"], .bool(false))

        page.showing = 1
        let patch = renders.revisit(changed: changed)

        let moved = patch.children.first
        XCTAssertEqual(moved?.child("one")?.properties["isVisible"], .bool(false))
        XCTAssertEqual(moved?.child("two")?.properties["isVisible"], .bool(true))
    }

    func testABranchSwitchUnderTheCleanWalkReplacesAndForgetsItsHandler() {
        let renders = Renders()
        let view = Switcher()

        let first = renders.render(stack([view.node], id: "root"))
        XCTAssertEqual(first.child(.numbered(1))?.properties["text"], .string("view 0"))

        view.editing = true
        let toButton = renders.revisit(changed: changed)

        XCTAssertEqual(toButton.child(.numbered(1))?.replace, true,
                       "a Text cannot become a Button by patching")
        let id = toButton.child(.numbered(1))?.events?["clicked"]
        XCTAssertNotNil(id)

        // The tap writes `taps` - which THIS branch does not read, so the walk
        // that follows finds nothing to rebuild. That is the promise, not a
        // miss: nothing on screen shows the value.
        Renderer.shared.clearInvalidation()
        XCTAssertTrue(renders.fire(id!))
        let afterTap = renders.revisit(changed: changed)
        XCTAssertTrue(afterTap.isEmpty, "nothing shown depends on the count yet")

        // Switching back reads it - and shows the tap that landed meanwhile,
        // because the state survived both branch switches.
        Renderer.shared.clearInvalidation()
        view.editing = false
        let toLabel = renders.revisit(changed: changed)
        XCTAssertEqual(toLabel.child(.numbered(1))?.properties["text"], .string("view 1"))

        // The button is gone, and so is its handler - kept, it would be the
        // registry's leak.
        XCTAssertFalse(renders.fire(id!), "a handler of a branch that left is forgotten")
    }

    func testAnIfWithNoElseKeepsItsSiblingUnderTheCleanWalk() {
        let renders = Renders()
        let view = Fields()

        renders.render(stack([view.node], id: "root"))

        view.editing = true
        let patch = renders.revisit(changed: changed)

        // The sibling moved from 0 to 1 and nothing else about it changed: no
        // replace, no properties - it kept its element, riding the arranged
        // list as a stub, and with it whatever a control holds. The banner is
        // the one new child.
        let stackPatch = patch.child(.numbered(1))
        let sibling = stackPatch?.child(.numbered(2))
        XCTAssertEqual(stackPatch?.children.map(\.id), [.numbered(3), .numbered(2)],
                       "the banner above, the sibling below - the list is the order")
        XCTAssertEqual(sibling?.replace, false)
        XCTAssertEqual(sibling?.properties.isEmpty, true)
        XCTAssertEqual(stackPatch?.child(.numbered(3))?.properties["text"], .string("banner"))

        Renderer.shared.clearInvalidation()
        view.editing = false
        let back = renders.revisit(changed: changed)

        XCTAssertEqual(back.child(.numbered(1))?.arranged, true)
        XCTAssertEqual(back.child(.numbered(1))?.children.map(\.id), [.numbered(2)],
                       "the banner is simply no longer in the list")
    }

    func testAForGrownByItsStateSendsOnlyTheNewRow() {
        let renders = Renders()
        let view = RowList()

        renders.render(stack([view.node], id: "root"))

        view.n = 3
        let grown = renders.revisit(changed: changed)

        let stackPatch = grown.child(.numbered(1))
        XCTAssertEqual(stackPatch?.child("r2")?.properties["text"], .string("row 2"))
        XCTAssertEqual(stackPatch?.child("r0")?.isEmpty, true,
                       "an unchanged row rides the arranged list as a stub")
        XCTAssertEqual(stackPatch?.child("r1")?.isEmpty, true)
        XCTAssertEqual(stackPatch?.children.count, 3)

        Renderer.shared.clearInvalidation()
        view.n = 1
        let shrunk = renders.revisit(changed: changed)

        XCTAssertEqual(shrunk.child(.numbered(1))?.children.map(\.id), [.named("r0")],
                       "the rows that left are the ones the complete list no longer names")
    }

    func testADirtyViewIsFoundDeepUnderCleanAncestors() {
        let renders = Renders()
        let outer = Builds(), inner = Builds()
        let count = State(0)
        let view = Outer(builds: outer, innerBuilds: inner, innerCount: count)

        renders.render(stack([view.node], id: "root"))
        XCTAssertEqual(outer.count, 1)
        XCTAssertEqual(inner.count, 1)

        // The inner view's state changes; the outer never read it.
        count.wrappedValue = 7
        let patch = renders.revisit(changed: changed)

        XCTAssertEqual(outer.count, 1, "the outer view was not even walked into a build")
        XCTAssertEqual(inner.count, 2)
        XCTAssertEqual(
            patch.child(.numbered(1))?.child(.numbered(3))?.properties["text"], .string("inner 7"))

        // The outer's own state rebuilds the outer alone: the inner was built
        // with the same inputs and read nothing that moved.
        Renderer.shared.clearInvalidation()
        view.title = "T"
        renders.revisit(changed: changed)

        XCTAssertEqual(outer.count, 2)
        XCTAssertEqual(inner.count, 2, "built with the same inputs, the inner view is carried")
    }

    func testTwoDirtyViewsInOneWalkBothRebuild() {
        let renders = Renders()
        let a = Builds(), b = Builds()
        let left = Tile(builds: a, tag: "L")
        let right = Tile(builds: b, tag: "R")

        renders.render(stack([left.node, right.node], id: "root"))

        left.n = 1
        right.n = 2
        let patch = renders.revisit(changed: changed)

        XCTAssertEqual(a.count, 2)
        XCTAssertEqual(b.count, 2)
        XCTAssertEqual(patch.child(.numbered(1))?.properties["text"], .string("L1"))
        XCTAssertEqual(patch.child(.numbered(2))?.properties["text"], .string("R2"))
    }

    // MARK: - State under a memo

    /// A COMPOSED VIEW IS ITS OWN TOKEN, and what it read is the other half
    /// of it: a view carried for its inputs is still the reader of every
    /// state its body read, and a write to one builds it again - whether or
    /// not its parent is described.
    func testAStateReadUnderACarriedViewRebuildsIt() {
        let renders = Renders()
        let builds = Builds()
        let view = Tile(builds: builds, tag: "m")

        func tree() -> Node {
            stack([view.id("row").node], id: "root")
        }

        renders.render(tree())
        XCTAssertEqual(builds.count, 1)

        view.n = 1
        let patch = renders.render(tree(), changed: changed)
        XCTAssertEqual(builds.count, 2, "the view read what moved")
        XCTAssertEqual(patch.child("row")?.properties["text"], .string("m1"))
    }

    /// A render that names nothing - an untracked cause - still carries a
    /// composed view whose inputs and reads both stand: what such a view
    /// shows comes from those two and from nothing else, and a state a body
    /// read names itself on every write, whatever asked for the render.
    func testAnUntrackedRenderStillCarriesAComposedView() {
        let renders = Renders()
        let builds = Builds()
        let view = Tile(builds: builds, tag: "m")

        func tree() -> Node {
            stack([view.id("row").node], id: "root")
        }

        renders.render(tree())
        let patch = renders.render(tree())
        XCTAssertEqual(builds.count, 1, "nothing it was built with moved, and it read nothing that did")
        XCTAssertNil(patch.child("row")?.properties["text"], "and nothing was sent")
    }

    /// `setNeedsRender()` names nothing because what moved is outside StateUI, so no view's inputs or reads can
    /// say it stands: every view is built, not carried.
    func testAPlainSetNeedsRenderBuildsAViewWithTheSameInputs() {
        let model = Untracked.shared
        model.title = "before"
        model.builds = 0

        Renderer.shared.setApplication(UntrackedApp())
        Renderer.shared.clearInvalidation()
        let first = Renderer.shared.renderHost(baseline: 0).generation
        XCTAssertEqual(model.builds, 1)

        model.title = "after"
        Renderer.shared.setNeedsRender()
        _ = Renderer.shared.renderHost(baseline: first)

        XCTAssertEqual(model.builds, 2, "the page is built again, though its input is the same reference")
    }

    // MARK: - The message

    func testTheCleanWalkSendsExactlyWhatTheFullBuildWould() {
        let full = Renders(), clean = Renders()
        let a = Tile(builds: Builds(), tag: "x")
        let b = Tile(builds: Builds(), tag: "x")

        full.render(stack([label("above"), a.node], id: "root"))
        clean.render(stack([label("above"), b.node], id: "root"))

        a.n = 7
        b.n = 7

        let fromFull = full.render(stack([label("above"), a.node], id: "root"), changed: changed)
        let fromClean = clean.revisit(changed: changed)

        XCTAssertEqual(
            PatchDump.text(fromFull), PatchDump.text(fromClean),
            "the two paths must be indistinguishable to a host")
    }

    // MARK: - The renderer's choice of path

    /// A write landing WHILE a render runs asks for the next one rather than
    /// being wiped by this one's bookkeeping.
    ///
    /// The renderer takes and clears its change set in one step BEFORE the
    /// build, so a write that lands mid-build stays on the books. A body
    /// writing as it builds makes one here: the write lands after the take.
    func testAWriteDuringTheRenderIsKeptForTheNextOne() {
        let page = WritingPage.shared
        page.writes = 1
        page.count.wrappedValue = 0

        Renderer.shared.setApplication(WritingApp())
        Renderer.shared.clearInvalidation()

        _ = Renderer.shared.renderHost(baseline: 0)

        XCTAssertEqual(page.count.wrappedValue, 1, "the body wrote once")
        XCTAssertTrue(
            Renderer.shared.needsRender,
            "a write that landed after the take is still pending")
        XCTAssertEqual(
            Renderer.shared.pendingChanges, [ObjectIdentifier(page.count.lender)],
            "and names its state, so the next render is a clean walk")
    }

    /// A write to a state nobody reads asks for nothing - EXCEPT while a
    /// render runs, where it goes on the books as any write does. An element
    /// counts itself as a reader only as it is MADE, after its build has read,
    /// so a write landing in between could find no reader yet; rather than be
    /// dropped for good it asks, and the render that follows walks to nothing
    /// at worst. See `Renderer.rendering`.
    func testAWriteNobodyReadsDuringARenderIsKeptAllTheSame() {
        let aside = Aside.shared
        aside.writes = 1
        aside.unread.wrappedValue = 0

        Renderer.shared.setApplication(AsideApp())
        Renderer.shared.clearInvalidation()

        _ = Renderer.shared.renderHost(baseline: 0)

        XCTAssertEqual(aside.unread.wrappedValue, 1, "the body wrote once, mid-render")
        XCTAssertTrue(Renderer.shared.needsRender, "and the write asked, readers or none")
        XCTAssertTrue(
            Renderer.shared.pendingChanges.contains(ObjectIdentifier(aside.unread.storage)),
            "naming the state as any write does")

        _ = Renderer.shared.renderHost(baseline: 0)
        XCTAssertFalse(Renderer.shared.needsRender, "the render that followed walked to nothing")

        aside.unread.wrappedValue = 5
        XCTAssertFalse(
            Renderer.shared.needsRender,
            "and between renders the same write asks for nothing")
    }

    /// And what the window build STOPS reading stops counting: a page chosen
    /// by one state and then by another leaves the first read by nobody.
    func testWhatTheWindowBuildStopsReadingStopsCounting() {
        let chosen = Chosen.shared
        chosen.byFirst = true
        chosen.first.wrappedValue = "first"
        chosen.other.wrappedValue = "other"

        Renderer.shared.setApplication(ChosenApp())
        Renderer.shared.clearInvalidation()
        _ = Renderer.shared.renderHost(baseline: 0)

        XCTAssertTrue(Renderer.shared.isRead(chosen.first.storage))
        XCTAssertFalse(Renderer.shared.isRead(chosen.other.storage))

        chosen.byFirst = false
        Renderer.shared.setNeedsRender()
        _ = Renderer.shared.renderHost(baseline: 0)

        XCTAssertFalse(Renderer.shared.isRead(chosen.first.storage), "the window build no longer reads it")
        XCTAssertTrue(Renderer.shared.isRead(chosen.other.storage))

        chosen.first.wrappedValue = "second"
        XCTAssertFalse(Renderer.shared.needsRender, "so a write to it asks for nothing")
    }

    /// What the window build reads outside every composed view - which page
    /// it shows, the bound path, whether the flyout shows - is read too, and a
    /// write to it asks for the render that builds the window again.
    func testWhatTheWindowBuildReadsCountsAsRead() {
        let chosen = Chosen.shared
        chosen.byFirst = true
        chosen.first.wrappedValue = "first"

        Renderer.shared.setApplication(ChosenApp())
        Renderer.shared.clearInvalidation()

        _ = Renderer.shared.renderHost(baseline: 0)
        XCTAssertTrue(
            Renderer.shared.isRead(chosen.first.storage),
            "the window build counted as a reader")

        chosen.first.wrappedValue = "second"
        XCTAssertTrue(Renderer.shared.needsRender, "so a write to it asks")
    }

    /// A view that writes state it reads on EVERY build is an author error,
    /// and the one thing a kept mid-render write would turn into a render
    /// loop. A streak of renders that each end dirty again is how it is told
    /// apart from a legitimate crossing, which dirties one render and not
    /// the next: reported once, and the change dropped, so the loop ends.
    func testAViewWritingItsOwnStateOnEveryBuildIsReportedNotLooped() {
        let page = WritingPage.shared
        page.writes = Int.max
        page.count.wrappedValue = 0

        _ = drainedActs()
        Renderer.shared.setApplication(WritingApp())
        Renderer.shared.clearInvalidation()

        var generation: Int32 = 0
        var reported: [HostActCall] = []

        for _ in 0 ..< Renderer.selfDirtyLimit {
            generation = Renderer.shared.renderHost(baseline: generation).generation
            reported += drainedActs()
        }

        XCTAssertFalse(Renderer.shared.needsRender, "the streak ended with the change dropped")
        XCTAssertEqual(reported.map { $0.name }, ["Application.handlerFailed"], "and reported exactly once")
        XCTAssertTrue(
            reported.first?.arguments.first?.string?.contains("writes state while it is being built")
                == true,
            "naming the error: \(reported.first?.arguments.first?.string ?? "")")
    }

    func testAStateWriteNamesItsStorage() {
        let state = State(0)
        let reader = reading { _ = state.wrappedValue }
        state.wrappedValue = 1

        XCTAssertFalse(Renderer.shared.pendingChanges.isEmpty)
        XCTAssertFalse(
            Renderer.shared.hasUntrackedCause,
            "a write that named its state is not a reason to build everything")
        _ = reader
    }

    // MARK: - Who reads what

    /// An element counts as a reader of what it read for exactly as long as it
    /// stands in a tree - counted as it is made, given back as it dies - so a
    /// write to what it read asks for a render while it stands and for nothing
    /// once it has gone. Rendered AGAIN in between, the fresh element takes
    /// over the count from the one it replaces without a gap.
    func testAReaderThatLeavesTheTreeStopsCounting() {
        let renders = Renders()
        let state = State(0)

        renders.render(stack([Shows(state: state).node], id: "root"))
        XCTAssertTrue(Renderer.shared.isRead(state.storage), "the element counted itself")

        renders.render(stack([Shows(state: state).node], id: "root"))
        XCTAssertTrue(Renderer.shared.isRead(state.storage), "the fresh element took over the count")

        Renderer.shared.clearInvalidation()
        state.wrappedValue = 1
        XCTAssertTrue(Renderer.shared.needsRender, "read, so a write asks")

        renders.render(stack([label("gone")], id: "root"))
        XCTAssertFalse(
            Renderer.shared.isRead(state.storage),
            "the element died with the tree and gave the count back")

        Renderer.shared.clearInvalidation()
        state.wrappedValue = 2
        XCTAssertFalse(Renderer.shared.needsRender, "so a write asks for nothing again")
    }

    /// A reader that goes on standing but STOPS READING a state stops counting
    /// for it: the element is built again, the fresh node's `reads` no longer
    /// name the state, and the node it replaced gives its count back as it
    /// dies. `decision ? first : second` in one expression is the smallest
    /// shape of it - no view appears or disappears, only what one of them read.
    func testAReaderThatStopsReadingStopsCounting() {
        let renders = Renders()
        let first = State(1), second = State(2)
        let chooser = Chooses(first: first, second: second)

        renders.render(stack([chooser.node], id: "root"))
        XCTAssertTrue(Renderer.shared.isRead(first.storage))
        XCTAssertFalse(Renderer.shared.isRead(second.storage), "the arm not taken read nothing")

        chooser.decision = false
        renders.render(stack([chooser.node], id: "root"), changed: changed)

        XCTAssertFalse(Renderer.shared.isRead(first.storage), "no longer read, no longer counted")
        XCTAssertTrue(Renderer.shared.isRead(second.storage))

        Renderer.shared.clearInvalidation()
        first.wrappedValue = 10
        XCTAssertFalse(Renderer.shared.needsRender, "a write to the state nobody reads now asks for nothing")

        second.wrappedValue = 20
        XCTAssertTrue(Renderer.shared.needsRender, "and one to the state read now asks")
    }

    /// The same, where the read moves between the two arms of an `if` - the
    /// view under the arm not taken is not built, so it reads nothing, and the
    /// one that was there before dies with its count.
    func testTheArmOfAnIfNotTakenReadsNothing() {
        let renders = Renders()
        let a = State(1), b = State(2)

        func tree(_ flag: Bool) -> Node {
            VStack {
                if flag {
                    Shows(state: a)
                } else {
                    Shows(state: b)
                }
            }
            .node
        }

        renders.render(tree(true))
        XCTAssertTrue(Renderer.shared.isRead(a.storage))
        XCTAssertFalse(Renderer.shared.isRead(b.storage))

        renders.render(tree(false))
        XCTAssertFalse(Renderer.shared.isRead(a.storage), "the arm that was left died with its count")
        XCTAssertTrue(Renderer.shared.isRead(b.storage))

        renders.render(tree(true))
        XCTAssertTrue(Renderer.shared.isRead(a.storage), "and back again, exactly once")
        XCTAssertFalse(Renderer.shared.isRead(b.storage))
    }

    /// Rows that leave a `ForEach` take their reads with them: three rows over
    /// three states, then one - the two that went are read by nobody.
    func testRowsThatLeaveAForEachStopCounting() {
        let renders = Renders()
        let states = [State(1), State(2), State(3)]

        func tree(_ shown: [Int]) -> Node {
            VStack {
                ForEach(shown) { index in Shows(state: states[index]) }
            }
            .node
        }

        renders.render(tree([0, 1, 2]))
        XCTAssertEqual(states.map { Renderer.shared.isRead($0.storage) }, [true, true, true])

        renders.render(tree([1]))
        XCTAssertEqual(
            states.map { Renderer.shared.isRead($0.storage) }, [false, true, false],
            "the rows that left gave their counts back; the one that stayed kept its")

        renders.render(tree([]))
        XCTAssertEqual(states.map { Renderer.shared.isRead($0.storage) }, [false, false, false])
    }

    /// When the whole tree goes, nothing it read is read any more - the count
    /// comes back to nought, not to some number a dead node left behind.
    func testADroppedTreeLeavesNothingRead() {
        let a = State(1), b = State(2)

        do {
            let renders = Renders()
            renders.render(stack([Shows(state: a).id("a").node, Shows(state: b).id("b").node], id: "root"))
            renders.render(stack([Shows(state: a).id("a").node, Shows(state: b).id("b").node], id: "root"))
            XCTAssertTrue(Renderer.shared.isRead(a.storage))
        }

        XCTAssertFalse(Renderer.shared.isRead(a.storage), "the tree is gone, and so is every reader in it")
        XCTAssertFalse(Renderer.shared.isRead(b.storage))
    }

    /// Two elements reading one state are two readers, and the state is still
    /// read when one of them goes.
    func testTwoReadersCountTwice() {
        let renders = Renders()
        let state = State(0)

        renders.render(stack([
            Shows(state: state).id("a").node,
            Shows(state: state).id("b").node,
        ], id: "root"))
        renders.render(stack([Shows(state: state).id("a").node], id: "root"))

        XCTAssertTrue(Renderer.shared.isRead(state.storage), "one reader left is still a reader")

        renders.render(stack([label("gone")], id: "root"))

        XCTAssertFalse(Renderer.shared.isRead(state.storage))
    }

    func testAPlainSetNeedsRenderIsUntracked() {
        Renderer.shared.setNeedsRender()

        XCTAssertTrue(
            Renderer.shared.hasUntrackedCause,
            "not knowing what moved must never mean guessing that nothing did")
    }

    /// A ticker's property is a state: what it writes is named, and the view reading it follows.
    func testATickersWriteIsNamedAndItsReadersFollow() {
        let renders = Renders()
        let builds = Builds()
        let ticker = Ticker(every: .seconds(1))

        struct Clock: View {
            let builds: Builds
            let ticker: Ticker

            var body: some View {
                builds.count += 1
                return AnyView(node: label("\(ticker.limit ?? 0)"))
            }
        }

        renders.render(stack([Clock(builds: builds, ticker: ticker).node], id: "root"))
        XCTAssertEqual(builds.count, 1)

        ticker.limit = 5

        XCTAssertFalse(Renderer.shared.hasUntrackedCause, "the write names its state")

        let patch = renders.revisit(changed: changed)

        XCTAssertEqual(builds.count, 2, "the view that read the ticker was built again")
        XCTAssertFalse(patch.isEmpty, "the text changed, and was sent")
    }

    func testReadsAreReRecordedByEachBuild() {
        let renders = Renders()
        let builds = Builds()
        let toggle = State(false)
        let counter = State(0)

        struct Either: View {
            let builds: Builds
            let toggle: State<Bool>
            let counter: State<Int>

            var body: some View {
                builds.count += 1
                return AnyView(node: toggle.wrappedValue ? label("\(counter.wrappedValue)") : label("off"))
            }
        }

        func tree() -> Node {
            stack([Either(builds: builds, toggle: toggle, counter: counter).node], id: "root")
        }

        renders.render(tree())

        // The branch that did not run did not read `counter`, so a change to
        // it is not this view's business - the render leaves it alone.
        counter.wrappedValue = 1
        renders.revisit(changed: changed)
        XCTAssertEqual(builds.count, 1)

        // Flipping the toggle IS, and the rebuild re-records the reads - so
        // from here on `counter` is a dependency.
        Renderer.shared.clearInvalidation()
        toggle.wrappedValue = true
        renders.revisit(changed: changed)
        XCTAssertEqual(builds.count, 2)

        Renderer.shared.clearInvalidation()
        counter.wrappedValue = 2
        let patch = renders.revisit(changed: changed)
        XCTAssertEqual(builds.count, 3)
        XCTAssertEqual(patch.child(.numbered(1))?.properties["text"], .string("2"))
    }
}


/// A page whose body WRITES the state it shows - `writes` times, then stops.
/// A class so the two tests can reach it; the state is a box of its own so a
/// rebuilt page finds the same one. `@unchecked` for the reason every test
/// double is: one test at a time touches it.
@MainActor
private final class WritingPage: @unchecked Sendable {
    static let shared = WritingPage()

    let count = State(0)
    var writes = 0
}

private struct WritingBody: View {
    var body: some View {
        let page = WritingPage.shared
        let shown = page.count.wrappedValue

        if page.writes > 0 {
            page.writes -= 1
            page.count.wrappedValue = shown + 1
        }

        return AnyView(node: label("\(shown)"))
    }
}

private struct WritingApp: Application {
    var body: some Scene { WindowGroup { WritingBody() } }
}

/// A state NO body reads, written by a page's body as it builds - the shape a
/// pool thread's write has when it lands mid-render.
@MainActor
private final class Aside: @unchecked Sendable {
    static let shared = Aside()

    let unread = State(0)
    var writes = 0
}

private struct AsideBody: View {
    var body: some View {
        let aside = Aside.shared

        if aside.writes > 0 {
            aside.writes -= 1
            aside.unread.wrappedValue += 1
        }

        return AnyView(node: label("aside"))
    }
}

private struct AsideApp: Application {
    var body: some Scene { WindowGroup { AsideBody() } }
}

/// A window whose PAGE is chosen from a state - a read the window build makes
/// outside every composed view.
@MainActor
private final class Chosen: @unchecked Sendable {
    static let shared = Chosen()

    let first = State("first")
    let other = State("other")
    var byFirst = true
}

/// A model StateUI does not track - what a bridge from another notification asks a render for.
@MainActor
private final class Untracked: @unchecked Sendable {
    static let shared = Untracked()

    var title = "before"
    var builds = 0
}

/// A page reading the untracked model it is handed - the same reference every build.
private struct UntrackedPage: View {
    let model: Untracked

    var body: some View {
        model.builds += 1
        return AnyView(node: label(model.title))
    }
}

private struct UntrackedApp: Application {
    var body: some Scene { WindowGroup { UntrackedPage(model: Untracked.shared) } }
}

/// The page it shows, handed what was chosen.
private struct ChosenPage: View {
    let text: String

    var body: some View { AnyView(node: label(text)) }
}

/// A window choosing its page in its own build, outside every composed view.
private struct ChosenApp: Application {
    var body: some Scene {
        WindowGroup {
            ChosenPage(text: Chosen.shared.byFirst ? Chosen.shared.first.wrappedValue : Chosen.shared.other.wrappedValue)
        }
    }
}
