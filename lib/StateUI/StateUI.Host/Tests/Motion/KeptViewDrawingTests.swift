// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// Whether the app below is open, and how far the hand has lifted it - a state a short spring carries.
@MainActor private let appOpen = State(wrappedValue: true)
@MainActor private let appLift = State(wrappedValue: 0.0)

/// Where the app stands as two numbers, the lift one of them - and whether the app's lift is that field.
private struct Place: LayoutParameters {
    var across = 0.0
    var lift = 0.0

    static var axes: [WritableKeyPath<Place, Double>] { [\.across, \.lift] }
}

@MainActor private let appPlace = State(wrappedValue: Place())
@MainActor private var liftIsAField = false

/// An app whose holder the hand lifts, its view of one id with the icon it closes onto.
private struct LiftedApp: View {
    var body: some View {
        VStack {
            if appOpen.wrappedValue {
                ZStack { Rectangle().id("app").transitionID("app") }
                    .translationY(liftIsAField ? appPlace.projectedValue.lift : appLift.projectedValue)
            } else {
                HStack { Rectangle().id("app").transitionID("app") }
            }
        }
    }
}

private struct LiftedAppApplication: Application {
    var body: some Scene { WindowGroup { LiftedApp() } }
}

/// A native half that draws what its element says, as a toolkit does: the numbers it was last told to draw.
@MainActor
private final class DrawingView: NativeElement {
    weak var element: MountedElement?
    var drawn: [PropertyKey: Double] = [:]
    let presentsView = true
    var keepsExits: Bool { true }

    init(_ element: MountedElement) { self.element = element }

    func measured(width: Double?, height: Double?) -> HostChildSize { HostChildSize(size: .zero, firstBaseline: nil) }
    func standingValue(_ property: PropertyKey) -> MemberValue? { nil }
    func animates(_ property: PropertyKey) -> Bool { true }
    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) { draw(changed) }
    func presentFrame(_ changed: Set<PropertyKey>) { draw(changed) }
    func deactivate() {}
    func releasePresentation() {}
    func frameNumbers() -> [Double]? { [0, 0, 300, 500, 0, 100, 0, 100] }
    func arrangeChildren() {}
    func layOutAgain() {}
    func orderChildren() {}
    func invalidateMeasurements() {}
    func configureLayoutMotion() {}

    private func draw(_ changed: Set<PropertyKey>) {
        for property in changed.intersection(MountedElement.transformProperties) {
            drawn[property] = element?.value(property)?.number
        }
    }
}

/// A view kept for the partner its patch may make is drawn as the tree holds it: what its toolkit draws and what a
/// shared presentation reads of it are one.
/// Design: docs/design/host/motion.md#a-shared-presentation-drawn-by-both
@MainActor
final class KeptViewDrawingTests: XCTestCase {
    /// A host's toolkit, so its frames present what moves, as a toolkit's do.
    private final class Presenting: RuntimeToolkit {
        func presentRendered(touchedChrome: Bool) {}
        func presentFrame(movedChrome: Bool) {}
        func perform(_ call: HostActCall) {}
        func open(link address: String) {}
        func turn(_ toggle: MountedElement) {}
        func focus(_ element: MountedElement) {}
    }

    private let clock = WoundClock()
    private let toolkit = Presenting()
    private var runtime: HostRuntime?
    private var views: [ObjectIdentifier: DrawingView] = [:]

    override func setUp() async throws {
        liftIsAField = false
        mount()
    }

    /// Mounts the app, open and where it rests.
    private func mount() {
        appOpen.wrappedValue = true
        appLift.projectedValue.land(0)
        appPlace.projectedValue.land(Place())
        LiftedAppApplication.register()
        runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { [unowned self] element in
            let view = DrawingView(element)
            views[ObjectIdentifier(element)] = view
            return view
        }, log: { _ in })
        runtime?.toolkit = toolkit
        runtime?.connectWindow()
        step(0)
    }

    override func tearDown() async throws {
        runtime = nil
        views = [:]
    }

    private func step(_ milliseconds: Double) {
        clock.time += milliseconds
        runtime?.pump.turn()
        runtime?.displayCycle.frame(now: clock.time)
        runtime?.pump.turn()
    }

    /// THE HAND LIFTS THE APP, AND IT CLOSES BETWEEN TWO FRAMES: the holder kept for the icon is drawn where the tree
    /// holds it - not where its last frame left it while the tree holds it farther on.
    func testAViewKeptForItsPartnerIsDrawnAsItIsHeld() throws {
        let holder = try XCTUnwrap(runtime?.tree.root?.first(type: .zStack))
        _ = try XCTUnwrap(appLift.projectedValue.motionChannel).move(to: -200, .spring(response: .milliseconds(80), damping: 1))
        step(16)
        step(16)
        let lifted = try XCTUnwrap(views[ObjectIdentifier(holder)]?.drawn[.translationY])
        XCTAssertLessThan(lifted, -20, "the hand's lift is drawn as it moves")

        appOpen.wrappedValue = false
        step(9)

        XCTAssertEqual(holder.lifecycle, .exiting, "kept for the icon")
        let held = try XCTUnwrap(holder.value(.translationY)?.number)
        let drawn = try XCTUnwrap(views[ObjectIdentifier(holder)]?.drawn[.translationY])
        XCTAssertEqual(drawn, held, accuracy: 0.001, "what its toolkit draws is what the tree holds")
    }

    /// THE SAME WHERE THE LIFT IS A FIELD OF A STATE OF TWO NUMBERS: the holder is held where its own lane stood as
    /// its last frame drew it - not where the state's other number did, and not where the lane has gone since.
    func testAViewKeptForItsPartnerIsHeldAtItsOwnLane() throws {
        liftIsAField = true
        mount()
        let holder = try XCTUnwrap(runtime?.tree.root?.first(type: .zStack))
        _ = try XCTUnwrap(appPlace.projectedValue.motionChannel).move(
            to: Place(across: 40, lift: -200), .spring(response: .milliseconds(80), damping: 1))
        step(16)
        step(16)
        let lifted = try XCTUnwrap(views[ObjectIdentifier(holder)]?.drawn[.translationY])
        XCTAssertLessThan(lifted, -20, "the lift is drawn as it moves")

        appOpen.wrappedValue = false
        step(9)

        XCTAssertEqual(holder.lifecycle, .exiting, "kept for the icon")
        let held = try XCTUnwrap(holder.value(.translationY)?.number)
        let drawn = try XCTUnwrap(views[ObjectIdentifier(holder)]?.drawn[.translationY])
        XCTAssertEqual(held, lifted, accuracy: 0.001, "held where its lane stood as its last frame drew it")
        XCTAssertEqual(drawn, held, accuracy: 0.001, "what its toolkit draws is what the tree holds")
    }
}
