// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// The value a mounted element's property presents: a bound state's lanes as the value the property carries, and
/// where an animation of the property starts.
@MainActor
final class PropertyValuesTests: XCTestCase {
    /// A bound state's lanes become the value its property carries: a color's four lanes each held between 0 and
    /// 255, a Boolean true where its lane is not zero, an enumeration at its nearest case, and a number or numbers
    /// as they are.
    func testABoundStatesLanesAreTheValueItsPropertyCarries() throws {
        let runtime = HostRuntime.still()
        let plain: [PropertyKey: (Int32, LaneKind)] = [
            .background: (811, .color), .isEnabled: (812, .bool), .isVisible: (813, .bool),
            .horizontalAlignment: (814, .choice), .opacity: (815, .number), .margin: (816, .number),
        ]
        var bindings = plain.mapValues { HostStateAttachment(state: $0.0, direction: .out, door: .plain, laneKind: $0.1) }
        bindings[.tint] = HostStateAttachment(state: 817, direction: .out, door: .animated, laneKind: .color)
        var label = HostPatch(id: .named("label"), type: .text)
        label.driven = .replace(bindings)
        runtime.tree.apply(label, complete: true)
        let tint = HostChannelLanes(
            value: [0, 1, 0.2, 1], destination: [0, 1, 0.2, 1], velocity: [0, 0, 0, 0], law: .none,
            completion: nil, stopped: 0)

        runtime.tree.present(states: [
            811: .lanes([1.2, 0.5, -0.1, 1]),
            812: .lanes([0]),
            813: .lanes([0.25]),
            814: .lanes([1.6]),
            815: .lanes([0.25]),
            816: .lanes([1, 2, 3, 4]),
            817: HostBoundary.value(of: tint),
        ], properties: [:])

        let element = try XCTUnwrap(runtime.tree.root)
        XCTAssertEqual(element.value(.background), .color(red: 255, green: 128, blue: 0, alpha: 255))
        XCTAssertEqual(element.value(.tint), .color(red: 0, green: 255, blue: 51, alpha: 255), "a channel's lanes alike")
        XCTAssertEqual(element.value(.isEnabled), .bool(false))
        XCTAssertEqual(element.value(.isVisible), .bool(true))
        XCTAssertEqual(element.value(.horizontalAlignment), .enumeration(2))
        XCTAssertEqual(element.value(.opacity), .number(0.25))
        XCTAssertEqual(element.value(.margin), .numbers([1, 2, 3, 4]))
    }

    /// A property the toolkit animates, given a value for the first time, starts from its resting value: no
    /// margin, no turn, a scale of one, a corner radius of the target's shape.
    func testAPropertyFirstAnimatedStartsAtItsNeutralValue() throws {
        let runtime = HostRuntime(
            clock: StillClock(), reducesMotion: { false }, makeNative: { _ in AnimatingView() }, log: { _ in })
        runtime.tree.apply(HostPatch(id: .named("box"), type: .rectangle), complete: true)
        let targets: [PropertyKey: MemberValue] = [
            .margin: .numbers([8, 8, 8, 8]), .rotation: .number(90), .scale: .number(3),
            .cornerRadius: .numbers([4, 4, 4, 4]),
        ]
        var moved = HostPatch(id: .named("box"), type: .rectangle)
        moved.properties = targets
        moved.describedMotions = targets.mapValues { _ in HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear)) }

        runtime.tree.apply(moved, complete: false)

        let box = try XCTUnwrap(runtime.tree.root)
        XCTAssertEqual(box.value(.margin), .numbers([0, 0, 0, 0]))
        XCTAssertEqual(box.value(.rotation), .number(0))
        XCTAssertEqual(box.value(.scale), .number(1))
        XCTAssertEqual(box.value(.cornerRadius), .numbers([0, 0, 0, 0]))

        runtime.describedMotions.follow(runtime.animator.advance(to: 100))
        XCTAssertEqual(box.value(.margin), .numbers([4, 4, 4, 4]), "and moves from there")
        XCTAssertEqual(box.value(.scale), .number(2))
    }

    /// A BUTTON'S PADDING FIRST TOLD IS PUT THERE AT ONCE: untold, a button stands in its toolkit's own padding,
    /// which no resting value names - no zero is made up for it to grow from - while a stack, which draws no padding
    /// of its own, grows its first one from none.
    func testAButtonsPaddingFirstToldIsPutThereAtOnce() throws {
        let runtime = HostRuntime(
            clock: StillClock(), reducesMotion: { false }, makeNative: { _ in AnimatingView() }, log: { _ in })
        let motion = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        var row = HostPatch(id: .named("row"), type: .stack)
        row.children = .arranged([HostPatch(id: .named("save"), type: .button)])
        runtime.tree.apply(row, complete: true)

        var told = HostPatch(id: .named("row"), type: .stack)
        told.properties = [.padding: .numbers([8, 8, 8, 8])]
        told.describedMotions = [.padding: motion]
        var save = HostPatch(id: .named("save"), type: .button)
        save.properties = [.padding: .numbers([16, 6, 16, 6])]
        save.describedMotions = [.padding: motion]
        told.children = .changed([save])
        runtime.tree.apply(told, complete: false)

        let stack = try XCTUnwrap(runtime.tree.root)
        let button = try XCTUnwrap(stack.children.first)
        XCTAssertEqual(button.value(.padding), .numbers([16, 6, 16, 6]), "the button's padding, at once")
        XCTAssertEqual(stack.value(.padding), .numbers([0, 0, 0, 0]), "the stack's, from none")
        runtime.describedMotions.follow(runtime.animator.advance(to: 100))
        XCTAssertEqual(stack.value(.padding), .numbers([4, 4, 4, 4]))
        XCTAssertEqual(button.value(.padding), .numbers([16, 6, 16, 6]))
    }

    func testAStacksLineSpacingStartsAtTheSpacingItShowsAndInheritsItAgainWhenCleared() throws {
        let runtime = HostRuntime(
            clock: StillClock(), reducesMotion: { false }, makeNative: { _ in AnimatingView() }, log: { _ in })
        let spacing = StackElementContract.spacing.token
        let line = StackElementContract.lineSpacing.token
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.properties = [spacing: .number(8)]
        runtime.tree.apply(stack, complete: true)
        let mounted = try XCTUnwrap(runtime.tree.root)
        let motion = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        stack.properties = [spacing: .number(16)]
        stack.describedMotions = [spacing: motion]
        runtime.tree.apply(stack, complete: false)
        runtime.describedMotions.follow(runtime.animator.advance(to: 100))
        XCTAssertEqual(mounted.shownValue(line), .number(12))
        stack.properties = [line: .number(20)]
        stack.describedMotions = [line: motion]
        runtime.tree.apply(stack, complete: false)
        XCTAssertEqual(mounted.shownValue(line), .number(12), "an override starts where the inherited spacing stands")
        stack.properties = [:]
        stack.clearedProperties = [line]
        runtime.tree.apply(stack, complete: false)
        XCTAssertNil(runtime.tree.presentedPropertyValue(mount: mounted.mount, property: line))
        XCTAssertEqual(mounted.shownValue(line), mounted.shownValue(spacing))
        runtime.describedMotions.follow(runtime.animator.advance(to: 200))
        XCTAssertEqual(mounted.shownValue(line), .number(16))
    }

    /// A TRANSFORM TAKEN AWAY TRAVELS BACK TO ITS REST: a scale, a turn and a shift the tree no longer states - a
    /// pressed state left - move back to the identity under their motion, as they moved out from it.
    func testATransformTakenAwayTravelsBackToItsRest() throws {
        let runtime = HostRuntime(
            clock: StillClock(), reducesMotion: { false }, makeNative: { _ in AnimatingView() }, log: { _ in })
        runtime.tree.apply(HostPatch(id: .named("box"), type: .rectangle), complete: true)
        let turned: [PropertyKey: MemberValue] = [.scale: .number(1.5), .rotation: .number(90), .translationX: .number(10)]
        var standing = HostPatch(id: .named("box"), type: .rectangle)
        standing.properties = turned
        runtime.tree.apply(standing, complete: false)

        var takenAway = HostPatch(id: .named("box"), type: .rectangle)
        takenAway.clearedProperties = turned.keys.sorted()
        takenAway.describedMotions = turned.mapValues { _ in HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear)) }
        runtime.tree.apply(takenAway, complete: false)

        let box = try XCTUnwrap(runtime.tree.root)
        XCTAssertEqual(box.value(.scale), .number(1.5), "from where it stood")
        runtime.describedMotions.follow(runtime.animator.advance(to: 100))
        XCTAssertEqual(box.value(.scale), .number(1.25), "on its way back")
        XCTAssertEqual(box.value(.rotation), .number(45))
        XCTAssertEqual(box.value(.translationX), .number(5))
        runtime.describedMotions.follow(runtime.animator.advance(to: 200))
        XCTAssertNil(box.value(.scale), "and untold once there")
    }
}

/// A native half that animates every property and reads none off a control.
@MainActor
private final class AnimatingView: NativeElement {
    func measured(width: Double?, height: Double?) -> HostChildSize {
        HostChildSize(size: .zero, firstBaseline: nil)
    }
    let presentsView = true
    func standingValue(_ property: PropertyKey) -> MemberValue? { nil }
    func animates(_ property: PropertyKey) -> Bool { true }
    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) {}
    func presentFrame(_ changed: Set<PropertyKey>) {}
    func arrangeChildren() {}
    func layOutAgain() {}
    func orderChildren() {}
    func invalidateMeasurements() {}
    func configureLayoutMotion() {}
    func deactivate() {}
}
