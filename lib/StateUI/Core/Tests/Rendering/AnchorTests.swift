// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A composed view's anchor: what is written on the view that outlives the branch its body shows - a watch, its
// lifetime, what it presents - stands on an element of no view of its own, which holds the view the body builds.

import XCTest
@_spi(Host) @testable import StateUI

/// A view scope of one branch or another, presenting a sheet while `shows` says so.
private struct Branching: View {
    let wide: Bool
    let shows: Binding<Bool>

    var body: some View {
        ViewScope {
            if wide {
                HStack { Text("Wide") }
            } else {
                VStack { Text("Narrow") }
            }
        }
        .sheet(isPresented: shows) {
            Text("Sheet")
        }
    }
}

/// A view scope of one branch or another, saying when it comes and goes.
private struct Living: View {
    let wide: Bool
    let log: Binding<[String]>

    var body: some View {
        let log = self.log
        return ViewScope {
            if wide { HStack { Text("Wide") } } else { VStack { Text("Narrow") } }
        }
        .onCreated { log.wrappedValue.append("created") }
        .onDestroying { log.wrappedValue.append("destroying") }
    }
}

/// A view scope of one titled branch or another, watching a value.
private struct TitledBranches: View {
    let wide: Binding<Bool>

    var body: some View {
        ViewScope {
            if wide.wrappedValue { Text("Wide").pageTitle("Wide") } else { Text("Narrow").pageTitle("Narrow") }
        }
        .onChanged(wide.wrappedValue) {}
    }
}

/// A page presenting a sheet from an `if/else` its builder makes, no view of its own around it.
private struct Heading: View {
    let wide: Bool
    let shows: Binding<Bool>

    var body: some View {
        VStack {
            title
                .sheet(isPresented: shows) { Text("Sheet") }
                .opacity(0.5)
        }
    }

    @ViewBuilder private var title: some View {
        if wide { HStack { Text("Wide") } } else { VStack { Text("Narrow") } }
    }
}

/// A window's stack or, once `split`, its sidebar view, presenting a sheet from the view scope holding them.
private struct StackPresenting: View {
    let shows: Binding<Bool>
    let split: Binding<Bool>
    @State private var path: [Int] = []

    var body: some View {
        ViewScope {
            if split.wrappedValue {
                SidebarView { Text("Sections") } detail: { Text("Detail") }.showsSidebar(State(wrappedValue: true).projectedValue)
            } else {
                NavigationStack($path) { Text("Home") } destination: { _ in Text("Next") }
            }
        }
        .sheet(isPresented: shows) { Text("Sheet") }
    }
}

/// A view standing for the one its body builds.
private struct Plain: View {
    var body: some View { Text("Plain") }
}

/// A view scope of one word or another.
@MainActor private func branches(_ wide: Bool) -> ViewScope<Either<Text, Text>> {
    ViewScope {
        if wide { Text("Wide") } else { Text("Narrow") }
    }
}

@MainActor
final class AnchorTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// What outlives the branch a composed view shows stands on its anchor: the view its body builds is the
    /// anchor's child, the sheet beside it.
    func testWhatIsWrittenOnAComposedViewStandsOnItsAnchor() throws {
        let built = VStack { Branching(wide: false, shows: State(wrappedValue: false).projectedValue) }.node.built
        let anchor = try XCTUnwrap(built.children.first)

        XCTAssertEqual(anchor.type, .anchor)
        XCTAssertEqual(anchor.children.map(\.type), [.stack, .sheet])
    }

    /// Written on a composed view, what is about its look stands on the view its body builds, and no anchor is
    /// made where nothing outliving a branch is written.
    func testAViewWithNothingToOutliveItsBranchesStandsAsWhatItsBodyBuilds() throws {
        let built = VStack {
            ViewScope { Text("Plain") }.opacity(0.5).id("plain")
        }.node.built
        let shown = try XCTUnwrap(built.children.first)

        XCTAssertEqual(shown.type, .text)
        XCTAssertNotNil(shown.properties[.opacity])
    }

    /// EVERYTHING WRITTEN ON A VIEW KEEPING NO NODE OF ITS OWN, BUT WHAT OUTLIVES ITS BRANCH, STANDS ON WHAT IT
    /// BUILDS, ONCE: a law, a reading of a key and a value asked as it is described - on a composed view, folded onto
    /// its body's root, and on an anchored one, written before its anchor or after.
    func testWhatIsWrittenOnAViewStandsOnWhatItBuildsOnce() throws {
        let phase = State(wrappedValue: 0.0), room = State(wrappedValue: Rect.zero)
        let law = MotionLaw.eased(.milliseconds(900))

        let composed = try XCTUnwrap(VStack {
            Plain().motionLaw(law, for: phase.projectedValue).samples(\.layoutFrame, into: room.projectedValue)
        }.node.built.children.first)
        XCTAssertEqual(composed.type, .text)
        XCTAssertEqual(composed.motionDeclarations.count, 1, "a law written on a composed view")
        XCTAssertEqual(composed.shownReadings.count, 1, "a reading written on a composed view")

        let anchor = try XCTUnwrap(VStack {
            branches(false).motionLaw(law, for: phase.projectedValue).onChanged(1) {}
                .samples(\.layoutFrame, into: room.projectedValue)
                .setValue(EnabledElementContract.isEnabled, whenDescribed: { false })
                .motionLaw(law, for: room.projectedValue)
        }.node.built.children.first)
        let held = try XCTUnwrap(anchor.children.first)
        XCTAssertEqual(anchor.type, .anchor)
        XCTAssertEqual(anchor.watches.count, 1, "what outlives the branch stays on the anchor")
        XCTAssertTrue(anchor.motionDeclarations.isEmpty && anchor.shownReadings.isEmpty && anchor.properties.isEmpty)
        XCTAssertEqual(held.motionDeclarations.count, 2, "a law written before the anchor and after")
        XCTAssertEqual(held.shownReadings.count, 1, "a reading written after the anchor, once")
        XCTAssertEqual(held.properties[.isEnabled], .bool(false), "a value asked as it is described")
    }

    /// A STATE WRITTEN ON A VIEW READS AS THE SAME CHAIN WRITTEN ON WHAT IT BUILDS, on its root and through its
    /// anchor alike: one written later stands whole over one of the same name, and a listener's naming declares a
    /// state without taking another's setters.
    func testAStateWrittenOnAViewStandsAsItsChainSays() {
        let (dim, bright) = (state(0.3, extra: true), state(0.7))
        let hears = ControlStateListener(states: [ControlStateName.pressed], handler: GatedValueHandler(step: { _ in }))

        for road in [Road.root, .anchor] {
            let later = landed([dim], [], over: road, writing: [bright], [])
            XCTAssertEqual(later.controlStates, [bright], "\(road): the later state stands whole")

            let heard = landed([dim], [], over: road, writing: [], [hears])
            XCTAssertEqual(heard.controlStates, [dim], "\(road): a listener keeps the setters it hears")
            XCTAssertEqual(heard.declaredStates, [ControlStateName.pressed])

            let stated = landed([], [hears], over: road, writing: [bright], [])
            XCTAssertEqual(stated.controlStates, [bright], "\(road): a state written over a listener stands")
        }
    }

    func testAnAnchoredSplitKeepsItsOwnDividerAppearanceAsItsBranchIsDescribedAgain() throws {
        func page(split: Bool, label: String) -> Node {
            VStack {
                ViewScope {
                    if split {
                        SplitView(.horizontal) { Text("One").id("one"); Text("Two").id("two") }
                            .divider { state in Text(state.isHovered ? "Over " + label : label) }
                    } else {
                        Text("Closed")
                    }
                }
                .onChanged(split) {}
            }.node
        }
        let renders = Renders()
        let first = renders.render(page(split: true, label: "First"))
        let anchor = try XCTUnwrap(first.subtree.first { $0.type == .anchor })
        let holder = try XCTUnwrap(anchor.children.first)
        XCTAssertEqual(holder.type, .splitView)
        let handle = try XCTUnwrap(holder.children.first { $0.type == .splitDivider })
        XCTAssertTrue(handle.subtree.contains { $0.properties[.text] == .string("First") })

        let changed = renders.render(page(split: true, label: "Second"))
        XCTAssertTrue(changed.subtree.contains { $0.properties[.text] == .string("Second") })
        XCTAssertTrue(changed.subtree.contains { $0.id == handle.id && !$0.replace })
        XCTAssertFalse(changed.subtree.contains(where: \.replace))

        let closed = renders.render(page(split: false, label: "Unused"))
        XCTAssertEqual(closed.subtree.first { $0.id == anchor.id }?.children.first?.type, .text)
        let reopened = renders.render(page(split: true, label: "Reopened"))
        let sameAnchor = try XCTUnwrap(reopened.subtree.first { $0.id == anchor.id })
        let next = try XCTUnwrap(sameAnchor.subtree.first { $0.type == .splitDivider })
        let event = try XCTUnwrap(next.events?[.contextChanged])
        let hover = SplitDividerContext(orientation: .vertical, isHovered: true, isFocused: false,
                                       isResizing: false, isRevealed: true, isAdjustable: true)
        XCTAssertTrue(renders.fire(event, with: [hover.memberValue]))
        let decoration = renders.revisit(changed: Set(Renderer.shared.pendingWrites.keys))
        XCTAssertTrue(decoration.subtree.contains { $0.properties[.text] == .string("Over Reopened") })
        XCTAssertFalse(decoration.subtree.contains(where: \.replace))
    }

    /// EVERY FIELD OF A NODE HAS ITS ROAD: what a modifier writes on a view lands on what it builds and is weighed
    /// by `sameWriting(as:)`, or an anchor keeps it, or it is the element's own. A field none names fails here.
    func testEveryFieldOfANodeHasItsRoad() {
        let landed: Set = [
            "properties", "driven", "motion", "motionDeclarations", "events", "programs", "watches", "created",
            "destroying", "hostEvents", "engines", "shownReadings", "describedReads", "frameRequest", "controlStates",
            "controlStateListeners", "children", "pageValues",
        ]
        let kept: Set = ["environments"]
        let own: Set = [
            "type", "contract", "identity", "identityKeys", "parksScopedViews", "wrapsPageContent", "control", "itemIdentities",
            "key", "isDeclaration", "branch", "producer", "split", "composed",
            "valueNumbers", "barStanding", "localDrop",
        ]
        let fields = Set(Mirror(reflecting: Node(contract: TextContract.self)).children.compactMap(\.label))

        XCTAssertEqual(fields, landed.union(kept).union(own))
    }

    /// A view whose root never changes takes no anchor: what is written on it stands on that root, which stands as
    /// long as the view does.
    func testAViewWhoseRootNeverChangesTakesNoAnchor() throws {
        let built = VStack {
            ViewScope { Text("Plain") }.onChanged(1) {}.sheet(isPresented: State(wrappedValue: false).projectedValue) {
                Text("Sheet")
            }
        }.node.built
        let shown = try XCTUnwrap(built.children.first)

        XCTAssertEqual(shown.type, .text)
        XCTAssertEqual(shown.watches.count, 1)
        XCTAssertEqual(shown.children.map(\.type), [.sheet])
    }

    /// WHAT IS WRITTEN AFTER THE ANCHOR IS MADE IS THE VIEW'S, NOT THE ANCHOR'S: its members and its interaction land
    /// on the view it holds, and nothing is said of a member an anchor does not wear.
    func testWhatIsWrittenAfterTheAnchorReachesTheViewItHolds() throws {
        let wide = State(wrappedValue: false)
        let built = VStack {
            ViewScope {
                if wide.wrappedValue { HStack { Text("Wide") } } else { VStack { Text("Narrow") } }
            }
            .onChanged(wide.wrappedValue) {}
            .opacity(0.5)
            .interaction(.press(values: .scale) { _ in PresentationOffset(scaleX: 0.9, scaleY: 0.9) })
        }.node.built
        let anchor = try XCTUnwrap(built.children.first)
        XCTAssertEqual(anchor.type, .anchor)
        let shown = try XCTUnwrap(anchor.children.first)
        XCTAssertNotNil(shown.properties[.opacity])
        XCTAssertNotNil(shown.program(ViewContract.interaction), "the interaction written after the watch is lost")

        let rows = VStack {
            ItemsView([1, 2], id: \.self) { Text("\($0)") }.onChanged(wide.wrappedValue) {}.ignoresSafeArea(.all)
        }.node.built
        XCTAssertNotNil(rows.children.first?.children.first?.properties[.ignoresSafeArea])
        XCTAssertFalse(hasComplained("Anchor was handed"), "a member of the view is said to be the anchor's")
    }

    /// Written on a view with an anchor, its look and its identity stand on the view its body builds; the anchor
    /// stands under an identity of its own, made from the view's.
    func testTheLookAndTheIdentityStandOnTheViewShown() throws {
        let built = VStack {
            branches(false).opacity(0.5).onChanged(1) {}.id("anchored")
        }.node.built
        let anchor = try XCTUnwrap(built.children.first)

        XCTAssertEqual(anchor.type, .anchor)
        XCTAssertEqual(anchor.children.first?.identity, AuthoredIdentity("anchored"))
        XCTAssertNotNil(anchor.identity, "the anchor is matched by the view's identity")
        XCTAssertNotEqual(anchor.identity, AuthoredIdentity("anchored"))
        XCTAssertNil(anchor.properties[.opacity])
        XCTAssertNotNil(anchor.children.first?.properties[.opacity])
    }

    /// An id written on a list stays with the list whether its lifetime is written before it or after: the list is
    /// what the id finds, the anchor standing over it under an identity of its own.
    func testAnIdStaysWithTheViewItIsWrittenOn() throws {
        for list in [
            ItemsView([1, 2, 3]) { Text("\($0)") }.id("list").onCreated {},
            ItemsView([1, 2, 3]) { Text("\($0)") }.onCreated {}.id("list"),
        ] {
            let anchor = try XCTUnwrap(VStack { list }.node.built.children.first)

            XCTAssertEqual(anchor.type, .anchor)
            XCTAssertEqual(anchor.children.first?.type, .itemsView)
            XCTAssertEqual(anchor.children.first?.identity, AuthoredIdentity("list"))
            XCTAssertNotNil(anchor.identity)
            XCTAssertNotEqual(anchor.identity, AuthoredIdentity("list"))
        }
    }

    /// Two anchored views written in one order and then the other keep their elements: each anchor is matched by
    /// the identity it makes from its view's.
    func testAnchoredViewsReorderedKeepTheirElements() throws {
        let renders = Renders()
        let first = renders.render(VStack {
            branches(false).onChanged(1) {}.id("a")
            branches(false).onChanged(1) {}.id("b")
        }.node)
        let swapped = renders.render(VStack {
            branches(false).onChanged(1) {}.id("b")
            branches(false).onChanged(1) {}.id("a")
        }.node)

        XCTAssertEqual(swapped.children.map(\.id), first.children.reversed().map(\.id))
        XCTAssertEqual(swapped.children.map(\.replace), [false, false])
    }

    /// The branch flipping replaces the view the anchor holds, and the anchor stands.
    func testABranchFlippingReplacesTheViewShownAndTheAnchorStands() throws {
        let renders = Renders()
        let shows = State(wrappedValue: false)
        let first = renders.render(VStack { Branching(wide: false, shows: shows.projectedValue) }.node)
        let flipped = renders.render(VStack { Branching(wide: true, shows: shows.projectedValue) }.node)

        let (before, after) = (try XCTUnwrap(first.children.first), try XCTUnwrap(flipped.children.first))
        XCTAssertEqual(after.type, .anchor)
        XCTAssertEqual(after.id, before.id)
        XCTAssertFalse(after.replace, "the anchor stands")
        XCTAssertEqual(after.children.first?.type, .stack)
        XCTAssertEqual(after.children.first?.id, before.children.first?.id, "in the scope's place")
        XCTAssertEqual(after.children.first?.replace, true, "the view shown made anew")
    }

    /// A sheet written on a view scope shows on as the scope's branch flips: nothing presenting it left.
    func testASheetShowsOnAsTheBranchOfItsViewFlips() throws {
        let renders = Renders()
        let shows = State(wrappedValue: true)
        let first = renders.settled(VStack { Branching(wide: false, shows: shows.projectedValue) }.node)
        let sheet = try XCTUnwrap(first.subtree.first { $0.type == .sheet })

        let flipped = renders.settled(VStack { Branching(wide: true, shows: shows.projectedValue) }.node)

        XCTAssertTrue(shows.wrappedValue, "nothing closed it")
        XCTAssertNil(flipped.subtree.first { $0.type == .sheet && $0.replace }, "the sheet stands")
        XCTAssertEqual(flipped.subtree.first { $0.type == .anchor }?.id, first.subtree.first { $0.type == .anchor }?.id)
        XCTAssertNotNil(sheet.children.first, "it showed its page")
    }

    /// An `if/else` a builder makes keeps what is written on it the same way: its sheet shows on as it flips, and
    /// what is about its look, written after, stands on the branch it shows.
    func testAnIfElseKeepsItsSheetAsItFlips() throws {
        let renders = Renders()
        let shows = State(wrappedValue: true)
        let first = renders.settled(Heading(wide: false, shows: shows.projectedValue).node)
        let anchor = try XCTUnwrap(first.subtree.first { $0.type == .anchor })
        XCTAssertEqual(anchor.children.map(\.type), [.stack, .sheet])
        XCTAssertNil(anchor.properties[.opacity])
        XCTAssertEqual(anchor.children.first?.properties[.opacity], .number(0.5))

        let flipped = renders.settled(Heading(wide: true, shows: shows.projectedValue).node)
        XCTAssertTrue(shows.wrappedValue, "nothing closed it")
        XCTAssertEqual(flipped.subtree.first { $0.type == .anchor }?.id, anchor.id)
        XCTAssertEqual(flipped.subtree.first { $0.type == .anchor }?.children.first?.type, .stack)
    }

    /// The identity written on a composed view before what made its anchor stays with the view; the anchor stands
    /// under one made from it.
    func testTheIdentityWrittenBeforeTheAnchorStaysWithTheView() throws {
        let built = VStack {
            branches(false).id("held").onChanged(1) {}
        }.node.built
        let anchor = try XCTUnwrap(built.children.first)

        XCTAssertEqual(anchor.type, .anchor)
        XCTAssertEqual(anchor.children.first?.identity, AuthoredIdentity("held"))
        XCTAssertEqual(anchor.identity, AuthoredIdentity(AnyHashable(AnchorIdentity(held: AuthoredIdentity("held")))))
    }

    /// `.onCreated` and `.onDestroying` written on a composed view are the view's: its branch flipping runs
    /// neither, the view leaving runs the second.
    func testALifetimeWrittenOnAComposedViewIsTheViewsNotItsBranches() {
        let log = State(wrappedValue: [String]())
        let renders = Renders()
        let tree = { (wide: Bool, stands: Bool) in
            VStack { if stands { Living(wide: wide, log: log.projectedValue) } }.node
        }

        renders.render(tree(false, true))
        renders.render(tree(true, true), changed: Renderer.shared.pendingChanges)
        renders.render(tree(false, true), changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(log.wrappedValue, ["created"], "a branch flipping is no view coming or going")

        renders.render(tree(false, false), changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(log.wrappedValue, ["created", "destroying"])
    }

    /// An anchor standing where a page stands - a window's view - holds the arrangement its view builds: the
    /// arrangement stands there too, and so does the next as the anchor's view builds it again.
    func testAnArrangementAnAnchorHoldsStandsWhereThePageStands() throws {
        let (shows, split) = (State(wrappedValue: true), State(wrappedValue: false))
        let renders = Renders()
        let first = renders.settled(Node.window(
            StackPresenting(shows: shows.projectedValue, split: split.projectedValue), session: WindowSession()))
        let anchor = try XCTUnwrap(first.children.first)
        XCTAssertEqual(anchor.type, .anchor)
        XCTAssertEqual(anchor.children.map(\.type), [.navigationStack, .sheet])

        split.wrappedValue = true
        let flipped = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(flipped.subtree.first { $0.type == .anchor }?.children.first?.type, .sidebarView)
    }

    /// What the view a page shows says of the page reaches it through the anchor: each branch's title.
    func testAPageHearsTheViewItsAnchorShows() throws {
        let renders = Renders()
        let wide = State(wrappedValue: false)
        let narrow = renders.settled(Node.window(TitledBranches(wide: wide.projectedValue), session: WindowSession()))
        wide.wrappedValue = true
        let widened = renders.revisit(changed: Renderer.shared.pendingChanges)

        XCTAssertEqual(narrow.subtree.first { $0.type == .page }?.properties["PageElement.title"], .string("Narrow"))
        XCTAssertEqual(widened.subtree.first { $0.type == .page }?.properties["PageElement.title"], .string("Wide"))
    }

    /// THE KEY AN ARRANGEMENT GIVES A PAGE IS WHO THE PAGE IS, an anchor over it or not, whatever id the page's own arrangement was
    /// given: a tab's value, a route of a stack, what a sheet shows.
    func testAPagesKeyIsWhoTheViewUnderItsAnchorIs() throws {
        let path = State(wrappedValue: [Int]())
        @ViewBuilder func either(_ other: Bool) -> some View {
            if other {
                NavigationStack(path.projectedValue) { Text("Note") } destination: { _ in Text("Next") }
            } else {
                NavigationStack(path.projectedValue) { Text("Log") } destination: { _ in Text("Next") }
            }
        }
        func page() -> some View { either(false).id("home").onCreated {} }
        let tabs = TabView(["home", "work"]) { _ in page() }.node.built.children
        XCTAssertEqual(tabs.map(\.type), [.anchor, .anchor])
        XCTAssertEqual(tabs.map { $0.children.first?.identity }, [AuthoredIdentity("home"), AuthoredIdentity("work")])
        XCTAssertEqual(Set(tabs.map(\.identity)).count, 2)

        let pushed = NavigationStack(State(wrappedValue: ["log", "log"]).projectedValue) { Text("Root") } destination: { _ in page() }
        let pages = pushed.node.built.children.dropFirst().map { $0.children.first?.identity }
        XCTAssertEqual(pages.count, 2)
        XCTAssertEqual(Set(pages).count, 2, "two pages of a stack are one")
    }

    /// A REPEATED KEY IS SAID AS THE AUTHOR WROTE IT, an anchor over the row or not.
    func testARepeatedKeyOverAnAnchorIsSaidAsItWasWritten() {
        let renders = Renders()
        renders.render(VStack {
            ForEach(["twice-said", "twice-said"]) { _ in branches(false).onCreated {} }
        }.node)
        XCTAssertTrue(hasComplained("share the identity \"twice-said\""))
    }

    /// A ROW A SCOPE KEEPS IS KEPT WITH ITS LIFETIME: hidden, it is not destroyed, and shown again it is not created anew.
    func testAParkedForEachRowKeepsItsAnchorAndItsLifetime() {
        var log: [String] = []

        func tree(_ rows: [String], named: Bool, second: Bool, keeping: [String]) -> Node {
            func row(_ name: String) -> some View {
                branches(false)
                    .onCreated { log.append("created") }
                    .onDestroying { log.append("destroyed") }
            }
            return VStack {
                VStack { if named { ForEach(second ? [] : rows) { row($0).id($0) } } else { ForEach(second ? [] : rows) { row($0) } } }
                VStack { if named { ForEach(second ? rows : []) { row($0).id($0) } } else { ForEach(second ? rows : []) { row($0) } } }
            }
            .identityScope(keeping: keeping).node
        }

        for named in [false, true] {
            log = []
            let renders = Renders()
            func shows(_ rows: [String], second: Bool = false, keeping: [String] = ["note"]) {
                renders.render(tree(rows, named: named, second: second, keeping: keeping))
            }
            shows(["note"])
            XCTAssertEqual(log, ["created"])
            shows([])
            XCTAssertEqual(log, ["created"], "parking the row destroyed its anchor, named \(named)")
            shows(["note"])
            XCTAssertEqual(log, ["created"], "the parked row was created twice, named \(named)")
            shows(["note"], second: true)
            XCTAssertEqual(log, ["created"], "moved to the other container it is the same, named \(named)")
            shows([], second: true, keeping: [])
            XCTAssertEqual(log, ["created", "destroyed"], "kept no more, it goes once, named \(named)")
        }
    }

    /// A PANEL MADE ANEW UNDER ITS OLD NAME IS GIVEN THE KEPT VIEW WHOLE: its host made the panel from nothing.
    func testAReplacementParentTransfersTheAnchoredViewItKeeps() throws {
        let renders = Renders()

        func tree(_ grid: Bool) -> Node {
            func note() -> some View {
                branches(false).id("note").onCreated {}
            }
            return VStack {
                if grid {
                    Grid { note() }.id("pane")
                } else {
                    VStack { note() }.id("pane")
                }
            }
            .identityScope(keeping: ["note"]).node
        }

        let first = renders.render(tree(false))
        let original = try XCTUnwrap(first.subtree.first {
            $0.type == .anchor && $0.scopedIdentity
        })

        let update = renders.render(tree(true))
        let pane = try XCTUnwrap(update.subtree.first {
            $0.id == .named("pane")
        })
        XCTAssertTrue(pane.replace)
        let kept = try XCTUnwrap(pane.children.first)
        XCTAssertEqual(kept.id, original.id)
        XCTAssertTrue(kept.scopedIdentity,
                      "the new grid will release the kept opening with its old stack")
        XCTAssertEqual(kept.children.first?.properties[.text], .string("Narrow"),
                       "the replacement received an empty anchor")
    }

    /// A PANEL ON AN ANCHOR SAYS ITS LENGTH TO ITS SPLIT, and is no misplaced view.
    func testAnAnchoredPanelsLengthBelongsToItsSplit() {
        Renders().render(SplitView(.horizontal) {
            branches(false).splitLength(.proportional(3)).onCreated {}
            Text("Preview")
        }.node)

        XCTAssertFalse(hasComplained(
            "Text's \(PropertyKey.splitLength) places it in a SplitView, and it stands in a Anchor"),
            "a valid anchored panel was diagnosed as misplaced")
    }

    /// WHAT IS PRESENTED FOR A VALUE IS NO KEPT VIEW, though the value is named as one.
    func testASheetOrAPopoverOfAValueTakesNoKeptViewsPlace() {
        for (key, asPopover) in [("plan-of-a-sheet", false), ("plan-of-a-popover", true)] {
            let (asked, draft) = (State<String?>(wrappedValue: nil), State(wrappedValue: "Draft"))
            let renders = Renders()
            func tree() -> Node {
                VStack {
                    if asPopover {
                        Button("Rename") {}.popover(item: asked.projectedValue) { Text("Rename \($0)") }
                    } else {
                        Button("Rename") {}.sheet(item: asked.projectedValue) { Text("Rename \($0)") }
                    }
                    TextField(draft.projectedValue).id(key)
                }
                .identityScope(keeping: [key]).node
            }
            renders.render(tree())
            asked.wrappedValue = key
            let shown = renders.render(tree())
            XCTAssertTrue(shown.subtree.contains { $0.properties[.text] == .string("Rename \(key)") }, "nothing presented")
            XCTAssertFalse(hasComplained("the identity \"\(key)\" in two places"), "it took the editor's place")
        }
    }

    /// WHAT THE LIBRARY NUMBERS FOR ITSELF - a layout's holders, the dots - TAKES NO KEPT VIEW'S PLACE.
    func testPrivateLayoutAndDotNumbersCannotReserveAnEditor() throws {
        for dots in [false, true] {
            let draft = State(wrappedValue: "Unsaved")
            let renders = Renders()

            func tree(_ showing: Bool) -> Node {
                VStack {
                    if showing {
                        if dots {
                            PositionDots(count: 3, position: 0)
                        } else {
                            Layout(["card"]) { name in
                                Text(name)
                            } placements: { context in
                                [Placement(context.bounds)]
                            }
                        }
                    }
                    TextEditor(draft.projectedValue).id(1)
                }
                .identityScope(keeping: [1]).node
            }

            let original = try XCTUnwrap(renders.render(tree(false))
                .subtree.first { $0.type == .textEditor })
            renders.render(tree(true))

            let editor = try XCTUnwrap(renders.elements.first {
                $0.type == .textEditor
            }, "a private number took the document's place, dots \(dots)")
            XCTAssertEqual(editor.id, original.id)
        }
    }

    /// WHAT SHOWS A KEPT VIEW HAS IT, wherever it is written: the parking place takes what is left.
    func testAnOverlayWrittenAfterTheScopeGetsItsEditorFirst() throws {
        let draft = State(wrappedValue: "Unsaved")
        let renders = Renders()

        func tree() -> Node {
            VStack { Text("Workspace") }
                .identityScope(keeping: ["floating-draft"])
                .overlays {
                    TextField(draft.projectedValue).id("floating-draft")
                }
                .node
        }

        let first = renders.render(tree())
        let original = try XCTUnwrap(first.subtree.first {
            $0.type == .textField
        })

        let whole = renders.renderFromScratch(tree())
        let overlay = try XCTUnwrap(whole.subtree.first {
            $0.type == .overlay
        })
        let field = try XCTUnwrap(overlay.subtree.first {
            $0.type == .textField
        }, "the scope parked the overlay's visible editor")

        XCTAssertEqual(field.id, original.id)
        XCTAssertFalse(hasComplained(
            "the identity \"floating-draft\" in two places"),
            "there is only one declaration")
    }

    /// A KEPT VIEW IN A KEPT VIEW STAYS IN IT as both are set aside.
    func testParkingAPanelKeepsItsReservedChildInsideIt() throws {
        for keys in [["kept-draft", "kept-panel"],
                     ["kept-panel", "kept-draft"]] {
            let renders = Renders()
            let draft = State(wrappedValue: "Draft")

            func tree(_ showing: Bool) -> Node {
                VStack {
                    if showing {
                        VStack {
                            TextField(draft.projectedValue).id("kept-draft")
                        }
                        .layoutDirection(.rightToLeft)
                        .id("kept-panel")
                    }
                }
                .identityScope(keeping: keys).node
            }

            renders.render(tree(true))
            let original = try XCTUnwrap(renders.elements.first {
                $0.type == .textField
            })
            renders.render(tree(false))

            let scope = try XCTUnwrap(renders.elements.first {
                $0.scopedEntries != nil
            })
            let parking = try XCTUnwrap(scope.children.first {
                $0.properties[.isVisible] == .bool(false)
            })

            XCTAssertEqual(parking.children.count, 1,
                           "the document was taken out of its panel, \(keys)")
            XCTAssertEqual(parking.children.first?.children.first?.id,
                           original.id, "the panel lost its document")
            XCTAssertFalse(hasComplained(
                "the identity \"kept-draft\" in two places"),
                "parking invented a duplicate")
        }
    }

    /// A SCOPE IS NO STACK OF THE AUTHOR'S: a style of every ZStack dresses none of its own.
    func testAnIdentityScopeWearsNoImplicitStackStyle() throws {
        let sheet = StyleSheet { Style<ZStack>().opacity(0.5) }
        let renders = Renders()
        renders.render(
            ZStack { Text("Document").id("draft") }
                .identityScope(keeping: ["draft"]).node,
            styles: sheet)

        let scope = try XCTUnwrap(renders.elements.first {
            $0.scopedEntries != nil
        })
        let authored = try XCTUnwrap(scope.children.first)
        let parking = try XCTUnwrap(scope.children.last)

        XCTAssertEqual(authored.properties[.opacity], .number(0.5))
        XCTAssertNil(scope.properties[.opacity],
                     "the identity modifier dimmed the document again")
        XCTAssertNil(parking.properties[.opacity],
                     "the application's style reached the parking place")
    }

    /// A KEPT VIEW SHOWN WITHOUT THE KEPT PANEL THAT HELD IT stands in one place, and nothing is said of two.
    func testAKeptViewShownWithoutItsKeptPanelIsNoDuplicate() throws {
        let renders = Renders()
        let draft = State(wrappedValue: "Draft")

        func tree(_ wide: Bool) -> Node {
            VStack {
                if wide {
                    VStack {
                        TextField(draft.projectedValue).id("lone-draft")
                    }
                    .id("lone-panel")
                } else {
                    TextField(draft.projectedValue).id("lone-draft")
                }
            }
            .identityScope(keeping: ["lone-panel", "lone-draft"]).node
        }

        renders.render(tree(true))
        let original = try XCTUnwrap(renders.elements.first { $0.type == .textField })
        renders.render(tree(false))
        renders.render(tree(false))

        XCTAssertEqual(renders.elements.filter { $0.type == .textField }.map(\.id), [original.id])
        XCTAssertFalse(hasComplained("the identity \"lone-draft\" in two places"),
                       "the panel set aside was heard as a second place")
    }

    private struct KeptPanel: View {
        var body: some View {
            VStack { Text("Inside").id("draft") }
        }
    }

    /// A PANEL SET ASIDE GIVES WAY though nothing of it changed: what shows is described once.
    func testACarriedParkedPanelCannotClaimTheVisibleDraft() {
        let renders = Renders()

        func tree(_ stage: Int) -> Node {
            VStack {
                if stage == 0 { KeptPanel().id("panel") }
                if stage == 2 { Text("Outside").id("draft") }
            }
            .identityScope(keeping: ["panel", "draft"]).node
        }

        renders.render(tree(0))
        renders.render(tree(1))
        renders.render(tree(2))

        XCTAssertEqual(renders.words(), ["Outside"],
                       "the carried panel retained a second draft")
    }

    /// A KEPT VIEW WHOSE KEY IS TAKEN AWAY ENDS ONCE, and no panel set aside makes it again.
    func testClosingADraftEndsItThoughItsPanelIsParked() {
        for undocked in [false, true] {
            let renders = Renders()
            var life: [String] = []

            func draft() -> some View {
                Text("Draft")
                    .id("draft")
                    .onCreated { life.append("created") }
                    .onDestroying { life.append("destroyed") }
            }

            func tree(_ stage: Int) -> Node {
                let keys = stage < 2
                    ? ["panel", "draft"] : ["panel"]

                return VStack {
                    if stage == 0 {
                        VStack { draft() }.id("panel")
                    }
                    if stage == 1 && undocked {
                        draft()
                    }
                }
                .identityScope(keeping: keys).node
            }

            renders.render(tree(0))
            renders.render(tree(1))
            XCTAssertEqual(life, ["created"])

            for stage in [2, 3, 4] {
                renders.render(tree(stage))
                XCTAssertEqual(
                    renders.words(), [],
                    "the parked panel holds a closed draft, "
                        + "undocked \(undocked), stage \(stage)")
                XCTAssertEqual(
                    life, ["created", "destroyed"],
                    "closing the draft gave it another life, "
                        + "undocked \(undocked), stage \(stage)")
            }
        }
    }

    /// A VIEW LEFT OUT OF ITS PANEL IS NOT MADE BY IT once its key is given up.
    func testAPanelMakesNoClosedViewThatWasLeftOutOfIt() {
        let renders = Renders()
        var life: [String] = []
        func draft() -> some View {
            Text("Draft").id("left-out")
                .onCreated { life.append("created") }
                .onDestroying { life.append("destroyed") }
        }
        func tree(_ shown: Bool) -> Node {
            VStack {
                if shown {
                    draft()
                    VStack { draft() }.id("panel")
                }
            }
            .identityScope(keeping: shown ? ["panel", "left-out"] : ["panel"]).node
        }
        renders.render(tree(true))
        XCTAssertTrue(hasComplained("the identity \"left-out\" in two places"))
        renders.render(tree(false))
        renders.render(tree(false))
        XCTAssertEqual(renders.words(), [], "the parked panel made the closed draft")
        XCTAssertEqual(life, ["created", "destroyed"])
    }

    /// A PANEL SET ASIDE MAKES NO CLOSED VIEW it came to ask for while it was aside.
    func testAParkedPanelRemembersAChildItHadToLeaveOut() {
        let renders = Renders()
        let wantsEditor = State(wrappedValue: false)
        var life: [String] = []

        func draft() -> some View {
            Text("Draft").id("draft")
                .onCreated { life.append("created") }
                .onDestroying { life.append("destroyed") }
        }

        func tree(_ stage: Int) -> Node {
            VStack {
                if stage == 0 {
                    VStack {
                        if wantsEditor.wrappedValue { draft() }
                    }
                    .id("panel")
                }
                if stage < 2 { draft() }
            }
            .identityScope(keeping: stage < 2
                ? ["panel", "draft"] : ["panel"]).node
        }

        renders.render(tree(0))
        wantsEditor.wrappedValue = true
        renders.render(tree(1), changed: Renderer.shared.pendingChanges)

        XCTAssertEqual(renders.words(), ["Draft"])
        XCTAssertEqual(life, ["created"])

        for stage in [2, 3, 4] {
            renders.render(tree(stage))
            XCTAssertEqual(renders.words(), [],
                           "the parked panel recreated the closed editor")
            XCTAssertEqual(life, ["created", "destroyed"])
        }
    }
}

/// The two roads what is written on a view takes onto what it builds.
private enum Road {
    case root, anchor
}

/// A Pressed state laying `opacity`, and a background besides where `extra`.
private func state(_ opacity: Double, extra: Bool = false) -> DeclaredState {
    var setters: [PropertyKey: MemberValue] = [VisualElementContract.opacity.token: .number(opacity)]
    if extra { setters[BackgroundElementContract.background.token] = .color(red: 0, green: 0, blue: 0, alpha: 255) }
    return DeclaredState(key: ControlStateName.pressed, setters: setters)
}

/// A root saying `states` and `listeners` itself, with `writing` and `hearing` written on its view - folded onto it,
/// or through the anchor the view stands on.
@MainActor private func landed(
    _ states: [DeclaredState], _ listeners: [ControlStateListener], over road: Road,
    writing: [DeclaredState], _ hearing: [ControlStateListener]
) -> Node {
    var root = Node(contract: TextContract.self)
    (root.controlStates, root.controlStateListeners) = (states, listeners)
    let write: (inout Node) -> Void = { node in
        node.controlStates = writing.reduce(node.controlStates, written(_:adding:))
        node.controlStateListeners += hearing
    }

    switch road {
    case .root:
        var view = Node(contract: TextContract.self)
        write(&view)
        root.land(view)
        return root
    case .anchor:
        let anchor = root.writing({ $0.created.append({}) }, flips: true).writing(write, flips: true)
        return anchor.children[0]
    }
}
