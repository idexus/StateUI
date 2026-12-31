// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
#if os(Windows)
import CRT
#endif

/// The mounted tree every Swift runtime shares: patches, drift, leaving and the frame walk.
@MainActor
final class MountedTreeTests: XCTestCase {
    /// An arranged patch mounts every child in order, each with its native half applied once.
    @MainActor
    func testAPatchMountsItsChildrenInOrder() {
        let (tree, log) = Self.tree()
        tree.apply(Self.stack("stack", ["a", "b", "c"]), complete: true)

        XCTAssertEqual(tree.root?.children.map(\.id), [.named("a"), .named("b"), .named("c")])
        XCTAssertEqual(log.applied.filter { $0 == "a" }.count, 1)
        XCTAssertEqual(log.applied.last, "stack", "a parent is presented after its children")
    }

    /// A page made under an arrangement's ground presents the background it never wrote, so its host draws it there;
    /// one with its own presents its own.
    @MainActor
    func testAPageMadeUnderAGroundPresentsItsBackground() {
        let (tree, log) = Self.tree()
        var plain = HostPatch(id: .named("plain"), type: .page)
        plain.children = .arranged([])
        var stack = HostPatch(id: .named("stack"), type: .navigationStack)
        stack.properties[.background] = .string("stack")
        stack.children = .arranged([plain])
        tree.apply(stack, complete: true)

        XCTAssertEqual(log.changed["plain"]?.contains(.background), true)
    }

    /// A sparse message naming a child the element does not hold is drift, and mounts nothing.
    @MainActor
    func testASparseMessageNamingAStrangerDrifts() {
        let (tree, _) = Self.tree()
        tree.apply(Self.stack("stack", ["a"]), complete: true)

        var sparse = HostPatch(id: .named("stack"), type: .stack)
        sparse.children = .changed([HostPatch(id: .named("stranger"), type: .text)])
        tree.intake.take(sparse, generation: 2) { tree.apply($0, complete: false) }

        XCTAssertEqual(tree.root?.children.map(\.id), [.named("a")])
        XCTAssertTrue(tree.intake.lastDrift?.contains("stranger") ?? false)
        XCTAssertEqual(tree.intake.baseline, 0, "a drifted message claims no generation")
    }

    /// A child of another type sent without `replace` is drift too; with `replace` it is mounted anew.
    @MainActor
    func testAChildOfAnotherTypeIsDriftUnlessReplaced() {
        let (tree, _) = Self.tree()
        tree.apply(Self.stack("stack", ["a"]), complete: true)
        let first = tree.root?.children.first

        var sparse = HostPatch(id: .named("stack"), type: .stack)
        sparse.children = .changed([HostPatch(id: .named("a"), type: .button)])
        tree.intake.take(sparse, generation: 2) { tree.apply($0, complete: false) }
        XCTAssertTrue(tree.root?.children.first === first)
        XCTAssertNotNil(tree.intake.lastDrift)

        var replacing = HostPatch(id: .named("a"), type: .button)
        replacing.replace = true
        sparse.children = .changed([replacing])
        tree.intake.take(sparse, generation: 3) { tree.apply($0, complete: false) }
        XCTAssertEqual(tree.root?.children.first?.type, .button)
        XCTAssertEqual(tree.intake.baseline, 3)
    }

    /// A complete message names everything of an element it keeps - its properties, handlers, ties and motion - so
    /// what it leaves out goes though it clears nothing: the core cleared it against its own tree, which this host
    /// may never have held whole.
    @MainActor
    func testACompleteMessageTakesAwayWhatItDoesNotName() {
        let (tree, log) = Self.tree()
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties = [.zIndex: .number(1), .background: .string("left over")]
        label.events = .replace([.clicked: 5])
        label.driven = .replace([.value: HostStateAttachment(state: 700, direction: .inOut, door: .animated, laneKind: .number)])
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.layoutMotion = HostLayoutMotion(law: .none, lanes: .all)
        stack.children = .arranged([label])
        tree.apply(stack, complete: true)
        let kept = tree.root?.children.first
        log.changed = [:]

        var named = HostPatch(id: .named("label"), type: .text)
        named.properties = [.zIndex: .number(1)]
        var again = HostPatch(id: .named("stack"), type: .stack)
        again.children = .arranged([named])
        tree.apply(again, complete: true)

        XCTAssertTrue(tree.root?.children.first === kept, "the element is kept")
        XCTAssertEqual(kept?.properties, [.zIndex: .number(1)])
        XCTAssertEqual(kept?.events, [:])
        XCTAssertEqual(kept?.driven.isEmpty, true)
        XCTAssertNil(tree.root?.layoutMotion, "the inherited motion")
        XCTAssertEqual(log.changed["label"]?.contains(.background), true, "its native half hears the value go")
    }

    /// A complete message changes nothing it names as it stands: a value and a state's binding the element holds
    /// already reach its native half as no change - a control writing what it is told anew, as a web view loading its
    /// source again, would lose what the user did with it.
    @MainActor
    func testACompleteMessageChangesNothingItNamesAsItStands() {
        let (tree, log) = Self.tree()
        let attachment = HostStateAttachment(state: 700, direction: .inOut, door: .animated, laneKind: .number)
        func stack(_ text: String) -> HostPatch {
            var label = HostPatch(id: .named("label"), type: .text)
            label.properties = [.zIndex: .number(1), .text: .string(text)]
            label.driven = .replace([.value: attachment])
            var stack = HostPatch(id: .named("stack"), type: .stack)
            stack.children = .arranged([label])
            return stack
        }
        tree.apply(stack("Notes"), complete: true)
        log.changed = [:]

        tree.apply(stack("Notes"), complete: true)
        XCTAssertEqual(log.changed["label"] ?? [], [], "what stands as named")

        log.changed = [:]
        tree.apply(stack("Inbox"), complete: true)
        XCTAssertEqual(log.changed["label"] ?? [], [.text], "what the message names otherwise")
    }

    /// A sparse message leaves what it does not name as it stands.
    @MainActor
    func testASparseMessageKeepsWhatItDoesNotName() {
        let (tree, _) = Self.tree()
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties = [.zIndex: .number(1), .background: .string("kept")]
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([label])
        tree.apply(stack, complete: true)

        label.properties = [.zIndex: .number(2)]
        stack.children = .changed([label])
        tree.apply(stack, complete: false)

        XCTAssertEqual(tree.root?.children.first?.properties, [.zIndex: .number(2), .background: .string("kept")])
    }

    /// An element that leaves takes everything under it along, native halves and worn states included.
    @MainActor
    func testALeavingElementDetachesItsSubtree() {
        let (tree, log) = Self.tree()
        var row = HostPatch(id: .named("row"), type: .stack)
        var bound = HostPatch(id: .named("bound"), type: .slider)
        bound.driven = .replace([.value: HostStateAttachment(state: 700, direction: .inOut, door: .animated, laneKind: .number)])
        row.children = .arranged([bound])
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([row])
        tree.apply(stack, complete: true)
        let standing = HostChannelLanes(value: [0], destination: [0], velocity: [0], law: .none, completion: nil, stopped: 0)
        _ = tree.stateChannels.standingValue(
            for: HostStateAttachment(state: 700, direction: .inOut, door: .animated, laneKind: .number),
            from: HostBoundary.value(of: standing),
            now: 0,
            reducesMotion: false)
        XCTAssertEqual(tree.stateChannels.count, 1)

        stack.children = .arranged([])
        tree.apply(stack, complete: false)

        XCTAssertEqual(Set(log.left), ["row", "bound"])
        XCTAssertEqual(tree.stateChannels.count, 0, "the last wearer took the channel along")
    }

    /// A row arriving after another of its kind left is mounted anew: the tree keeps nothing an arrangement dropped.
    @MainActor
    func testARowArrivingAfterOneOfItsKindLeftIsMountedAnew() {
        let (tree, log) = Self.tree()
        func layers(_ rows: [String]) -> HostPatch {
            var layers = HostPatch(id: .named("layers"), type: .zStack)
            layers.children = .arranged(rows.map { HostPatch(id: .named($0), type: .text) })
            return layers
        }
        tree.apply(layers(["a"]), complete: true)
        let first = tree.root?.children.first

        tree.apply(layers([]), complete: false)
        XCTAssertEqual(log.left, ["a"])

        tree.apply(layers(["b"]), complete: false)
        XCTAssertFalse(tree.root?.children.first === first)
        XCTAssertEqual(tree.root?.children.first?.id, .named("b"))
    }

    /// While an inspector records, a message applied tells it the host's half on the pass of its generation:
    /// the elements walked, made and kept, and each scene's part by its place in the application.
    @MainActor
    func testAMessageAppliedTellsTheInspectorWhatItCost() throws {
        TwoScenes.register()
        HostBoundary.connectWindow()
        HostBoundary.connectWindow(kind: "tree.second")
        Inspection.start()
        defer {
            Inspection.stop()
            OpenScenes.shared.reset()
        }
        for generation: Int32 in 1...3 {
            Inspection.begin(road: .build, causes: [])
            Inspection.end(generation: generation, describe: 0, keep: true)
        }

        func patch(_ id: String, _ type: NodeType, _ children: HostChildrenUpdate = .unchanged) -> HostPatch {
            var patch = HostPatch(id: .named(id), type: type)
            patch.children = children
            return patch
        }
        func list(_ rows: [String]) -> HostPatch {
            patch("list", .zStack, .arranged(rows.map { patch($0, .text) }))
        }
        func secondScene(_ rows: [String]) -> HostPatch {
            patch("application", .application, .changed([patch("2", .scene, .changed([list(rows)]))]))
        }

        let (tree, _) = Self.tree()
        let whole = patch("application", .application, .arranged([
            patch("1", .scene, .arranged([patch("a", .text)])),
            patch("2", .scene, .arranged([list(["r1"])])),
        ]))
        tree.intake.take(whole, generation: 1) { tree.apply($0, complete: true) }
        tree.intake.take(secondScene([]), generation: 2) { tree.apply($0, complete: false) }
        tree.intake.take(secondScene(["r2"]), generation: 3) { tree.apply($0, complete: false) }

        let hosts = try Inspection.passes.map { try XCTUnwrap($0.applied, "no host half for #\($0.generation)") }
        XCTAssertEqual(
            hosts.map { [$0.nodes, $0.made, $0.kept] }, [[6, 6, 0], [3, 0, 3], [4, 1, 3]])
        XCTAssertTrue(hosts.allSatisfy { $0.apply > 0 })
        XCTAssertEqual(hosts.map { $0.scenes.map { $0 > 0 } }, [[true, true], [false, true], [false, true]])
    }

    /// An element whose direction turns has every layout under it that inherits the direction arrange its
    /// children again; one that says its own direction, and what stands under it, is left as it is.
    @MainActor
    func testADirectionTurnedArrangesTheLayoutsThatInheritIt() {
        let (tree, log) = Self.tree()
        var own = Self.stack("own", ["b"])
        own.properties = [.layoutDirection: .enumeration(LayoutDirection.leftToRight.rawValue)]
        var outer = HostPatch(id: .named("outer"), type: .stack)
        outer.children = .arranged([Self.stack("inner", ["a"]), own])
        tree.apply(outer, complete: true)
        log.arranged.removeAll()

        var turned = HostPatch(id: .named("outer"), type: .stack)
        turned.properties = [.layoutDirection: .enumeration(LayoutDirection.rightToLeft.rawValue)]
        tree.apply(turned, complete: false)

        XCTAssertEqual(tree.root?.children.map(\.layoutDirection), [.rightToLeft, .leftToRight])
        XCTAssertEqual(log.arranged, ["inner"])
    }

    /// Every element hears its direction as it is made and again as it turns - each one under the turned element
    /// that inherits the direction, its views and their contents alike; one that says its own, and what stands
    /// under it, hears nothing.
    @MainActor
    func testEveryElementHearsItsDirectionMadeAndTurned() {
        let (tree, log) = Self.tree()
        var own = Self.stack("own", ["b"])
        own.properties = [.layoutDirection: .enumeration(LayoutDirection.leftToRight.rawValue)]
        var outer = HostPatch(id: .named("outer"), type: .stack)
        outer.children = .arranged([Self.stack("inner", ["a"]), own])
        tree.apply(outer, complete: true)
        XCTAssertEqual(Set(log.turned), ["outer", "inner", "a", "own", "b"], "each as it is made")
        log.turned.removeAll()

        var turned = HostPatch(id: .named("outer"), type: .stack)
        turned.properties = [.layoutDirection: .enumeration(LayoutDirection.rightToLeft.rawValue)]
        tree.apply(turned, complete: false)

        XCTAssertEqual(log.turned, ["outer", "inner", "a"])
    }

    /// A DIRECTION A PATCH TURNS CARRIES EVERY LAYOUT UNDER IT to its new places, as the patch carries the turned
    /// one's: each arranges under its motion, from where its children stood. The language's direction turning lays
    /// the tree out where it now stands.
    @MainActor
    func testADirectionAPatchTurnsCarriesTheLayoutsUnderIt() {
        let (tree, log) = Self.tree()
        let locale = StandardEnvironment.locale
        defer { locale.writingDirection = .leftToRight }
        var outer = HostPatch(id: .named("outer"), type: .zStack)
        outer.children = .arranged([Self.stack("inner", ["a"])])
        tree.apply(outer, complete: true)
        tree.followTheLanguagesDirection()
        log.arrange()

        var turned = HostPatch(id: .named("outer"), type: .zStack)
        turned.properties = [.layoutDirection: .enumeration(LayoutDirection.rightToLeft.rawValue)]
        tree.apply(turned, complete: false)
        XCTAssertEqual(log.traveling, ["inner"], "the turned one's own patch carries it")

        log.arrange()
        locale.writingDirection = .rightToLeft
        tree.followTheLanguagesDirection()
        XCTAssertEqual(log.traveling, [], "the language's turn")
    }

    /// The language's direction turning lays the whole tree out again, and only a turn does.
    @MainActor
    func testTheLanguagesDirectionTurningArrangesEveryLayout() {
        let (tree, log) = Self.tree()
        let locale = StandardEnvironment.locale
        defer { locale.writingDirection = .leftToRight }
        tree.apply(Self.stack("stack", ["a"]), complete: true)
        tree.followTheLanguagesDirection()
        log.arranged.removeAll()

        tree.followTheLanguagesDirection()
        XCTAssertEqual(log.arranged, [], "the language did not turn")

        locale.writingDirection = .rightToLeft
        tree.followTheLanguagesDirection()
        XCTAssertEqual(tree.root?.layoutDirection, .rightToLeft)
        XCTAssertEqual(log.arranged, ["stack"])
    }

    /// The language's direction turning reaches what an arrangement holds apart from its pages - an inset around
    /// it, and the layout its layer holds - as it reaches the pages.
    func testTheLanguagesDirectionReachesAnArrangementsInsets() {
        let (tree, log) = Self.tree()
        let locale = StandardEnvironment.locale
        defer { locale.writingDirection = .leftToRight }
        var layer = HostPatch(id: .named("layer"), type: .zStack)
        layer.children = .arranged([Self.stack("rail", ["tool"])])
        var inset = HostPatch(id: .named("inset"), type: .safeAreaInset)
        inset.children = .arranged([layer])
        var stack = HostPatch(id: .named("pages"), type: .navigationStack)
        stack.children = .arranged([HostPatch(id: .named("root"), type: .page), inset])
        tree.apply(stack, complete: true)
        tree.followTheLanguagesDirection()
        (log.arranged, log.turned) = ([], [])

        locale.writingDirection = .rightToLeft
        tree.followTheLanguagesDirection()
        XCTAssertTrue(log.turned.contains("inset"), "the inset heard the turn: \(log.turned)")
        XCTAssertTrue(log.turned.contains("rail"), "and the layout in its layer")
        XCTAssertTrue(log.arranged.contains("rail"), "which arranged its children again: \(log.arranged)")
    }

    /// With the tally on, a message that stands alone writes the running totals; one right behind it writes
    /// nothing, and the next after a quiet spell writes them all again.
    @MainActor
    func testTheTallyIsWrittenAfterAMessageThatStandsAlone() {
        var written: [String] = []
        var clock = 0.0
        let (tree, _) = Self.tree(
            diagnostics: Diagnostics(tallies: true, inspects: false) { written.append($0) }, now: { clock })

        tree.apply(Self.stack("stack", ["a", "b"]), complete: true)
        tree.apply(Self.stack("stack", ["a", "b", "c"]), complete: false)
        clock = 400
        tree.apply(Self.stack("stack", ["a"]), complete: false)

        XCTAssertEqual(written.count, 2, written.joined())
        XCTAssertTrue(written[0].hasPrefix("StateUI tally: applies 1  nodes 3  made 3  kept 0  renders "), written[0])
        XCTAssertTrue(written[1].hasPrefix("StateUI tally: applies 3  nodes 9  made 4  kept 5  renders "), written[1])
        XCTAssertTrue(written[1].hasSuffix(" ms total\n"), written[1])
    }

    /// A host counting its own views alive has the count written beside the elements alive and the runs under
    /// way: a view outliving its element shows there, where the elements' count stays.
    @MainActor
    func testTheTallyWritesTheViewsAHostCountsAlive() {
        var written: [String] = []
        var diagnostics = Diagnostics(tallies: true, inspects: false) { written.append($0) }
        diagnostics.views = { 7 }
        let (tree, _) = Self.tree(diagnostics: diagnostics)

        tree.apply(Self.stack("stack", ["a", "b"]), complete: true)

        let runs = HostBoundary.tally.runs
        let elements = MountedElement.liveCount
        XCTAssertTrue(written.first?.contains("  runs \(runs)  views 7  elements \(elements)  apply ") ?? false, written.joined())
    }

    /// An element the tree dropped is counted alive while something still holds it, and out once it is let go - what
    /// finds a host holding an element after it left.
    @MainActor
    func testAnElementHeldAfterTheTreeDroppedItIsCountedAlive() throws {
        let (tree, _) = Self.tree()
        tree.apply(Self.stack("stack", ["a", "b"]), complete: true)
        let standing = MountedElement.liveCount
        var held = try XCTUnwrap(tree.root?.children.last)

        tree.apply(Self.stack("stack", ["a"]), complete: true)
        XCTAssertEqual(tree.root?.children.count, 1)
        XCTAssertEqual(MountedElement.liveCount, standing, "dropped, still held")

        held = try XCTUnwrap(tree.root?.children.first)
        XCTAssertEqual(MountedElement.liveCount, standing - 1, "let go")
        XCTAssertEqual(held.id, .named("a"))
    }

    /// With the passes asked for, the tree starts the inspector's recording, and each message applied writes
    /// the pass it ended as text.
    @MainActor
    func testEveryPassIsWrittenAsTextWhenAskedFor() {
        defer {
            Inspection.logging = false
            Inspection.stop()
        }
        var written: [String] = []
        let (tree, _) = Self.tree(diagnostics: Diagnostics(tallies: false, inspects: true) { written.append($0) })
        XCTAssertTrue(Inspection.recording, "the tree starts the recording itself")

        Inspection.begin(road: .build, causes: ["count"])
        Inspection.end(generation: 1, describe: 12, keep: true)
        tree.intake.take(Self.stack("stack", ["a"]), generation: 1) { tree.apply($0, complete: true) }

        XCTAssertEqual(written.count, 1)
        XCTAssertTrue(written.first?.contains(" build ") ?? false, written.joined())
        XCTAssertTrue(written.first?.contains(" for count · Swift 12 µs · host ") ?? false, written.joined())
        XCTAssertTrue(written.first?.contains(" 2 nodes, 2 made, 0 kept") ?? false, written.joined())
    }

    /// The switches are read off the process's environment: `1` turns one on, anything else leaves it off.
    func testTheSwitchesAreReadOffTheProcesssEnvironment() {
        defer { Self.setEnvironment("STATEUI_TALLY", nil) }

        Self.setEnvironment("STATEUI_TALLY", "1")
        XCTAssertTrue(Diagnostics.environment.tallies)

        Self.setEnvironment("STATEUI_TALLY", "0")
        XCTAssertFalse(Diagnostics.environment.tallies)
    }

    /// A frame arranges a parent once when a child's place changed; an element without a view passes it up.
    @MainActor
    func testAFrameArrangesTheParentThatPlacesAChangedChild() {
        let (tree, log) = Self.tree(viewless: ["bare"])
        var child = HostPatch(id: .named("child"), type: .text)
        child.properties = [VisualElementContract.width.token: .number(10)]
        var bare = HostPatch(id: .named("bare"), type: .zStack)
        bare.children = .arranged([child])
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([bare])
        tree.apply(stack, complete: true)
        log.arranged.removeAll()

        let childMount = tree.root!.children[0].children[0].mount
        tree.present(states: [:], properties: [childMount: [VisualElementContract.width.token]])

        XCTAssertEqual(log.arranged, ["child", "bare", "stack"], "the bare one has no view; its parent places the child too")
    }

    /// AN EDGE A ROOM'S CONTENT TURNS LAYS THE ROOM OUT AGAIN: the room places its content by the edges it ignores - a
    /// list, which asks no layout of its own, as a stack does - said by a patch, taken back, or on a frame, on the
    /// content or through a scope; a view deeper in, which its layout places, turns nothing.
    @MainActor
    func testAnEdgeARoomsContentTurnsLaysTheRoomOutAgain() {
        for scoped in [false, true] {
            let (tree, log) = Self.tree(viewless: [])
            func page(_ edges: SafeAreaEdges?, deep: SafeAreaEdges? = nil) -> HostPatch {
                var row = HostPatch(id: .named("row"), type: .stack)
                if let deep { row.properties[.ignoresSafeArea] = deep.memberValue }
                var rows = HostPatch(id: .named("rows"), type: .itemsView)
                if let edges { rows.properties[.ignoresSafeArea] = edges.memberValue }
                rows.children = .arranged([row])
                var scope = HostPatch(id: .named("scope"), type: .zStack)
                scope.wrapsContent = true
                scope.children = .arranged([rows])
                var page = HostPatch(id: .named("page"), type: .page)
                page.children = .arranged([scoped ? scope : rows])
                return page
            }
            tree.apply(page(nil), complete: true)
            for (edges, what) in [(SafeAreaEdges.all, "said"), (nil, "taken back")] {
                log.laidOutAgain.removeAll()
                tree.apply(page(edges), complete: true)
                XCTAssertEqual(log.laidOutAgain, ["page"], "\(what), scoped: \(scoped)")
            }
            log.laidOutAgain.removeAll()
            tree.apply(page(nil, deep: .all), complete: true)
            XCTAssertEqual(log.laidOutAgain, [], "a row is no content of the room")
            let rows = scoped ? tree.root!.children[0].children[0] : tree.root!.children[0]
            tree.present(states: [:], properties: [rows.mount: [.ignoresSafeArea]])
            XCTAssertEqual(log.laidOutAgain, ["page"], "on a frame")
        }
    }

    /// AN EDGE TURNED ON A CHAIN'S PATH LAYS ITS FIRST INSET OUT AGAIN: the room the content runs under turned, so
    /// the chain stands otherwise, whether the content or a scope on the path ignores the edge - the inset's holder
    /// places anew, and the views below it after it.
    @MainActor
    func testAnEdgeTurnedOnAChainsPathLaysItsFirstInsetOutAgain() {
        let (tree, log) = Self.tree(viewless: [])
        var scope = HostPatch(id: .named("scope"), type: .zStack)
        scope.wrapsContent = true
        scope.children = .arranged([HostPatch(id: .named("rows"), type: .stack)])
        var layer = HostPatch(id: .named("layer"), type: .zStack)
        layer.children = .arranged([HostPatch(id: .named("header"), type: .text)])
        var inset = HostPatch(id: .named("inset"), type: .safeAreaInset)
        inset.wrapsContent = true
        inset.properties[SafeAreaInsetContract.edge.token] = SafeAreaEdge.top.memberValue
        inset.children = .arranged([scope, layer])
        tree.apply(inset, complete: true)
        let scopeElement = tree.root!.children[0]
        XCTAssertTrue(tree.root!.beginsInsetChain && scopeElement.insetChainHead === tree.root)

        log.laidOutAgain.removeAll()
        tree.present(states: [:], properties: [scopeElement.children[0].mount: [.ignoresSafeArea]])
        XCTAssertEqual(log.laidOutAgain, ["inset"], "the content turned it")
        log.laidOutAgain.removeAll()
        tree.present(states: [:], properties: [scopeElement.mount: [.ignoresSafeArea]])
        XCTAssertEqual(log.laidOutAgain, ["inset"], "a scope on the path turned it")

        log.laidOutAgain.removeAll()
        var rows = HostPatch(id: .named("rows"), type: .stack)
        rows.properties[SafeAreaElementContract.ignoresSafeArea.token] = SafeAreaEdges.top.memberValue
        scope.children = .arranged([rows])
        inset.children = .arranged([scope, layer])
        tree.apply(inset, complete: true)
        XCTAssertEqual(log.laidOutAgain, ["inset"], "a patch turned it")
    }

    /// A CHILD IS THE BODY IT SAYS ITSELF, ELSE ITS LAYOUT'S FOR EVERY CHILD, else none said: what a layout reads of
    /// it carries the one that holds.
    @MainActor
    func testAChildsBodyIsItsOwnElseItsLayouts() {
        let (tree, _) = Self.tree(viewless: [])
        let (own, layouts) = (LayoutBody.followsLayout(damping: 0.6), LayoutBody.onChange())
        var saying = HostPatch(id: .named("saying"), type: .text)
        saying.properties[ViewContract.layoutBody.token] = own.memberValue
        var bodied = HostPatch(id: .named("bodied"), type: .stack)
        bodied.properties[LayoutElementContract.layoutBodies.token] = layouts.memberValue
        bodied.children = .arranged([saying, HostPatch(id: .named("silent"), type: .text)])
        var plain = HostPatch(id: .named("plain"), type: .stack)
        plain.children = .arranged([HostPatch(id: .named("left"), type: .text)])
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([bodied, plain])
        tree.apply(stack, complete: true)

        let layout = tree.root!.children[0]
        XCTAssertEqual(layout.children[0].layoutValues.body, own, "its own word")
        XCTAssertEqual(layout.children[1].layoutValues.body, layouts, "its layout's, saying none itself")
        XCTAssertNil(tree.root!.children[1].children[0].layoutValues.body, "neither says one")
        XCTAssertNil(layout.layoutValues.body, "a layout's bodies are its children's, not its own")
    }

    /// A CUSTOM LAYOUT'S VIEW IS A BODY OF THAT LAYOUT ALONE: the holder its program places gives it the holder's
    /// own room, so the view is no body a second time inside it.
    @MainActor
    func testACustomLayoutsViewIsNoBodyInItsHolder() {
        let (tree, _) = Self.tree(viewless: [])
        var view = HostPatch(id: .named("view"), type: .text)
        view.properties[ViewContract.layoutBody.token] = LayoutBody.followsLayout().memberValue
        var holder = HostPatch(id: .named("holder"), type: .grid)
        holder.children = .arranged([view])
        var layout = HostPatch(id: .named("layout"), type: .layout)
        layout.children = .arranged([holder])
        tree.apply(layout, complete: true)

        XCTAssertNil(tree.root!.children[0].children[0].layoutValues.body)
    }

    /// A child's place `x` across, as a layout program answers one.
    private static func place(x: Double) -> HostPlacement {
        HostPlacement(
            bounds: Rect(x: x, y: 0, width: 10, height: 10), translationX: 0, translationY: 0, rotation: 0, scaleX: 1,
            scaleY: 1, opacity: 1, zIndex: 0, shade: 0)
    }

    /// A LAYOUT'S RUN MOVED PLACES ITS CHILDREN, AND ARRANGES NOTHING AGAIN: the run is put by the element's own
    /// presentation; another of its values moved arranges its children as ever.
    @MainActor
    func testALayoutsRunMovedArrangesNothingAgain() {
        let (tree, log) = Self.tree(viewless: [])
        var layout = HostPatch(id: .named("layout"), type: .zStack)
        let held = HeldPlaces([HostPlacement](repeating: Self.place(x: 0), count: 2))
        layout.layout = .replace(HostLayoutProgram(slot: 900, revision: 1, layOut: { _, _ in }, placed: { held.places }))
        layout.children = .arranged([HostPatch(id: .named("a"), type: .text), HostPatch(id: .named("b"), type: .text)])
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([layout])
        tree.apply(stack, complete: true)
        let layoutMount = tree.root!.children[0].mount

        log.arranged.removeAll()
        held.places = [Self.place(x: 10), Self.place(x: 20)]
        XCTAssertEqual(tree.mount(ofLayout: 900), layoutMount, "the program put its children somewhere new")
        XCTAssertNil(tree.mount(ofLayout: 900), "and nowhere new since")
        tree.present(states: [:], properties: [layoutMount: [.area]])
        XCTAssertEqual(log.arranged, [], "the run placed the children")

        tree.present(states: [:], properties: [layoutMount: [.padding]])
        XCTAssertEqual(log.arranged, ["layout"], "a padding moved arranges them")
    }

    /// A LAYOUT'S RUN TURNS WITH ITS DIRECTION: the language's direction turning presents the run again, standing
    /// the other way where the layout mirrors right to left, and as written where it does not.
    @MainActor
    func testALayoutsRunTurnsWithItsDirection() {
        let (tree, log) = Self.tree(viewless: [])
        let locale = StandardEnvironment.locale
        defer { locale.writingDirection = .leftToRight }
        func layout(_ name: String, mirrors: Bool) -> HostPatch {
            var layout = HostPatch(id: .named(name), type: .layout)
            layout.layout = .replace(HostLayoutProgram(
                slot: name == "mirrored" ? 901 : 902, revision: 1, layOut: { _, _ in }, placed: { [] }))
            if mirrors { layout.properties[.mirrorsRightToLeft] = .bool(true) }
            layout.children = .arranged([HostPatch(id: .named("\(name).a"), type: .text)])
            return layout
        }
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([layout("mirrored", mirrors: true), layout("written", mirrors: false)])
        tree.apply(stack, complete: true)
        let (mirrored, written) = (tree.root!.children[0], tree.root!.children[1])
        XCTAssertEqual([mirrored.placementDirection, written.placementDirection], [.leftToRight, .leftToRight])
        log.presented.removeAll()

        locale.writingDirection = .rightToLeft
        tree.followTheLanguagesDirection()

        XCTAssertEqual(log.presented["mirrored"], [.area], "its run presented again")
        XCTAssertEqual([mirrored.placementDirection, written.placementDirection], [.rightToLeft, .leftToRight])
    }

    /// A PATCH SAYING ONLY A NEW INTERACTION REACHES THE NATIVE CONTROL: the hand's program is the native half's to
    /// take - a recognizer installed or removed - so the element is applied, as for any other change.
    @MainActor
    func testAnInteractionAloneIsAppliedToTheNativeControl() throws {
        let (tree, log) = Self.tree(viewless: [])
        tree.apply(Self.stack("stack", ["a"]), complete: true)
        log.interactions.removeAll()
        let program = try XCTUnwrap(Differ().reconcile(nil, with: Rectangle().interaction(.drag(.all)).node).patch.interaction)

        for update in [program, .clear] {
            var dragged = HostPatch(id: .named("a"), type: .text)
            dragged.interaction = update
            var stack = HostPatch(id: .named("stack"), type: .stack)
            stack.children = .changed([dragged])
            tree.apply(stack, complete: false)
        }

        XCTAssertEqual(log.interactions["a"], [true, false], "the native control told the program, then its removal")
    }

    /// A CHILD A NEW ARRANGEMENT KEEPS AS IT WAS IS NOT PRESENTED AGAIN: a list's next rows name the rows it keeps for
    /// their order alone; the new one and the list are.
    @MainActor
    func testAChildANewArrangementKeepsAsItWasIsNotPresentedAgain() {
        let (tree, log) = Self.tree(viewless: [])
        tree.apply(Self.stack("stack", ["a", "b"]), complete: true)
        log.applied.removeAll()
        log.arranged.removeAll()

        tree.apply(Self.stack("stack", ["b", "a", "c"]), complete: false)

        XCTAssertEqual(log.applied, ["c", "stack"])
    }

    /// AN ELEMENT MADE STARTS NO ANIMATION IT DOES NOT ASK FOR: nothing of a new element runs to be cut short, so a
    /// row of a list mounted holds no frame clock for each of its values.
    @MainActor
    func testAnElementMadeStartsNoAnimationItDoesNotAskFor() {
        let (tree, _) = Self.tree(viewless: [])
        var asked = 0
        tree.onAnimation = { asked += 1 }
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties = [.text: .string("7"), VisualElementContract.width.token: .number(90), .opacity: .number(0.5)]
        var row = HostPatch(id: .named("row"), type: .stack)
        row.properties = [StackElementContract.spacing.token: .number(12)]
        row.children = .arranged([label])

        tree.apply(row, complete: true)

        XCTAssertEqual(asked, 0, "no value of a new row is animated")
    }

    func testAStacksLineSpacingReadsTheShownSpacingWhenItsOverrideClears() throws {
        let (tree, _) = Self.tree()
        let spacing = StackElementContract.spacing.token
        let line = StackElementContract.lineSpacing.token
        var patch = HostPatch(id: .named("stack"), type: .stack)
        patch.properties = [spacing: .number(8)]
        tree.apply(patch, complete: true)
        let stack = try XCTUnwrap(tree.root)
        XCTAssertEqual(stack.shownValue(line), .number(8))

        patch.properties = [line: .number(0)]
        tree.apply(patch, complete: false)
        XCTAssertEqual(stack.shownValue(line), .number(0))
        patch.properties = [spacing: .number(16)]
        tree.apply(patch, complete: false)
        XCTAssertEqual(stack.shownValue(line), .number(0))
        patch.properties = [:]
        patch.clearedProperties = [line]
        tree.apply(patch, complete: false)
        XCTAssertEqual(stack.shownValue(line), .number(16))
    }

    /// WHAT IS DRAWN OVER AN ELEMENT MOVED ARRANGES NOTHING AGAIN: its opacity - a row fading in - its drawing and its
    /// transform are read by nothing it holds.
    @MainActor
    func testWhatIsDrawnOverAnElementMovedArrangesNothingAgain() {
        let (tree, log) = Self.tree(viewless: [])
        var row = HostPatch(id: .named("row"), type: .stack)
        row.children = .arranged([HostPatch(id: .named("a"), type: .text), HostPatch(id: .named("b"), type: .text)])
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([row])
        tree.apply(stack, complete: true)
        let (rowMount, textMount) = (tree.root!.children[0].mount, tree.root!.children[0].children[0].mount)

        log.arranged.removeAll()
        tree.present(states: [:], properties: [rowMount: [.opacity, .rotation, .drawing], textMount: [.opacity]])
        XCTAssertEqual(log.arranged, [], "drawn over them alone")
    }

    /// A row says what it holds in reading order: each element's words apart by commas, a text's runs whole, a label
    /// of its own standing for all it holds, and nothing of what is hidden.
    @MainActor
    func testARowSaysWhatItHoldsInReadingOrder() throws {
        func label(_ id: String, _ words: String) -> HostPatch {
            var patch = HostPatch(id: .named(id), type: .text)
            patch.properties = [.text: .string(words)]
            return patch
        }
        var hidden = label("hidden", "gone")
        hidden.properties[.isVisible] = .bool(false)
        var first = HostPatch(id: .named("first"), type: .textSpan)
        first.properties = [.text: .string("Big ")]
        var second = HostPatch(id: .named("second"), type: .textSpan)
        second.properties = [.text: .string("news")]
        var spans = HostPatch(id: .named("spans"), type: .textSpans)
        spans.children = .arranged([first, second])
        var runs = label("runs", "")
        runs.children = .arranged([spans])
        var row = HostPatch(id: .named("row"), type: .stack)
        row.children = .arranged([label("number", "5"), hidden, label("square", "25"), runs])
        let (tree, _) = Self.tree(viewless: [])
        tree.apply(row, complete: true)
        let element = try XCTUnwrap(tree.root)

        XCTAssertEqual(element.spokenWords, "5, 25, Big news")

        var named = HostPatch(id: .named("row"), type: .stack)
        named.properties = [.accessibilityLabel: .string("Row five")]
        tree.apply(named, complete: false)
        XCTAssertEqual(element.spokenWords, "Row five", "its own label stands for all it holds")
    }

    /// An element hidden from assistive technology says nothing of its own - not its label, not its words - while
    /// what it holds still speaks; one hidden with all it holds says nothing at all.
    @MainActor
    func testAHiddenElementSaysNothingOfItsOwnWhileWhatItHoldsSpeaks() throws {
        var child = HostPatch(id: .named("child"), type: .text)
        child.properties = [.text: .string("Shown")]
        var row = HostPatch(id: .named("row"), type: .stack)
        row.properties = [
            .accessibilityLabel: .string("Private"), .text: .string("Own"), .accessibilityPresence: AccessibilityPresence.hidden.memberValue,
        ]
        row.children = .arranged([child])
        let (tree, _) = Self.tree(viewless: [])
        tree.apply(row, complete: true)
        let element = try XCTUnwrap(tree.root)

        XCTAssertEqual(element.spokenWords, "Shown", "neither the label nor the words of the hidden element")

        var whole = HostPatch(id: .named("row"), type: .stack)
        whole.properties = [.accessibilityPresence: AccessibilityPresence.hiddenWithContents.memberValue]
        tree.apply(whole, complete: false)
        XCTAssertEqual(element.spokenWords, "", "hidden with all it holds")
    }

    /// Four sides are read once for every host: leading, top, trailing, bottom, as the tree gives them; nothing all
    /// round where it gives none, or fewer than four.
    @MainActor
    func testFourSidesAreReadAsTheTreeGivesThem() throws {
        let (tree, _) = Self.tree(viewless: [])
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.properties = [.padding: .numbers([1, 2, 3, 4]), .margin: .numbers([5, 6])]
        tree.apply(stack, complete: true)
        let element = try XCTUnwrap(tree.root)

        XCTAssertEqual(element.insets(.padding), Insets(start: 1, top: 2, end: 3, bottom: 4))
        XCTAssertEqual(element.insets(.margin), Insets(0), "fewer than four")
        XCTAssertEqual(element.insets(PropertyKey("sides")), Insets(0), "none given")
    }

    /// What a frame asks is the host layer's, the same on every host: a color moved presents the element alone, a
    /// width moved arranges its parent too, and a bar's color moved composes the window's chrome again.
    @MainActor
    func testWhatAFrameAsksFollowsWhatMoved() {
        let (tree, log) = Self.tree(viewless: [])
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties = [VisualElementContract.width.token: .number(10)]
        let bars = HostPatch(id: .named("bars"), type: .navigationStack)
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([label, bars])
        tree.apply(stack, complete: true)
        let (labelMount, barsMount) = (tree.root!.children[0].mount, tree.root!.children[1].mount)

        log.arranged.removeAll()
        let color = tree.present(states: [:], properties: [labelMount: [.textColor]])
        XCTAssertEqual(log.arranged, ["label"], "a color moves the label alone")
        XCTAssertFalse(color.windowChrome)

        log.arranged.removeAll()
        tree.present(states: [:], properties: [labelMount: [VisualElementContract.width.token]])
        XCTAssertEqual(log.arranged, ["label", "stack"], "a width moves the label's place too")

        let bar = tree.present(states: [:], properties: [barsMount: [.barBackground]])
        XCTAssertTrue(bar.windowChrome, "a bar's color is the window's chrome")
    }

    /// What of a page the chrome shows - its title, its way back, its bar, the back button's words - moved from a
    /// state composes the window's chrome again, on every host; another of its values does not.
    @MainActor
    func testAPagesWordsOnItsBarMovedComposeTheChrome() {
        let (tree, _) = Self.tree(viewless: [])
        var page = HostPatch(id: .named("page"), type: .page)
        page.properties = [PageElementContract.title.token: .string("Notes")]
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([page])
        tree.apply(stack, complete: true)
        let pageMount = tree.root!.children[0].mount

        for value in WindowChrome.pageValues.sorted() {
            XCTAssertTrue(tree.present(states: [:], properties: [pageMount: [value]]).windowChrome, "\(value)")
        }
        XCTAssertFalse(tree.present(states: [:], properties: [pageMount: [.opacity]]).windowChrome, "its opacity")
    }

    /// A grid's and a ZStack's children stand in the order they are drawn: by `zIndex`, ties in the order
    /// written. A sparse change restacks them; a stack's children never overlap and keep the order written.
    @MainActor
    func testALayeredLayoutsChildrenStandInTheOrderTheyAreDrawn() {
        func layered(_ type: NodeType, _ children: [HostPatch]) -> HostPatch {
            var layout = HostPatch(id: .named("layout"), type: type)
            layout.children = .arranged(children)
            return layout
        }
        let children = [("a", 0.0), ("b", 2), ("c", 1), ("d", 0)].map(Self.layer)

        for type in [NodeType.grid, .zStack] {
            let (tree, _) = Self.tree()
            tree.apply(layered(type, children), complete: true)
            XCTAssertEqual(Self.names(tree.root?.children), ["a", "d", "c", "b"], "\(type): ties in the order written")

            var sparse = HostPatch(id: .named("layout"), type: type)
            sparse.children = .changed([Self.layer("b", -1)])
            tree.apply(sparse, complete: false)
            XCTAssertEqual(Self.names(tree.root?.children), ["b", "a", "d", "c"], "\(type)")
        }

        let (tree, _) = Self.tree()
        tree.apply(layered(.stack, children), complete: true)
        XCTAssertEqual(Self.names(tree.root?.children), ["a", "b", "c", "d"], "a stack keeps the order written")
    }

    /// A spacer grows along its stack into the room the others leave; a surface takes only what it is offered, as a
    /// layout holding nothing does.
    @MainActor
    func testASpacerGrowsAlongItsStackAndASurfaceDoesNot() {
        let (tree, _) = Self.tree()
        var column = HostPatch(id: .named("column"), type: .stack)
        column.children = .arranged([
            HostPatch(id: .named("surface"), type: .surface),
            HostPatch(id: .named("spacer"), type: .spacer),
            HostPatch(id: .named("layers"), type: .zStack),
        ])
        tree.apply(column, complete: true)

        XCTAssertEqual(tree.root?.children.map(\.layoutValues.grows), [false, true, false])
    }

    /// The area a child names reaches its ZStack's arithmetic as it was written, and a child naming none
    /// has none.
    @MainActor
    func testAChildsAreaReachesItsLayout() {
        let (tree, _) = Self.tree()
        var half = HostPatch(id: .named("half"), type: .text)
        half.properties[.area] = Area.proportional(Rect(x: 0.5, y: 0, width: 0.5, height: 1)).memberValue
        var layers = HostPatch(id: .named("layers"), type: .zStack)
        layers.children = .arranged([half, HostPatch(id: .named("whole"), type: .text)])
        tree.apply(layers, complete: true)

        XCTAssertEqual(tree.root?.children.first?.layoutValues.area, .proportional(Rect(x: 0.5, y: 0, width: 0.5, height: 1)))
        XCTAssertNil(tree.root?.children.last?.layoutValues.area)
    }

    /// A FRAME VISITS WHAT IT TOUCHES, however large the tree: a state bound to one element of a hundred presents
    /// that one, and the rest are not walked.
    @MainActor
    func testAFrameVisitsOnlyWhatItTouches() {
        let (tree, log) = Self.tree()
        var card = HostPatch(id: .named("card"), type: .text)
        card.driven = .replace([.opacity: HostStateAttachment(state: 800, direction: .out, door: .plain, laneKind: .number)])
        var others = HostPatch(id: .named("others"), type: .stack)
        others.children = .arranged((0..<100).map { HostPatch(id: .named("other \($0)"), type: .text) })
        var page = HostPatch(id: .named("page"), type: .stack)
        page.children = .arranged([card, others])
        tree.apply(page, complete: true)
        log.arranged.removeAll()
        let visits = tree.frameVisits

        tree.present(states: [800: .lanes([0.5])], properties: [:])

        XCTAssertEqual(tree.frameVisits - visits, 1, "the card alone")
        XCTAssertEqual(log.arranged, [], "its opacity arranges nothing")
    }

    /// A bound `zIndex` restacks its grid in the frame that moved it, and arranges it once; a frame that
    /// moves nothing leaves the order and the grid alone.
    @MainActor
    func testABoundZIndexRestacksItsLayoutInAFrame() {
        let (tree, log) = Self.tree()
        var raised = HostPatch(id: .named("raised"), type: .text)
        raised.driven = .replace([.zIndex: HostStateAttachment(state: 700, direction: .out, door: .plain, laneKind: .number)])
        var grid = HostPatch(id: .named("grid"), type: .grid)
        grid.children = .arranged([raised, Self.layer("still", 1)])
        tree.apply(grid, complete: true)
        log.arranged.removeAll()

        tree.present(states: [700: .lanes([5])], properties: [:])
        XCTAssertEqual(Self.names(tree.root?.children), ["still", "raised"])
        XCTAssertEqual(log.arranged, ["raised", "grid"])

        log.arranged.removeAll()
        tree.present(states: [700: .lanes([5])], properties: [:])
        XCTAssertEqual(log.arranged, ["raised"], "the order did not move")
    }

    /// A BOUND MEMBER CHOOSING A CHILD'S PLACE CARRIES IT THERE: an alignment or a cell a state moved at once is
    /// something different the layout holds, as a patch's would be - it arranges under its motion - while a bound
    /// size moves on its own lane and its layout follows it frame by frame.
    @MainActor
    func testABoundPlaceCarriesItsChildUnderItsLayoutsMotion() {
        let (tree, log) = Self.tree(viewless: ["bare"])
        var aligned = HostPatch(id: .named("aligned"), type: .text)
        aligned.driven = .replace([
            .horizontalAlignment: HostStateAttachment(state: 710, direction: .out, door: .plain, laneKind: .choice),
            VisualElementContract.width.token: HostStateAttachment(
                state: 711, direction: .out, door: .animated, laneKind: .number),
        ])
        var bare = HostPatch(id: .named("bare"), type: .zStack)
        bare.children = .arranged([aligned])
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([bare])
        tree.apply(stack, complete: true)
        log.arrange()

        tree.present(states: [711: .lanes([120])], properties: [:])
        XCTAssertEqual(log.traveling, [], "a size on its way: its layout follows it")

        tree.present(states: [710: .lanes([2])], properties: [:])
        XCTAssertEqual(log.traveling, ["stack"], "the layout drawing it, past the one with no view")
        XCTAssertEqual(log.arranged.last, "stack")
    }

    /// A SIZE MOVING BY ITSELF CARRIES EVERY LAYOUT AROUND IT along its side, up to one that states that side itself: what
    /// stands beside it there goes with it, whether or not something reads the size and says a patch.
    @MainActor
    func testASizeMovingByItselfCarriesTheLayoutsAroundIt() throws {
        let (tree, log) = Self.tree(viewless: ["bare"])
        var panel = HostPatch(id: .named("panel"), type: .text)
        panel.driven = .replace([
            VisualElementContract.width.token: HostStateAttachment(
                state: 720, direction: .out, door: .plain, laneKind: .number),
            VisualElementContract.height.token: HostStateAttachment(
                state: 721, direction: .out, door: .plain, laneKind: .number),
            .opacity: HostStateAttachment(state: 722, direction: .out, door: .animated, laneKind: .number),
        ])
        var held: HostPatch = panel
        for name in ["bare", "inner", "stated", "outer"] {
            var around = HostPatch(id: .named(name), type: .zStack)
            around.children = .arranged([held])
            if name == "stated" { around.properties = [VisualElementContract.width.token: .number(300)] }
            held = around
        }
        tree.apply(held, complete: true)
        let mount = try XCTUnwrap(tree.root?.first(id: .named("panel"))?.mount)
        let view = PlacedPanel()
        tree.travelingLayouts.place(
            view, mount: mount, at: Rect(x: 0, y: 0, width: 100, height: 30), stated: [.width, .height], words: .none,
            natural: { _ in .zero }, enter: nil, in: ArrangementMotion(), room: nil)
        func carried() -> [String: Size] {
            defer { log.arrange() }
            return log.places.mapValues(\.carried).filter { $0.value != .zero }
        }
        log.arrange()

        let (across, down) = (Size(width: 20, height: 0), Size(width: 0, height: 10))
        tree.present(states: [720: .lanes([120])], properties: [:])
        XCTAssertEqual(carried(), ["bare": across, "inner": across, "stated": across], "a width, up to the one stating its own")
        tree.present(states: [721: .lanes([40])], properties: [:])
        XCTAssertEqual(carried(), ["bare": down, "inner": down, "stated": down, "outer": down], "a height, to the top")
        tree.present(states: [722: .lanes([0.5])], properties: [:])
        XCTAssertEqual(carried(), [:], "what moves no place carries none")

        // Presented twice before a pass, each side stands as far as it is now from where it was placed.
        tree.present(states: [720: .lanes([120])], properties: [:])
        tree.present(states: [721: .lanes([40])], properties: [:])
        let both = Size(width: 20, height: 10)
        XCTAssertEqual(carried(), ["bare": both, "inner": both, "stated": both, "outer": down], "both sides")
        tree.present(states: [720: .lanes([120])], properties: [:])
        tree.present(states: [720: .lanes([100])], properties: [:])
        XCTAssertEqual(carried(), [:], "a size that came back carries nothing")

        // A size its most holds moves nothing further than it stands.
        var held100 = HostPatch(id: .named("panel"), type: .text)
        held100.properties = [VisualElementContract.maximumWidth.token: .number(100)]
        var path = held100
        for name in ["bare", "inner", "stated", "outer"] {
            var around = HostPatch(id: .named(name), type: .zStack)
            around.children = .arranged([path])
            path = around
        }
        tree.apply(path, complete: false)
        tree.present(states: [720: .lanes([500])], properties: [:])
        XCTAssertEqual(carried(), [:], "held by its most")
    }

    /// Each element's `created` handler is taken once, in tree order; a window raises its own.
    @MainActor
    func testCreatedHandlersAreTakenOnceInTreeOrder() {
        let (tree, _) = Self.tree()
        var first = HostPatch(id: .named("first"), type: .text)
        first.events = .replace([.created: 11])
        var window = HostPatch(id: .named("window"), type: .window)
        window.events = .replace([.created: 12])
        var second = HostPatch(id: .named("second"), type: .text)
        second.events = .replace([.created: 13])
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([first, window, second])
        tree.apply(stack, complete: true)

        XCTAssertEqual(tree.root?.takeCreatedHandlers(), [11, 13])
        XCTAssertEqual(tree.root?.takeCreatedHandlers(), [])
    }

    /// Every word assistive technology meets of an element is realized on every element: a host meeting assistive
    /// technology and taking a reader's actions says them all, so no case of one is left unrun.
    func testEveryWordForAssistiveTechnologyIsRealized() {
        let registry = Registry<AnyObject>()
        registry.everyElementMeetsAssistiveTechnology()
        registry.everyElementTakesAccessibilityActions()
        let unrealized = Set(MountedElement.accessibilityProperties.map(\.memberName))
            .subtracting(registry.sharedNames)
        XCTAssertEqual(unrealized, [])
    }

    /// What assistive technology meets of an element is its words and its presence: left out with its children
    /// before hidden, hidden before met, and nothing said where the element says nothing.
    @MainActor
    func testASplitDividerIsNamedAndAdjustableAtItsFirstMount() throws {
        let (tree, log) = Self.tree()
        let locale = StandardEnvironment.locale
        let was = locale.languages
        defer { locale.languages = was }
        locale.languages = [LanguageTag("en")]
        tree.followTheLanguagesDirection()
        var divider = HostPatch(id: .named("grip"), type: .splitDivider)
        divider.properties[.after] = ElementID.named("panel").memberValue
        tree.apply(divider, complete: true)
        let grip = try XCTUnwrap(tree.root)
        XCTAssertTrue(grip.changesAccessibility([.after]))
        XCTAssertEqual(grip.accessibilityDescription.label, CoreLink().controlWords.divider)
        XCTAssertEqual(grip.accessibilityDescription.role, .adjustable)
        XCTAssertEqual(grip.accessibilityDescription.presence, .element)
        log.applied.removeAll()
        locale.languages = [LanguageTag("pl")]
        tree.followTheLanguagesDirection()
        XCTAssertEqual(grip.accessibilityDescription.label, "Podział paneli")
        XCTAssertEqual(log.applied, ["grip"], "the same native divider receives the new name")
    }

    /// AN ELEMENT HOLDS THE ELEMENTS SHOWN IN IT, NOT ITS SLOTS: a button's menu and its context menu are no element
    /// standing in it, so a button holding them holds none a screen reader meets apart - left out alone, it leaves out
    /// all a toolkit draws of it; a stack holding words holds them.
    @MainActor
    func testAnElementHoldsTheElementsShownInItNotItsSlots() throws {
        let (tree, _) = Self.tree()
        var button = HostPatch(id: .named("button"), type: .button)
        button.children = .arranged([
            HostPatch(id: .named("menu"), type: .buttonMenu), HostPatch(id: .named("context"), type: .contextMenu),
        ])
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([HostPatch(id: .named("words"), type: .text)])
        // A toolbar standing in content shows its groups in itself - a page's slots though they are elsewhere.
        var toolbar = HostPatch(id: .named("toolbar"), type: .toolbar)
        toolbar.children = .arranged([HostPatch(id: .named("group"), type: .toolbarGroup)])
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged([button, stack, toolbar, HostPatch(id: .named("empty"), type: .toolbar)])
        tree.apply(root, complete: true)
        let held = try XCTUnwrap(tree.root).children

        XCTAssertFalse(held[0].holdsShownElements, "a button holding its menus")
        XCTAssertTrue(held[1].holdsShownElements, "a stack holding words")
        XCTAssertFalse(held[1].children[0].holdsShownElements, "words")
        XCTAssertTrue(held[2].holdsShownElements, "a toolbar holding its groups: a reader meets its items apart")
        XCTAssertFalse(held[3].holdsShownElements, "a toolbar holding none")
    }

    func testAnElementsAccessibilityDescriptionIsItsOwn() {
        let (tree, _) = Self.tree()
        func label(_ id: String, _ properties: [PropertyKey: MemberValue]) -> HostPatch {
            var label = HostPatch(id: .named(id), type: .text)
            label.properties = properties
            return label
        }
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged([
            label("said", [
                .accessibilityIdentifier: .string("greeting"), .accessibilityLabel: .string("Hello"),
                .accessibilityHint: .string("Says hello"), .accessibilityHeading: .enumeration(2),
                .accessibilityPresence: AccessibilityPresence.element.memberValue,
            ]),
            label("rated", [
                .accessibilityLabel: .string("Rating"), .accessibilityRole: .enumeration(3),
                .accessibilityValue: .string("3 of 5"),
            ]),
            label("kind", [.accessibilityRole: .enumeration(1)]),
            label("both", [.accessibilityPresence: AccessibilityPresence.hiddenWithContents.memberValue]),
            label("hidden", [.accessibilityPresence: AccessibilityPresence.hidden.memberValue]),
            label("silent", [:]),
        ])
        tree.apply(root, complete: true)
        func description(_ id: String) -> AccessibilityDescription? {
            tree.root?.first(id: .named(id))?.accessibilityDescription
        }

        XCTAssertEqual(description("said"), AccessibilityDescription(
            identifier: "greeting", label: "Hello", hint: "Says hello", headingLevel: 2, presence: .element))
        XCTAssertEqual(description("rated"), AccessibilityDescription(
            identifier: nil, label: "Rating", hint: nil, role: .adjustable, value: "3 of 5", headingLevel: 0,
            presence: .element))
        XCTAssertEqual(description("kind")?.presence, .element, "a kind of its own said is words of its own")
        XCTAssertEqual(description("both")?.presence, .hiddenWithContents)
        XCTAssertEqual(description("hidden")?.presence, .hidden)
        XCTAssertEqual(description("silent"), AccessibilityDescription(
            identifier: nil, label: nil, hint: nil, headingLevel: 0, presence: nil))
    }

    /// An element saying nothing of its presence is met where it says words of its own - a label standing for all it
    /// holds, a hint, a heading - or answers a tap, on every host alike; else it stands as its view does of itself.
    @MainActor
    func testAnElementWithWordsOfItsOwnIsMet() {
        let (tree, _) = Self.tree()
        func stack(_ id: String, _ properties: [PropertyKey: MemberValue], tapped: Bool = false) -> HostPatch {
            var stack = HostPatch(id: .named(id), type: .stack)
            stack.properties = properties
            if tapped { stack.events = .replace([.tapped: 7]) }
            stack.children = .arranged([HostPatch(id: .named(id + ".text"), type: .text)])
            return stack
        }
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged([
            stack("labeled", [.accessibilityLabel: .string("Card")]),
            stack("hinted", [.accessibilityHint: .string("Opens it")]),
            stack("heading", [.accessibilityHeading: .enumeration(1)]),
            stack("tapped", [:], tapped: true),
            stack("labeled but hidden", [.accessibilityLabel: .string("Card"), .accessibilityPresence: AccessibilityPresence.hidden.memberValue]),
            stack("plain", [:]),
        ])
        tree.apply(root, complete: true)
        func presence(_ id: String) -> AccessibilityPresence? {
            tree.root?.first(id: .named(id))?.accessibilityDescription.presence
        }

        XCTAssertEqual(
            ["labeled", "hinted", "heading", "tapped"].map(presence), [.element, .element, .element, .element], "each met")
        XCTAssertEqual(presence("labeled but hidden"), .hidden, "as the author says")
        XCTAssertNil(presence("plain"), "as its view stands of itself")
    }

    /// A button whose words stand out of sight beside its picture is named by them, unless the author names it; its
    /// words, its picture and whether they show put its words for assistive technology on its view again.
    @MainActor
    func testWordsOutOfSightNameTheButton() throws {
        let (tree, _) = Self.tree()
        func button(_ id: String, _ properties: [PropertyKey: MemberValue]) -> HostPatch {
            var button = HostPatch(id: .named(id), type: .button)
            button.properties = properties
            return button
        }
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged([
            button("alone", [.text: .string("Delete"), .icon: .string("trash.png"), .shows: TextAndIconShown.iconOnly.memberValue]),
            button("named", [
                .text: .string("Delete"), .icon: .string("trash.png"), .shows: TextAndIconShown.iconOnly.memberValue,
                .accessibilityLabel: .string("Bin"),
            ]),
            button("beside", [.text: .string("Delete"), .icon: .string("trash.png")]),
            button("bare", [.text: .string("Delete"), .shows: TextAndIconShown.iconOnly.memberValue]),
        ])
        tree.apply(root, complete: true)
        func element(_ id: String) throws -> MountedElement { try XCTUnwrap(tree.root?.first(id: .named(id))) }

        XCTAssertEqual(try element("alone").accessibilityDescription.label, "Delete")
        XCTAssertEqual(try element("named").accessibilityDescription.label, "Bin", "the author's words first")
        XCTAssertNil(try element("beside").accessibilityDescription.label, "words in sight name it themselves")
        XCTAssertNil(try element("bare").accessibilityDescription.label, "with no picture its words show")
        XCTAssertTrue(try element("alone").changesAccessibility([.text]))
        XCTAssertTrue(try element("beside").changesAccessibility([.shows]))
        XCTAssertFalse(try element("beside").changesAccessibility([.text]), "words in sight change nothing of it")
    }

    /// A toggle among views whose words stand out of sight is named by them - its control stands where a picture
    /// would - unless the author names it; one showing its words is named by them where they stand.
    @MainActor
    func testWordsOutOfSightNameTheToggle() throws {
        let (tree, _) = Self.tree()
        func toggle(_ id: String, _ properties: [PropertyKey: MemberValue]) -> HostPatch {
            var toggle = HostPatch(id: .named(id), type: .toggle)
            toggle.properties = properties
            return toggle
        }
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged([
            toggle("alone", [.text: .string("Wi-Fi"), .shows: TextAndIconShown.iconOnly.memberValue]),
            toggle("named", [
                .text: .string("Wi-Fi"), .shows: TextAndIconShown.iconOnly.memberValue, .accessibilityLabel: .string("Net"),
            ]),
            toggle("beside", [.text: .string("Wi-Fi"), .shows: TextAndIconShown.textOnly.memberValue]),
        ])
        tree.apply(root, complete: true)
        func element(_ id: String) throws -> MountedElement { try XCTUnwrap(tree.root?.first(id: .named(id))) }

        XCTAssertEqual(try element("alone").accessibilityDescription.label, "Wi-Fi")
        XCTAssertEqual(try element("named").accessibilityDescription.label, "Net", "the author's words first")
        XCTAssertNil(try element("beside").accessibilityDescription.label, "words in sight name it themselves")
        XCTAssertTrue(try element("alone").changesAccessibility([.text]))
    }

    /// Whether a view is an element to assistive technology: as its presence says, else as the view stood of itself
    /// before any word reached it - never as the last word left it.
    func testAViewIsAnElementAsItsPresenceSaysElseAsItStoodOfItself() {
        func description(_ presence: AccessibilityPresence?) -> AccessibilityDescription {
            AccessibilityDescription(identifier: nil, label: nil, hint: nil, headingLevel: 0, presence: presence)
        }
        XCTAssertTrue(description(.element).isElement(standing: false))
        XCTAssertFalse(description(.hidden).isElement(standing: true))
        XCTAssertFalse(description(.hiddenWithContents).isElement(standing: true))
        XCTAssertTrue(description(nil).isElement(standing: true))
        XCTAssertFalse(description(nil).isElement(standing: false))
    }

    /// An element is drawn moved, turned and scaled as it says: `scale` on top of each axis's own, about its middle
    /// where it names no pivot.
    @MainActor
    func testAnElementIsDrawnOverItsPlaceAsItSays() {
        let (tree, _) = Self.tree()
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties = [.scale: .number(2), .scaleX: .number(1.5), .translationY: .number(8), .rotation: .number(30)]
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged([label, HostPatch(id: .named("plain"), type: .text)])
        tree.apply(root, complete: true)

        let drawn = tree.root?.first(id: .named("label"))?.drawingTransform
        XCTAssertEqual(drawn?.scaleX, 3)
        XCTAssertEqual(drawn?.scaleY, 2)
        XCTAssertEqual(drawn?.translationY, 8)
        XCTAssertEqual(drawn?.rotation, 30)
        XCTAssertEqual(drawn?.pivotX, 0.5)
        XCTAssertEqual(tree.root?.first(id: .named("plain"))?.drawingTransform, .identity)
    }

    /// A text's spans are runs of its words, each in its own case else the label's, with its own look; a label
    /// with no spans has no runs.
    @MainActor
    func testATextsSpansAreRunsOfItsWords() {
        let (tree, _) = Self.tree()
        func span(_ id: String, _ properties: [PropertyKey: MemberValue]) -> HostPatch {
            var span = HostPatch(id: .named(id), type: .textSpan)
            span.properties = properties
            return span
        }
        var spans = HostPatch(id: .named("spans"), type: .textSpans)
        spans.children = .arranged([
            span("one", [
                .text: .string("Big "), .fontSize: .number(20), .fontFamily: .name("Menlo"), .lineHeight: .number(1.5),
            ]),
            span("two", [.text: .string("Small"), .textCase: .enumeration(TextCase.lowercase.rawValue)]),
        ])
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties = [.textCase: .enumeration(TextCase.uppercase.rawValue)]
        label.children = .arranged([spans])
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged([label, HostPatch(id: .named("plain"), type: .text)])
        tree.apply(root, complete: true)

        let runs = tree.root?.first(id: .named("label"))?.textRuns
        XCTAssertEqual(runs?.map(\.text), ["BIG ", "small"], "each in its own case, else the label's")
        XCTAssertEqual(runs?.first?.look.size, 20)
        XCTAssertEqual(runs?.first?.look.family, "Menlo", "a span's own family")
        XCTAssertEqual(runs?.first?.look.lineHeight, 1.5, "a span's own line height")
        XCTAssertNil(tree.root?.first(id: .named("plain"))?.textRuns)
    }

    /// An element's own look is read from its own values: its font, its color, its letters' spacing, its lines'
    /// height and its decorations.
    @MainActor
    func testAnElementsLookIsItsOwnValues() {
        let (tree, _) = Self.tree()
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties = [
            .fontSize: .number(15), .fontFamily: .name("Menlo"), .letterSpacing: .number(2),
            .lineHeight: .number(1.2), .textDecorations: .enumeration(TextDecorations.underline.rawValue),
            .isFontAutoScalingEnabled: .bool(false),
        ]
        tree.apply(label, complete: true)

        let look = tree.root?.textLook
        XCTAssertEqual(look?.size, 15)
        XCTAssertEqual(look?.family, "Menlo")
        XCTAssertEqual(look?.letterSpacing, 2)
        XCTAssertEqual(look?.lineHeight, 1.2)
        XCTAssertEqual(look?.decorations, .underline)
        XCTAssertEqual(look?.scales, false)
        XCTAssertEqual(tree.root?.textRuns, nil)
    }

    /// A run's look stands over its label's: where the run says nothing, the label's says it.
    func testARunsLookStandsOverItsTexts() {
        var run = TextLook()
        run.size = 20
        var label = TextLook()
        label.size = 12
        label.family = "Serif"
        label.letterSpacing = 1

        let drawn = run.over(label)
        XCTAssertEqual(drawn.size, 20)
        XCTAssertEqual(drawn.family, "Serif")
        XCTAssertEqual(drawn.letterSpacing, 1)
    }

    /// A direction is inherited: a view left at `.inherited` takes its parent's, one that states its own
    /// keeps it under any parent, and the root takes the language's, as the host reported the locale.
    @MainActor
    func testALayoutDirectionIsInheritedFromTheParentAndAtTheRootFromTheLocale() {
        defer { StandardEnvironment.locale.writingDirection = .leftToRight }
        let (tree, _) = Self.tree()
        var outer = Self.stack("outer", [])
        outer.properties[.layoutDirection] = LayoutDirection.rightToLeft.memberValue
        var stated = HostPatch(id: .named("stated"), type: .stack)
        stated.properties[.layoutDirection] = LayoutDirection.leftToRight.memberValue
        outer.children = .arranged([HostPatch(id: .named("inheriting"), type: .text), stated])
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged([outer, HostPatch(id: .named("plain"), type: .text)])
        tree.apply(root, complete: true)

        let rootElement = tree.root
        let outerElement = rootElement?.children.first
        XCTAssertEqual(outerElement?.layoutDirection, .rightToLeft)
        XCTAssertEqual(outerElement?.children.first?.layoutDirection, .rightToLeft, "inherited from its parent")
        XCTAssertEqual(outerElement?.children.last?.layoutDirection, .leftToRight, "its own, under any parent")
        XCTAssertEqual(rootElement?.children.last?.layoutDirection, .leftToRight, "the language's at the root")

        StandardEnvironment.locale.writingDirection = .rightToLeft
        XCTAssertEqual(rootElement?.children.last?.layoutDirection, .rightToLeft, "a language written right to left")
    }

    /// Every write a frame's walk makes is the program's: a native callback it sets off reports nothing.
    @MainActor
    func testAFramesWritesAreTheProgramsOwn() throws {
        let (tree, log) = Self.tree()
        tree.apply(Self.stack("stack", ["a"]), complete: true)
        let mount = try XCTUnwrap(tree.root?.children.first?.mount)

        tree.present(states: [:], properties: [mount: [.opacity]])

        XCTAssertEqual(log.presentedWriting, [true])
    }

    /// The channels one message opens start at one time, the message's: a slow apply reading the clock between
    /// them starts no channel later than another.
    @MainActor
    func testTheChannelsOneMessageOpensStartAtItsTime() throws {
        var clock = 0.0
        let animator = Animator()
        let tree = MountedTree(
            core: CoreLink(), intake: PatchIntake(), stateChannels: StateChannels(animator: animator),
            describedMotions: DescribedMotions(animator: animator),
            travelingLayouts: TravelingLayouts(animator: animator, now: { 0 }, reducesMotion: { false }),
            now: { clock += 40; return clock }, reducesMotion: { false },
            diagnostics: Diagnostics(tallies: false, inspects: false) { _ in },
            makeNative: { ReadingNative($0) })
        defer { Renderer.shared.clearStates() }

        let law = MotionLaw.eased(.milliseconds(400), curve: .linear)
        let states = [State(wrappedValue: 0.0), State(wrappedValue: 0.0)]
        // What a view's `.motionLaw(_:for:)` declares, which the differ would.
        Renderer.shared.motionDeclarations.declare(
            states.map { $0.projectedValue.law(law) }, by: ObjectIdentifier(self), at: "a test")
        Renderer.shared.motionDeclarations.settle()
        let images = try states.map { try XCTUnwrap($0.projectedValue.storage.channelImage()) }
        for image in images {
            // What the differ sets as an element registers the state.
            image.consumers = 1
            image.settleChannel()
            image.door = .animated
            image.laneKind = .number
        }
        for state in states { state.wrappedValue = 1 }
        _ = HostBoundary.cycle(now: 0, reducesMotion: false)
        let bindings = images.map {
            HostStateAttachment(state: Renderer.shared.number(for: $0), direction: .out, door: .animated, laneKind: .number)
        }

        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged(bindings.enumerated().map { index, binding in
            var slider = HostPatch(id: .named("slider \(index)"), type: .slider)
            slider.driven = .replace([.value: binding])
            return slider
        })
        tree.apply(stack, complete: true)
        XCTAssertEqual(tree.stateChannels.count, 2, "the message opened both channels")

        let midway = clock + 100
        tree.stateChannels.follow(animator.advance(to: midway))
        let shown = try bindings.map { binding in
            HostBoundary.channelLanes(from: tree.stateChannels.standingValue(
                for: binding, from: try XCTUnwrap(tree.core.value(for: binding)), now: midway, reducesMotion: false))?
                .value
        }
        XCTAssertEqual(shown[0], shown[1], "both set out at the message's time")
        XCTAssertNotEqual(shown[0], [0], "and travel")
    }

    /// A PATCH SAYS WHETHER THE ELEMENT ARRANGES ITS CHILDREN AGAIN: a new arrangement, a child made anew or drawn by
    /// the element, a child's place or size changed, or anything its measure reads - its words - and not a change
    /// only drawn or inside a child.
    @MainActor
    func testAPatchSaysWhetherTheElementArrangesItsChildrenAgain() throws {
        let (tree, _) = Self.tree(viewless: ["drawn"])
        tree.apply(Self.stack("stack", ["a", "drawn"]), complete: true)
        let stack = try XCTUnwrap(tree.root)
        XCTAssertTrue(stack.childrenNeedArranging, "a new arrangement")

        func changed(_ id: String, _ change: (inout HostPatch) -> Void) -> Bool {
            var child = HostPatch(id: .named(id), type: .text)
            change(&child)
            var sparse = HostPatch(id: .named("stack"), type: .stack)
            sparse.children = .changed([child])
            tree.apply(sparse, complete: false)
            return stack.childrenNeedArranging
        }

        XCTAssertTrue(changed("a") { $0.properties[.text] = .string("words") }, "a child's words, which size it")
        XCTAssertFalse(changed("a") { $0.properties[.opacity] = .number(0.5) }, "a child's opacity, drawn in its place")
        XCTAssertTrue(changed("a") { $0.properties[VisualElementContract.width.token] = .number(80) }, "a child's size")
        XCTAssertTrue(changed("a") { $0.properties[.margin] = .numbers([1, 2, 3, 4]) }, "a child's place")
        XCTAssertTrue(changed("drawn") { $0.properties[.text] = .string("words") }, "a child the element draws")
        XCTAssertTrue(changed("a") { $0.replace = true }, "a child made anew")

        var pages = HostPatch(id: .named("pages"), type: .tabView)
        pages.children = .arranged([HostPatch(id: .named("page"), type: .page)])
        tree.apply(pages, complete: true)
        let holder = try XCTUnwrap(tree.root)
        func paged(_ change: (inout HostPatch) -> Void) -> Bool {
            var page = HostPatch(id: .named("page"), type: .page)
            change(&page)
            var sparse = HostPatch(id: .named("pages"), type: .tabView)
            sparse.children = .changed([page])
            tree.apply(sparse, complete: false)
            return holder.childrenNeedArranging
        }
        XCTAssertTrue(paged { $0.properties[PageElementContract.title.token] = .string("Inbox") }, "a page's own title")
        XCTAssertFalse(paged { $0.children = .changed([]) }, "something inside a page")
    }

    /// A TOOLBAR WHOSE HOLDINGS A RENDER CHANGED SHOWS ITS BAR AGAIN, IS SHOWN OR HIDDEN BY WHAT IT HOLDS, AND ITS
    /// LAYOUT PLACES AGAIN: its native arranges its children and presents its visibility, then the layout placing
    /// it arranges - what stood beside a toolbar emptied closes up as beside any view hidden.
    func testAToolbarShownAgainIsPresentedAndItsLayoutPlacesAgain() throws {
        let (tree, log) = Self.tree()
        var toolbar = HostPatch(id: .named("toolbar"), type: .toolbar)
        toolbar.children = .arranged([HostPatch(id: .named("group"), type: .toolbarGroup)])
        var column = HostPatch(id: .named("column"), type: .stack)
        column.children = .arranged([toolbar, HostPatch(id: .named("words"), type: .text)])
        tree.apply(column, complete: true)
        let mounted = try XCTUnwrap(tree.root?.first(id: .named("toolbar")))
        (log.arranged, log.presented) = ([], [:])

        mounted.showAgainWhatItHolds()

        XCTAssertEqual(log.arranged, ["toolbar", "column"], "its own bar, then the layout placing it")
        XCTAssertEqual(log.presented["toolbar"], [.isVisible], "shown or hidden as it now holds anything")
    }

    // MARK: - A tree over a recording native half

    @MainActor
    private static func tree(
        viewless: Set<String> = [],
        diagnostics: Diagnostics = Diagnostics(tallies: false, inspects: false) { _ in },
        now: @escaping () -> Double = { 0 }
    ) -> (MountedTree, NativeLog) {
        let animator = Animator()
        let log = NativeLog()
        let tree = MountedTree(
            core: CoreLink(),
            intake: PatchIntake(),
            stateChannels: StateChannels(animator: animator),
            describedMotions: DescribedMotions(animator: animator),
            travelingLayouts: TravelingLayouts(animator: animator, now: { 0 }, reducesMotion: { false }),
            now: now,
            reducesMotion: { false },
            diagnostics: diagnostics,
            makeNative: { RecordingNative($0, log: log, viewless: viewless) })
        return (tree, log)
    }

    private static func stack(_ id: String, _ children: [String]) -> HostPatch {
        var stack = HostPatch(id: .named(id), type: .stack)
        stack.children = .arranged(children.map { HostPatch(id: .named($0), type: .text) })
        return stack
    }

    /// Sets `name` in this process's environment, or removes it for nil.
    private static func setEnvironment(_ name: String, _ value: String?) {
        #if os(Windows)
        _ = _putenv_s(name, value ?? "")
        #else
        if let value { setenv(name, value, 1) } else { unsetenv(name) }
        #endif
    }

    private static func layer(_ id: String, _ zIndex: Double) -> HostPatch {
        var label = HostPatch(id: .named(id), type: .text)
        label.properties[.zIndex] = .number(zIndex)
        return label
    }

    @MainActor
    private static func names(_ elements: [MountedElement]?) -> [String] {
        (elements ?? []).map { element in
            if case .named(let name) = element.id { return name }
            return "\(element.id)"
        }
    }
}

/// What the native halves heard, by element key.
@MainActor
private final class NativeLog {
    var applied: [String] = []
    var changed: [String: Set<PropertyKey>] = [:]
    var arranged: [String] = []
    /// The layouts told to lay their children out again as they stand.
    var laidOutAgain: [String] = []
    var left: [String] = []
    var presentedWriting: [Bool] = []
    var presented: [String: Set<PropertyKey>] = [:]
    var turned: [String] = []
    var interactions: [String: [Bool]] = [:]
    /// Where each element's children travel, and the layouts the tree told of a change since they were last arranged.
    var places: [String: TravelingPlaces] = [:]
    var traveling: [String] { places.filter(\.value.patched).keys.sorted() }
    func arrange() { places.values.forEach { $0.begin(width: 100, height: 100) } }
}

/// A native half that records what the tree asks of it.
@MainActor
private final class RecordingNative: NativeElement {
    func measured(width: Double?, height: Double?) -> HostChildSize {
        HostChildSize(size: .zero, firstBaseline: nil)
    }
    unowned let element: MountedElement
    let log: NativeLog
    let presentsView: Bool

    init(_ element: MountedElement, log: NativeLog, viewless: Set<String>) {
        self.element = element
        self.log = log
        presentsView = !viewless.contains(Self.name(element.id))
    }

    private var name: String { Self.name(element.id) }

    private static func name(_ id: ElementID) -> String {
        if case .named(let name) = id { return name }
        return "\(id)"
    }

    func standingValue(_ property: PropertyKey) -> MemberValue? { nil }
    func animates(_ property: PropertyKey) -> Bool { false }
    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) {
        log.applied.append(name)
        log.changed[name, default: []].formUnion(changed)
        log.interactions[name, default: []].append(element.interaction != nil)
    }
    func presentFrame(_ changed: Set<PropertyKey>) {
        log.presentedWriting.append(ProgramWrite.isWriting)
        log.presented[name, default: []].formUnion(changed)
    }
    func arrangeChildren() { log.arranged.append(name) }
    func layOutAgain() { log.laidOutAgain.append(name) }
    func orderChildren() {}
    func invalidateMeasurements() {}
    var travelingPlaces: TravelingPlaces? {
        if log.places[name] == nil { log.places[name] = TravelingPlaces() }
        return log.places[name]
    }
    func directionChanged() { log.turned.append(name) }
    func deactivate() { log.left.append(name) }
}

/// A native half that reads each value it is handed as it is applied, as a host's does.
private final class ReadingNative: NativeElement {
    func measured(width: Double?, height: Double?) -> HostChildSize {
        HostChildSize(size: .zero, firstBaseline: nil)
    }
    unowned let element: MountedElement

    let presentsView = true

    init(_ element: MountedElement) { self.element = element }

    func standingValue(_ property: PropertyKey) -> MemberValue? { nil }
    func animates(_ property: PropertyKey) -> Bool { false }
    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) { _ = element.resolvedValue(.value) }
    func presentFrame(_ changed: Set<PropertyKey>) {}
    func arrangeChildren() {}
    func layOutAgain() {}
    func orderChildren() {}
    func invalidateMeasurements() {}
    func directionChanged() {}
    func deactivate() {}
}

/// An application of two scenes, each a window alone.
private struct TwoScenes: Application {
    var body: some Scene {
        WindowGroup { Text("first") }
        Window(WindowKind("tree.second")) { Text("second") }
    }
}

/// The places a layout program written by hand answers, which a test replaces between two reads.
@MainActor
private final class HeldPlaces {
    var places: [HostPlacement]
    init(_ places: [HostPlacement]) { self.places = places }
}

/// A view a layout places, standing where it is put.
@MainActor
private final class PlacedPanel: PlacedView {
    var placedFrame = Rect(x: 0, y: 0, width: 0, height: 0)
}
