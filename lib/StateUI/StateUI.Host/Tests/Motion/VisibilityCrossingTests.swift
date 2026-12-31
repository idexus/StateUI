// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// An element's showing: fading in as it joins, and a change of its visibility crossed, the same on every host.
@MainActor
final class VisibilityCrossingTests: XCTestCase {
    /// A toolkit that takes what a frame presents.
    private final class Presenting: RuntimeToolkit {
        func presentRendered(touchedChrome: Bool) {}
        func presentFrame(movedChrome: Bool) {}
        func perform(_ call: HostActCall) {}
        func open(link address: String) {}
        func turn(_ toggle: MountedElement) {}
        func focus(_ element: MountedElement) {}
    }

    private let presenting = Presenting()

    /// A hidden element fades out, standing shown the while; as the fade lands it hides, and the layout placing it
    /// closes over it, once - its traveling places told the change arrived.
    func testAHiddenElementFadesOutThenHidesAndItsLayoutCloses() throws {
        let (runtime, clock, element) = Self.label(visible: true)
        let view = Faded()
        let places = TravelingPlaces()
        let closed = { Self.arranged(in: runtime) }

        Self.show(false, in: runtime)
        element.crossVisibility(view, closingIn: places)
        XCTAssertTrue(element.standsShown, "shown while it fades out")
        XCTAssertTrue(view.isShown)

        clock.time = 100
        runtime.displayCycle.frame(now: 100)
        XCTAssertEqual(runtime.tree.presentedPropertyValue(mount: element.mount, property: .opacity), .number(0.5))
        XCTAssertEqual(closed(), 0)

        clock.time = 200
        runtime.displayCycle.frame(now: 200)
        XCTAssertEqual(closed(), 1)
        let layout = try XCTUnwrap(runtime.tree.root?.native as? NoView)
        XCTAssertEqual(layout.measuredAgain, 1, "the layouts around it measure again")
        XCTAssertEqual(layout.travelingPlaces?.patched, true, "and travel to their new places, as a patch's change has them")
        XCTAssertTrue(places.patched, "the change arrives where the layout travels")
        XCTAssertFalse(view.isShown, "hidden once the fade landed")
        XCTAssertFalse(element.standsShown)
    }

    /// A VISIBILITY ITS BOUND STATE TURNS CROSSES AS A DESCRIBED ONE: the user's switch hiding words bound to its state
    /// tells their native half the change as a patch's - which fades them out and closes their layout over them - never
    /// hiding them at once on a frame.
    func testAVisibilityItsBoundStateTurnsCrossesAsADescribedOne() throws {
        let model = ShownModel()
        shownModel = model
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        Renderer.shared.setApplication(ShownApplication())
        let clock = WoundClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        runtime.toolkit = presenting
        clock.time += 16
        runtime.displayCycle.frame(now: clock.time)
        runtime.pump.turn()
        let words = try XCTUnwrap(runtime.tree.root?.first(id: .named("words")))
        let toggle = try XCTUnwrap(runtime.tree.root?.first(type: .toggle))
        let native = try XCTUnwrap(words.native as? NoView)
        native.appliedChanges = []
        native.presented = []

        runtime.performUserTransaction {
            toggle.reportUserChange(
                ToggleElementContract.isOn.token, ToggleElementContract.toggled.token, .bool(false), in: runtime)
        }
        for _ in 0..<3 {
            runtime.pump.turn()
            clock.time += 16
            runtime.displayCycle.frame(now: clock.time)
        }

        XCTAssertFalse(model.shown)
        XCTAssertTrue(native.appliedChanges.contains { $0.changed.contains(.isVisible) && $0.wasDescribed },
                      "told as a described change: \(native.appliedChanges)")
        XCTAssertFalse(native.presented.contains { $0.contains(.isVisible) }, "never hidden at once on a frame")
    }

    /// An element shown again as it fades out comes back from the opacity it stands at, and its layout never closes.
    func testAnElementShownAgainMidFadeComesBackFromWhereItStands() throws {
        let (runtime, clock, element) = Self.label(visible: true)
        let view = Faded()
        Self.show(false, in: runtime)
        element.crossVisibility(view, closingIn: nil)
        clock.time = 100
        runtime.displayCycle.frame(now: 100)
        view.opacity = 0.5

        Self.show(true, in: runtime)
        element.crossVisibility(view, closingIn: nil)
        XCTAssertFalse(element.isFadingOut)
        XCTAssertEqual(runtime.tree.presentedPropertyValue(mount: element.mount, property: .opacity), .number(0.5),
                       "from where it stands")
        clock.time = 400
        runtime.displayCycle.frame(now: 400)
        XCTAssertEqual(Self.arranged(in: runtime), 0)
        XCTAssertTrue(view.isShown)
    }

    /// An element shown from nothing fades in from no opacity; a child joining a standing layout fades in where its
    /// view presents its opacity and no state owns it, unless it is already on its way.
    func testAnElementShownFromNothingFadesIn() throws {
        let (runtime, _, element) = Self.label(visible: true)
        let view = Faded()
        view.isShown = false

        element.crossVisibility(view, closingIn: nil)
        XCTAssertEqual(runtime.tree.presentedPropertyValue(mount: element.mount, property: .opacity), .number(0))
        XCTAssertEqual(view.said, ["opacity 0.0"])

        let joining = Faded()
        XCTAssertTrue(element.entersMoving(presentsOpacity: true))
        XCTAssertFalse(element.entersMoving(presentsOpacity: false))
        element.enter(joining, as: .joining(under: .eased(.milliseconds(200), curve: .linear)), presentsOpacity: true)
        XCTAssertEqual(joining.said, [], "its opacity is already on its way")
    }

    /// An element fading out answers no input, so a press in the meantime reaches what stands behind it or arrives
    /// in its place; it hears again as the fade lands or as it is shown again - unless the tree says it ignores input.
    func testAnElementFadingOutAnswersNoInput() throws {
        let (runtime, clock, element) = Self.label(visible: true)
        let view = Faded()
        Self.show(false, in: runtime)
        element.crossVisibility(view, closingIn: nil)
        XCTAssertTrue(element.ignoresInput)
        XCTAssertEqual(element.presented(.ignoresInput), .bool(true), "what a registration is handed")
        XCTAssertEqual(view.said.filter { $0.hasPrefix("ignores") }, ["ignores true"], "deaf as it starts to fade")

        clock.time = 200
        runtime.displayCycle.frame(now: 200)
        XCTAssertFalse(element.ignoresInput)
        XCTAssertEqual(view.said.filter { $0.hasPrefix("ignores") }, ["ignores true", "ignores false"],
                       "hearing again once the fade lands")

        let (again, againClock, shownAgain) = Self.label(visible: true)
        let returning = Faded()
        Self.show(false, in: again)
        shownAgain.crossVisibility(returning, closingIn: nil)
        againClock.time = 100
        again.displayCycle.frame(now: 100)
        Self.show(true, in: again)
        shownAgain.crossVisibility(returning, closingIn: nil)
        XCTAssertEqual(returning.said.filter { $0.hasPrefix("ignores") }, ["ignores true", "ignores false"],
                       "and as it is shown again mid-fade")

        let (deaf, deafClock, ignoring) = Self.label(visible: true, ignoresInput: true)
        let ignored = Faded()
        Self.show(false, in: deaf, ignoresInput: true)
        ignoring.crossVisibility(ignored, closingIn: nil)
        deafClock.time = 200
        deaf.displayCycle.frame(now: 200)
        XCTAssertEqual(ignored.said.filter { $0.hasPrefix("ignores") }, ["ignores true", "ignores true"],
                       "what the tree says outlives the fade")
    }

    /// Where nothing moves, nothing crosses: the host shows or hides the view itself.
    func testWhereNothingMovesNothingCrosses() throws {
        let (runtime, _, element) = Self.label(visible: true)
        runtime.travelingLayouts.applicationLaw = .none
        let view = Faded()

        Self.show(false, in: runtime)
        element.crossVisibility(view, closingIn: nil)
        XCTAssertFalse(element.isFadingOut)
        XCTAssertFalse(element.standsShown)
        XCTAssertEqual(view.said, [])
        XCTAssertEqual(Self.arranged(in: runtime), 0)
    }

    /// A runtime on a clock the test winds, its application's motion a linear 200 ms, holding one label in a stack.
    private static func label(visible: Bool, ignoresInput: Bool = false) -> (HostRuntime, WoundClock, MountedElement) {
        let clock = WoundClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.travelingLayouts.applicationLaw = .eased(.milliseconds(200), curve: .linear)
        runtime.tree.apply(stack(visible, ignoresInput: ignoresInput), complete: true)
        (runtime.tree.root?.native as? NoView)?.arranged = 0
        return (runtime, clock, runtime.tree.root!.children[0])
    }

    /// The label shown or hidden, as a patch says.
    private static func show(_ visible: Bool, in runtime: HostRuntime, ignoresInput: Bool = false) {
        runtime.tree.apply(stack(visible, ignoresInput: ignoresInput), complete: false)
        (runtime.tree.root?.native as? NoView)?.arranged = 0
    }

    /// The stack holding the label, shown or hidden, and deaf to input where the tree says so.
    private static func stack(_ visible: Bool, ignoresInput: Bool = false) -> HostPatch {
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties = [.isVisible: .bool(visible)]
        if ignoresInput { label.properties[.ignoresInput] = .bool(true) }
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([label])
        return stack
    }

    /// How many times the stack arranged its children since the patch last shown or hid the label.
    private static func arranged(in runtime: HostRuntime) -> Int {
        (runtime.tree.root?.native as? NoView)?.arranged ?? -1
    }
}

/// A view that says what it was told.
@MainActor
private final class Faded: FadingView {
    var isShown = true
    var opacity = 1.0
    var said: [String] = []

    func setShown(_ shown: Bool) {
        isShown = shown
        said.append("shown \(shown)")
    }

    func setOpacity(_ opacity: Double) {
        self.opacity = opacity
        said.append("opacity \(opacity)")
    }

    func setIgnoresInput(_ ignores: Bool) {
        said.append("ignores \(ignores)")
    }
}

@MainActor private final class ShownModel {
    @State var shown = true
}

@MainActor private var shownModel = ShownModel()

private struct ShownApplication: Application {
    var body: some Scene { WindowGroup { ShownPage() } }
}

private struct ShownPage: View {
    var body: some View {
        let model = shownModel
        VStack {
            Text("Now you see me").isVisible(model.$shown).id("words")
            Toggle("Shown", isOn: model.$shown)
        }
    }
}
