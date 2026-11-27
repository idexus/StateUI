// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A child given its first place comes by the transition it declares: each number its entry's effect touches set
/// out from the effect and brought onto what the element declares, under the element's own motion - as it joins a
/// layout already standing, and as it appears with its layout where its transition says so.
/// Design: docs/design/host/motion.md#a-view-that-enters
@MainActor
final class StructuralEntryTests: XCTestCase {
    /// A view recording the opacity it was stood at, and how many times.
    private final class Joining: FadingView {
        var isShown = true
        var opacity = 1.0
        private(set) var stood = 0
        func setShown(_ shown: Bool) { isShown = shown }
        func setOpacity(_ opacity: Double) {
            self.opacity = opacity
            stood += 1
        }
        func setIgnoresInput(_ ignores: Bool) {}
    }

    /// A runtime on a clock wound by hand, the application moving by a linear 200 ms, holding one label in a stack
    /// with `properties`.
    private func label(
        _ properties: [PropertyKey: MemberValue], driven: [PropertyKey: HostStateAttachment] = [:]
    ) -> (HostRuntime, WoundClock, MountedElement) {
        let clock = WoundClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.travelingLayouts.applicationMotion = .eased(.milliseconds(200), curve: .linear)
        var root = HostPatch(id: .named("root"), type: .vStack)
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties = properties
        if !driven.isEmpty { label.driven = .replace(driven) }
        root.children = .arranged([label])
        runtime.tree.apply(root, complete: true)
        return (runtime, clock, runtime.tree.root!.children[0])
    }

    private func shown(_ property: PropertyKey, of element: MountedElement, in runtime: HostRuntime) -> Double? {
        runtime.tree.presentedPropertyValue(mount: element.mount, property: property)?.number
    }

    /// A CHILD JOINING ENTERS FROM ITS EFFECT AND LANDS ON WHAT IT DECLARES: faded and moved as its transition's
    /// entry says, half way there half its motion's time in, and as declared at its end - under its own motion,
    /// whatever the layout it joins animates under.
    func testAChildJoiningEntersFromItsEffect() {
        let transition = Transition.symmetric(.opacity.combined(with: .translation(y: 12)).combined(with: .scale(0.5)))
        let (runtime, clock, element) = label([.transition: transition.memberValue, .translationY: .number(8)])
        let view = Joining()
        XCTAssertTrue(element.entersMoving(presentsOpacity: false), "a transition enters whatever the view presents")

        element.enter(view, as: .joining(under: .none), presentsOpacity: true)
        XCTAssertEqual(shown(.opacity, of: element, in: runtime), 0, "from faded out")
        XCTAssertEqual(shown(.translationY, of: element, in: runtime), 14, "what it declares and the effect's move")
        XCTAssertEqual(shown(.scale, of: element, in: runtime), 0.5)
        XCTAssertNil(shown(.translationX, of: element, in: runtime), "a number the effect leaves alone moves none")
        XCTAssertEqual(view.opacity, 0, "drawn there at once")
        XCTAssertEqual(
            (element.native as? NoView)?.presented.last, [.translationY, .scale],
            "and its move and its scale too, before any frame: never drawn at its place first")

        clock.time = 100
        runtime.displayCycle.frame(now: 100)
        XCTAssertEqual(shown(.opacity, of: element, in: runtime) ?? .nan, 0.5, accuracy: 0.001, "the element's own 200 ms")
        XCTAssertEqual(shown(.translationY, of: element, in: runtime) ?? .nan, 11, accuracy: 0.001)

        clock.time = 200
        runtime.displayCycle.frame(now: 200)
        XCTAssertEqual(element.number(.opacity) ?? 1, 1, "as declared")
        XCTAssertEqual(element.number(.translationY), 8)
        XCTAssertEqual(element.number(.scale) ?? 1, 1)
    }

    /// A CHILD OF NO TRANSITION FADES IN AS EVER, under the law of the layout it joins, where its view presents
    /// opacity - and not at all where that layout's children arrive, or as it appears with its layout.
    func testAChildOfNoTransitionFadesInAsEver() {
        let (runtime, _, element) = label([:])
        let view = Joining()
        XCTAssertTrue(element.entersMoving(presentsOpacity: true))
        XCTAssertFalse(element.entersMoving(presentsOpacity: false))

        element.enter(view, as: .appearing, presentsOpacity: true)
        element.enter(view, as: .joining(under: .none), presentsOpacity: true)
        XCTAssertNil(shown(.opacity, of: element, in: runtime))
        XCTAssertEqual(view.stood, 0, "a view that simply appears is not touched")

        element.enter(view, as: .joining(under: .eased(.milliseconds(200), curve: .linear)), presentsOpacity: true)
        XCTAssertEqual(shown(.opacity, of: element, in: runtime), 0)
        XCTAssertNil(shown(.translationY, of: element, in: runtime))
    }

    /// A CHILD APPEARING WITH ITS LAYOUT ENTERS ONLY WHERE ITS TRANSITION SAYS SO.
    func testAChildAppearingWithItsLayoutEntersWhereItsTransitionSaysSo() {
        let transition = Transition.symmetric(.translation(y: 12))
        let (runtime, _, standing) = label([.transition: transition.memberValue])
        standing.enter(Joining(), as: .appearing, presentsOpacity: true)
        XCTAssertNil(shown(.translationY, of: standing, in: runtime), "unless said, a view enters only as it joins")

        let (other, _, appearing) = label([.transition: transition.initialAppearance(true).memberValue])
        appearing.enter(Joining(), as: .appearing, presentsOpacity: true)
        XCTAssertEqual(shown(.translationY, of: appearing, in: other), 12)
    }

    /// AN ELEMENT A MESSAGE MADE AGAIN ENTERS BY NO TRANSITION: one made by a complete message over a standing
    /// root, or with another root - while one a patch adds, and the first message's, enter.
    func testAnElementAMessageMadeAgainEntersByNoTransition() {
        let transition = Transition.symmetric(.translation(y: 12)).initialAppearance(true)
        let (runtime, _, first) = label([.transition: transition.memberValue])
        XCTAssertFalse(first.isRemade, "the first message's")

        var root = HostPatch(id: .named("root"), type: .vStack)
        var added = HostPatch(id: .named("added"), type: .text)
        added.properties = [.transition: transition.memberValue]
        root.children = .arranged([HostPatch(id: .named("label"), type: .text), added])
        runtime.tree.apply(root, complete: false)
        let joined = runtime.tree.root!.children[1]
        XCTAssertFalse(joined.isRemade, "a patch's")
        joined.enter(Joining(), as: .joining(under: .none), presentsOpacity: true)
        XCTAssertEqual(shown(.translationY, of: joined, in: runtime), 12)

        var whole = HostPatch(id: .named("root"), type: .vStack)
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties = [.transition: transition.memberValue]
        var again = HostPatch(id: .named("again"), type: .text)
        again.properties = [.transition: transition.memberValue]
        whole.children = .arranged([label, again])
        runtime.tree.apply(whole, complete: true)
        let resynced = runtime.tree.root!.children[1]
        XCTAssertTrue(resynced.isRemade, "a complete message over a standing root")
        resynced.enter(Joining(), as: .joining(under: .none), presentsOpacity: true)
        XCTAssertNil(shown(.translationY, of: resynced, in: runtime))

        var swapped = HostPatch(id: .named("another"), type: .vStack)
        swapped.children = .arranged([label])
        runtime.tree.apply(swapped, complete: true)
        let remade = runtime.tree.root!.children[0]
        XCTAssertTrue(remade.isRemade, "another root")
        remade.enter(Joining(), as: .appearing, presentsOpacity: true)
        XCTAssertNil(shown(.translationY, of: remade, in: runtime))
    }

    /// A view its layout placed, for the layout motion's seat.
    private final class Seated: PlacedView {
        var placedFrame = Rect(x: 0, y: 0, width: 0, height: 0)
        var heldWords: LayoutSize?
    }

    /// AN EFFECT OUT OF ITS ROOM ENTERS FROM WHOLLY OUTSIDE THE ROOM ITS LAYOUT PLACED IT IN, and from where it
    /// stands where no layout placed it.
    func testAnEffectOutOfItsRoomEntersFromOutsideTheRoomItWasPlacedIn() {
        let transition = Transition.symmetric(.outside(.right))
        let (runtime, _, element) = label([.transition: transition.memberValue])
        element.enter(Joining(), as: .joining(under: .none), presentsOpacity: true)
        XCTAssertNil(shown(.translationX, of: element, in: runtime), "no layout placed it: no room to stand out of")

        let (placing, _, placed) = label([.transition: transition.memberValue])
        let places = TravelingPlaces()
        places.travelingLayouts = placing.travelingLayouts
        places.begin(width: 300, height: 200)
        places.place(
            Seated(), mount: placed.mount, at: Rect(x: 20, y: 30, width: 100, height: 40), values: LayoutValues(),
            natural: { .zero }, enter: nil)
        placed.enter(Joining(), as: .joining(under: .none), presentsOpacity: true)
        XCTAssertEqual(shown(.translationX, of: placed, in: placing), 280, "its near edge at the room's far one")
        XCTAssertNil(shown(.translationY, of: placed, in: placing))
    }

    /// A stack in a scroller, at (20, 100) in it, 300 by 200 - clipping its content where `clips` says - with a
    /// label wearing `transition` placed at (20, 30) in it, 100 by 40; the scroller 400 by 800.
    private func scrolled(
        _ transition: Transition, clips: Bool
    ) throws -> (runtime: HostRuntime, label: MountedElement, stack: MountedElement, tree: HostPatch) {
        let runtime = HostRuntime(clock: WoundClock(), reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.travelingLayouts.applicationMotion = .eased(.milliseconds(200), curve: .linear)
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties = [.transition: transition.memberValue]
        var stack = HostPatch(id: .named("stack"), type: .vStack)
        if clips { stack.properties = [.clipsContent: .bool(true)] }
        stack.children = .arranged([label])
        var scroller = HostPatch(id: .named("scroller"), type: .scrollView)
        scroller.children = .arranged([stack])
        runtime.tree.apply(scroller, complete: true)
        let root = try XCTUnwrap(runtime.tree.root)
        let placed = try XCTUnwrap(root.first(id: .named("label")))
        let holder = try XCTUnwrap(root.first(id: .named("stack")))
        (root.native as? NoView)?.frame = [0, 0, 400, 800, 0, 0, 0, 0]
        (holder.native as? NoView)?.frame = [20, 100, 300, 200, 20, 100, 20, 100]
        let places = TravelingPlaces()
        places.travelingLayouts = runtime.travelingLayouts
        places.begin(width: 300, height: 200)
        places.place(
            Seated(), mount: placed.mount, at: Rect(x: 20, y: 30, width: 100, height: 40), values: LayoutValues(),
            natural: { .zero }, enter: nil)
        return (runtime, placed, holder, scroller)
    }

    /// AN EFFECT OUT OF ITS ROOM ENTERS FROM WHOLLY OUT OF SIGHT: past the edge of the nearest view that cuts what
    /// it holds - the scroller - where its layout draws beyond its own room; past its layout's where that clips.
    func testAnEffectOutOfItsRoomEntersFromOutOfSight() throws {
        let open = try scrolled(.symmetric(.outside(.right)), clips: false)
        open.label.enter(Joining(), as: .joining(under: .none), presentsOpacity: true)
        XCTAssertEqual(shown(.translationX, of: open.label, in: open.runtime), 360, "past the scroller's edge: 400 - 40")

        let clipped = try scrolled(.symmetric(.outside(.right)), clips: true)
        clipped.label.enter(Joining(), as: .joining(under: .none), presentsOpacity: true)
        XCTAssertEqual(shown(.translationX, of: clipped.label, in: clipped.runtime), 280, "past its stack's: 300 - 20")

        func reads(_ bench: (runtime: HostRuntime, label: MountedElement, stack: MountedElement, tree: HostPatch)) -> [Int?] {
            [(bench.stack.native as? NoView)?.frameReads, (bench.runtime.tree.root?.native as? NoView)?.frameReads]
        }
        let faded = try scrolled(.symmetric(.opacity), clips: false)
        faded.label.enter(Joining(), as: .joining(under: .none), presentsOpacity: true)
        XCTAssertEqual(reads(faded), [0, 0], "entering with no way out: no frame is read")

        var leaving = try scrolled(.symmetric(.opacity), clips: false)
        (leaving.stack.native as? NoView)?.keepsExits = true
        var emptied = HostPatch(id: .named("stack"), type: .vStack)
        emptied.children = .arranged([])
        leaving.tree.children = .arranged([emptied])
        leaving.runtime.tree.apply(leaving.tree, complete: false)
        XCTAssertEqual(leaving.label.lifecycle, .exiting)
        XCTAssertEqual(reads(leaving), [0, 0], "leaving with no way out: none")
    }

    /// AN EXIT OUT OF ITS ROOM GOES WHOLLY OUT OF SIGHT, by the same rule: the stack draws beyond its room, so the
    /// label leaves past the scroller's edge.
    func testAnExitOutOfItsRoomGoesOutOfSight() throws {
        var (runtime, label, stack, tree) = try scrolled(Transition(enter: .identity, exit: .outside(.down)), clips: false)
        (stack.native as? NoView)?.keepsExits = true
        var emptied = HostPatch(id: .named("stack"), type: .vStack)
        emptied.children = .arranged([])
        tree.children = .arranged([emptied])
        runtime.tree.apply(tree, complete: false)
        XCTAssertEqual(label.lifecycle, .exiting)
        XCTAssertEqual(label.exitEnds[.translationY] ?? .nan, 670, accuracy: 0.001, "past the scroller's foot: 800 - 130")
    }

    /// WHERE NOTHING MOVES, A CHILD STANDS AS DECLARED AT ONCE: less motion, or an application that moves nothing
    /// and a view of no motion of its own.
    func testWhereNothingMovesAChildStandsAtOnce() {
        let transition = Transition.symmetric(.opacity.combined(with: .translation(y: 12)))
        let (runtime, _, element) = label([.transition: transition.memberValue])
        runtime.travelingLayouts.applicationMotion = .none

        element.enter(Joining(), as: .joining(under: .eased(.milliseconds(200), curve: .linear)), presentsOpacity: true)

        XCTAssertNil(shown(.opacity, of: element, in: runtime), "the layout's law is not the view's")
        XCTAssertNil(shown(.translationY, of: element, in: runtime))
    }

    /// A NUMBER A STATE OWNS IS LEFT TO ITS STATE: the entry moves the others.
    func testANumberAStateOwnsIsLeftToIt() {
        let transition = Transition.symmetric(.opacity.combined(with: .translation(y: 12)))
        let owned = HostStateAttachment(state: 7, direction: .in, door: .animated, laneKind: nil)
        let (runtime, _, element) = label([.transition: transition.memberValue], driven: [.opacity: owned])
        XCTAssertNotNil(element.transition)

        element.enter(Joining(), as: .joining(under: .none), presentsOpacity: true)

        XCTAssertNil(shown(.opacity, of: element, in: runtime), "the state's")
        XCTAssertEqual(shown(.translationY, of: element, in: runtime), 12)
    }
}
