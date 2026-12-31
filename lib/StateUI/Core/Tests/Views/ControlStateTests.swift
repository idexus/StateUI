// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Control states: declared as data, resolved by the differ into the values a
// control shows, followed from what the user does, and heard once entered.

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class ControlStateTests: XCTestCase {
    private let green = Color(hex: 0x008000).memberValue
    private let gray = Color(hex: 0x808080).memberValue
    private let blue = Color(hex: 0x0000FF).memberValue

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
    }

    /// Renders `control` alone in a stack, as the element "c".
    private func render(_ renders: Renders, _ control: Node) -> HostPatch? {
        renders.render(stack([control], id: "root")).child("c")
    }

    /// Runs the handler the element answers `event` with, then walks what it wrote.
    private func fire(_ renders: Renders, _ patch: HostPatch, _ event: EventKey, _ payload: [MemberValue] = []) -> HostPatch? {
        Renderer.shared.clearInvalidation()
        XCTAssertTrue(renders.fire(patch.events?[event] ?? -1, with: payload), "\(event) is heard")
        return renders.revisit(changed: Renderer.shared.pendingChanges).child("c")
    }

    // MARK: - Declared

    /// A state is data on the control - its name, its group and its values - and nothing is laid out for it;
    /// written twice, the second writing stands where the first did.
    func testAStateIsDataAndTheSecondWritingWins() {
        var node = Toggle().kind(.switch)
            .controlState(.on) { $0.background(.green) }
            .controlState(.off) { $0.background(.gray) }
            .controlState(.on) { $0.background(.blue) }
            .node
        node.materialize()

        XCTAssertEqual(node.controlStates.map(\.key.name), ["On", "Off"])
        XCTAssertEqual(node.controlStates.first?.setters["background"], blue)
        XCTAssertTrue(node.children.isEmpty)
    }

    /// A control's state is written over its style's of the same name one setter at a time, and a state the style
    /// never mentioned joins after the style's.
    func testAControlsStatesAreWrittenOverItsStyles() {
        let sheet = StyleSheet {
            Style<Toggle>().controlState(.disabled) { $0.opacity(0.5).background(.gray) }
        }
        let node = styled(
            Toggle().kind(.switch)
                .controlState(.disabled) { $0.background(.blue) }
                .controlState(.on) { $0.background(.green) }
                .node,
            with: sheet)

        XCTAssertEqual(node.controlStates, [
            DeclaredState(key: InternedName("Disabled"), setters: ["opacity": .number(0.5), "background": blue]),
            DeclaredState(key: InternedName("On"), setters: ["background": green]),
        ])
    }

    // MARK: - Resolved

    /// No state crosses: a control arrives with the values of the states it is in, and one it is not in says
    /// nothing.
    func testAControlArrivesWithTheValuesOfTheStatesItIsIn() {
        func control(_ enabled: Bool) -> Node {
            Button("Save").isEnabled(enabled).controlState(.disabled) { $0.background(.gray) }.id("c").node
        }

        let enabled = render(Renders(), control(true))
        XCTAssertNil(enabled?.properties["background"])
        XCTAssertTrue(enabled?.children.isEmpty ?? false, "no state crosses")

        XCTAssertEqual(render(Renders(), control(false))?.properties["background"], gray)
    }

    /// Leaving a state gives the control its own values back, and a value only the state set is cleared.
    func testLeavingAStateGivesTheControlItsOwnValuesBack() {
        func control(_ enabled: Bool) -> Node {
            Button("Save")
                .background(.blue)
                .isEnabled(enabled)
                .controlState(.disabled) { $0.background(.gray).opacity(0.5) }
                .id("c")
                .node
        }
        let renders = Renders()
        let disabled = render(renders, control(false))
        XCTAssertEqual(disabled?.properties["background"], gray)
        XCTAssertEqual(disabled?.properties["opacity"], .number(0.5))

        let enabled = render(renders, control(true))
        XCTAssertEqual(enabled?.properties["background"], blue)
        XCTAssertEqual(enabled?.cleared, ["opacity"])
    }

    /// Every state that holds shows at once, the first in precedence winning a value two set: a disabled switch
    /// that is on shows Disabled's values, and On's where Disabled sets none.
    func testEveryStateThatHoldsShowsTheFirstWinningAValue() {
        let patch = render(Renders(), Toggle(true).kind(.switch)
            .isEnabled(false)
            .controlState(.on) { $0.background(.green).translationX(4) }
            .controlState(.disabled) { $0.opacity(0.5).background(.gray) }
            .id("c")
            .node)

        XCTAssertEqual(patch?.properties["opacity"], .number(0.5))
        XCTAssertEqual(patch?.properties["background"], gray, "Disabled before On")
        XCTAssertEqual(patch?.properties["translationX"], .number(4), "and On's own")
    }

    /// A state the value follows follows the value the control is bound to: a switch turned on enters On, the
    /// element described again alone.
    func testAStateFollowsTheValueItsControlIsBoundTo() {
        let on = State(wrappedValue: false)
        let renders = Renders()
        let toggle = Toggle(on.projectedValue).kind(.switch).controlState(.on) { $0.background(.green) }.id("c")
        let first = render(renders, toggle.node)
        XCTAssertNil(first?.properties["background"])

        Renderer.shared.clearInvalidation()
        on.wrappedValue = true
        let turned = renders.revisit(changed: Renderer.shared.pendingChanges).child("c")
        XCTAssertEqual(turned?.properties["background"], green)
    }

    /// A check box says which way it is as a switch does: Off while it is not on, On once it is.
    func testACheckBoxIsOffUntilItIsOn() {
        let on = State(wrappedValue: false)
        let renders = Renders()
        let first = render(renders, Toggle("Remember", isOn: on.projectedValue).kind(.checkbox)
            .controlState(.off) { $0.background(.gray) }
            .controlState(.on) { $0.background(.green) }
            .id("c").node)
        XCTAssertEqual(first?.properties["background"], gray)

        Renderer.shared.clearInvalidation()
        on.wrappedValue = true
        XCTAssertEqual(
            renders.revisit(changed: Renderer.shared.pendingChanges).child("c")?.properties["background"], green)
    }

    /// The user's turn of a bound switch, as the host reports it, enters On the same way.
    func testTheUsersTurnEntersTheStateItFollows() throws {
        let on = State(wrappedValue: false)
        let renders = Renders()
        let toggle = Toggle(on.projectedValue).kind(.switch).controlState(.on) { $0.background(.green) }.id("c")
        let first = try XCTUnwrap(render(renders, toggle.node))
        let binding = try XCTUnwrap(first.driven?.attachments["isOn"], "isOn is carried")

        Renderer.shared.clearInvalidation()
        XCTAssertTrue(Renderer.shared.hostReported(.lanes([1]), through: binding, origin: .user))
        let turned = renders.revisit(changed: Renderer.shared.pendingChanges).child("c")
        XCTAssertEqual(turned?.properties["background"], green)
    }

    // MARK: - What the user does

    /// A pressed state hears the button's press and release and nothing more; a press describes the button again
    /// in its pressed look, and the release gives its own back.
    func testAPressDescribesTheButtonAgainInItsPressedLook() throws {
        let renders = Renders()
        let button = try XCTUnwrap(render(renders, Button("Save").controlState(.pressed) { $0.background(.green) }.id("c").node))
        XCTAssertEqual(button.eventNames, ["pressed", "released"])

        XCTAssertEqual(fire(renders, button, "pressed")?.properties["background"], green)
        XCTAssertEqual(fire(renders, button, "released")?.cleared, ["background"])
    }

    /// Any view the user taps is pressed as a button is: its pressed state hears the press and the release, and
    /// lights its look while the press stands over it.
    func testAViewTheUserTapsIsPressedAsAButton() throws {
        let renders = Renders()
        let row = try XCTUnwrap(render(renders, ZStack { Text("Row") }
            .onTapped {}
            .controlState(.pressed) { $0.background(.green) }
            .id("c")
            .node))
        XCTAssertEqual(row.eventNames, ["pressed", "released", "tapped"])

        XCTAssertEqual(fire(renders, row, "pressed")?.properties["background"], green)
        XCTAssertEqual(fire(renders, row, "released")?.cleared, ["background"])
    }

    /// The first state that holds by precedence wins: Disabled before Pressed, Hovered before Focused, and
    /// Normal's values show where none holds.
    func testTheFirstStateThatHoldsWinsAValue() throws {
        let renders = Renders()
        let lamp = try XCTUnwrap(render(renders, Button("Lamp")
            .controlState(.normal) { $0.opacity(1) }
            .controlState(.focused) { $0.opacity(0.9) }
            .controlState(.hovered) { $0.opacity(0.8) }
            .id("c")
            .node))
        XCTAssertEqual(lamp.properties["opacity"], .number(1))
        XCTAssertEqual(lamp.eventNames, ["isFocusedChanged", "pointerEntered", "pointerExited"])

        XCTAssertEqual(fire(renders, lamp, "isFocusedChanged", [.bool(true)])?.properties["opacity"], .number(0.9))
        XCTAssertEqual(fire(renders, lamp, "pointerEntered")?.properties["opacity"], .number(0.8), "over the focus")
        XCTAssertEqual(fire(renders, lamp, "pointerExited")?.properties["opacity"], .number(0.9))
        XCTAssertEqual(fire(renders, lamp, "isFocusedChanged", [.bool(false)])?.properties["opacity"], .number(1))

        let disabled = try XCTUnwrap(render(Renders(), Button("Save")
            .isEnabled(false)
            .controlState(.pressed) { $0.background(.green) }
            .controlState(.disabled) { $0.background(.gray) }
            .id("c")
            .node))
        XCTAssertEqual(disabled.properties["background"], gray, "disabled before pressed")
    }

    /// A toggle's button on and under the pointer wears Hovered's values over On's - the order styles.md names - and
    /// On's again as the pointer leaves: a panel tool's faint ground over the fill a style gives it while on.
    func testHoveredComesBeforeOn() throws {
        let renders = Renders()
        let fill = Color(hex: 0x0000FF)
        let faint = Color(hex: 0x000000, opacity: 0.06)
        let lock = try XCTUnwrap(render(renders, Toggle("Lock", isOn: true).kind(.button)
            .controlState(.on) { $0.background(fill) }
            .controlState(.hovered) { $0.background(faint) }
            .id("c")
            .node))
        XCTAssertEqual(lock.properties["background"], Material.color(fill).memberValue, "on")
        XCTAssertEqual(fire(renders, lock, "pointerEntered")?.properties["background"], Material.color(faint).memberValue,
                       "hovered over on")
        XCTAssertEqual(fire(renders, lock, "pointerExited")?.properties["background"], Material.color(fill).memberValue,
                       "on again")
    }

    // MARK: - Heard

    /// `.onControlStateChanged` runs after the render that entered a state, never for the state the control arrives
    /// in; naming none hears every state, Normal included.
    func testAStateEnteredIsHeardAfterItsRender() throws {
        let renders = Renders()
        var heard: [String] = []
        let button = try XCTUnwrap(render(renders, Button("Save")
            .controlState(.pressed) { $0.background(.green) }
            .onControlStateChanged { heard.append($0.name) }
            .id("c")
            .node))
        XCTAssertEqual(heard, [], "not for the state it arrives in")

        _ = fire(renders, button, "pressed")
        _ = fire(renders, button, "released")
        XCTAssertEqual(heard, ["Pressed", "Normal"])
    }

    /// An element made again - another kind of control under the same identity - takes nothing of the hand on the
    /// one before it: pressed there, it arrives at rest.
    func testAnElementMadeAgainTakesNothingOfTheHandBeforeIt() throws {
        let renders = Renders()
        let button = try XCTUnwrap(render(renders, Button("Save")
            .controlState(.pressed) { $0.opacity(0.5) }
            .id("c")
            .node))
        _ = fire(renders, button, "pressed")

        let made = try XCTUnwrap(render(renders, Text("Save")
            .controlState(.pressed) { $0.opacity(0.5) }
            .id("c")
            .node))
        XCTAssertTrue(made.replace, "another kind of control is made again")
        XCTAssertNil(made.properties["opacity"], "it arrives pressed by a hand that pressed another control")
    }

    /// A button made again for its menu takes nothing of the hand on the one before it: pressed there, it arrives at
    /// rest.
    func testAButtonMadeAgainForItsMenuTakesNothingOfTheHand() throws {
        let renders = Renders()
        let button = try XCTUnwrap(render(renders, Button("Save")
            .controlState(.pressed) { $0.opacity(0.5) }
            .id("c")
            .node))
        _ = fire(renders, button, "pressed")

        let made = try XCTUnwrap(render(renders, Button("Save")
            .controlState(.pressed) { $0.opacity(0.5) }
            .menu { Button("Mail") }
            .id("c")
            .node))
        XCTAssertTrue(made.replace, "a button that opens a menu is made again")
        XCTAssertNil(made.properties["opacity"], "it arrives pressed by a hand that pressed the button before")
    }

    /// An element made again - another kind of control under the same identity - arrives in its state, so a
    /// listener hears nothing of it, even where the state is not the one the element before stood in.
    func testAnElementMadeAgainArrivesInItsStateUnheard() throws {
        let renders = Renders()
        var heard: [String] = []
        _ = try XCTUnwrap(render(renders, Button("Save")
            .controlState(.disabled) { $0.opacity(0.5) }
            .onControlStateChanged { heard.append($0.name) }
            .id("c")
            .node))

        let made = try XCTUnwrap(render(renders, Text("Save")
            .isEnabled(false)
            .controlState(.disabled) { $0.opacity(0.5) }
            .onControlStateChanged { heard.append($0.name) }
            .id("c")
            .node))
        XCTAssertTrue(made.replace, "another kind of control is made again")
        XCTAssertEqual(heard, [], "heard the state the element arrives in")
    }

    /// Naming states declares them without changing the look, and only they are heard - as the typed state.
    func testAListenerDeclaresTheStatesItNamesAndHearsOnlyThem() throws {
        let node = Button("Save").onControlStateChanged([.pressed]) { _ in }.node
        XCTAssertEqual(node.declaredStates, [InternedName("Pressed")])

        let renders = Renders()
        var heard: [String] = []
        let button = try XCTUnwrap(render(renders, Button("Save")
            .onControlStateChanged([.pressed]) { heard.append($0 == .pressed ? "pressed" : $0.name) }
            .id("c")
            .node))

        _ = fire(renders, button, "pressed")
        _ = fire(renders, button, "released")
        XCTAssertEqual(heard, ["pressed"])
    }

    /// A style's states are the control's: its pressed look shows on a press, and declaring the state to hear it
    /// keeps that look.
    func testAStylesStateShowsAndHearingItKeepsItsLook() throws {
        let sheet = StyleSheet { Style<Button>().controlState(.pressed) { $0.background(.green) } }
        let renders = Renders()
        var heard: [String] = []
        let button = try XCTUnwrap(renders.render(
            stack([Button("Save").onControlStateChanged([.pressed]) { heard.append($0.name) }.id("c").node], id: "root"),
            styles: sheet).child("c"))

        Renderer.shared.clearInvalidation()
        XCTAssertTrue(renders.fire(button.events?["pressed"] ?? -1))
        let pressed = renders.revisit(changed: Renderer.shared.pendingChanges).child("c")
        XCTAssertEqual(pressed?.properties["background"], green)
        XCTAssertEqual(heard, ["Pressed"])
    }
    // MARK: - The facts a state follows, as the host shows them

    /// A control whose enablement is bound is in Disabled while the state says so - at its arrival and as the state
    /// is written - as the host shows it disabled.
    func testABoundEnablementPutsTheControlInDisabled() {
        let enabled = State(wrappedValue: false)
        let renders = Renders()
        let first = render(renders, Button("Save").isEnabled(enabled.projectedValue)
            .controlState(.disabled) { $0.background(.gray) }.id("c").node)
        XCTAssertEqual(first?.properties["background"], gray, "disabled at its arrival")

        Renderer.shared.clearInvalidation()
        enabled.wrappedValue = true
        XCTAssertEqual(renders.revisit(changed: Renderer.shared.pendingChanges).child("c")?.clearedProperties.contains("background"), true)

        Renderer.shared.clearInvalidation()
        enabled.wrappedValue = false
        XCTAssertEqual(
            renders.revisit(changed: Renderer.shared.pendingChanges).child("c")?.properties["background"], gray)
    }

    /// A value stated after the bound one decides the control's state, as the host shows it: the later modifier
    /// wins, and the state no longer binds the control.
    func testAValueStatedAfterTheBoundOneDecidesItsState() {
        let on = State(wrappedValue: true)
        let stated = render(Renders(), Toggle(on.projectedValue).kind(.switch).isOn(false)
            .controlState(.on) { $0.background(.green) }.id("c").node)
        XCTAssertNil(stated?.properties["background"], "the stated value, off")
    }

    /// A control in a disabled branch is in Disabled, as the host shows it: at its arrival, and as the branch turns
    /// - a view of its own carried whole inside it included.
    func testADisabledBranchPutsItsControlsInDisabled() {
        let arrived = Renders().render(VStack {
            Button("Save").controlState(.disabled) { $0.background(.gray) }.id("c")
        }.isEnabled(false).node)
        XCTAssertEqual(arrived.child("c")?.properties["background"], gray, "disabled by the branch at its arrival")

        let enabled = State(wrappedValue: true)
        let renders = Renders()
        let button = { (patch: HostPatch) in patch.subtree.first { $0.type == .button } }
        let first = renders.render(Branch(enabled: enabled).node)
        XCTAssertNil(button(first)?.properties["background"])

        Renderer.shared.clearInvalidation()
        enabled.wrappedValue = false
        XCTAssertEqual(button(renders.revisit(changed: Renderer.shared.pendingChanges))?.properties["background"], gray)

        Renderer.shared.clearInvalidation()
        enabled.wrappedValue = true
        XCTAssertEqual(button(renders.revisit(changed: Renderer.shared.pendingChanges))?.clearedProperties.contains("background"), true)
    }

    /// A branch whose enablement is bound puts its controls in Disabled as the state is written.
    func testABoundBranchPutsItsControlsInDisabled() {
        let enabled = State(wrappedValue: true)
        let renders = Renders()
        _ = renders.render(VStack {
            Button("Save").controlState(.disabled) { $0.background(.gray) }.id("c")
        }.isEnabled(enabled.projectedValue).node)

        Renderer.shared.clearInvalidation()
        enabled.wrappedValue = false
        let patch = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(patch.subtree.first { $0.type == .button }?.properties["background"], gray)
    }

    /// A branch bound to another state is described again with it: its controls follow the state bound now - in
    /// the render that changed it, and as it is written after - a view carried whole inside included.
    func testABranchBoundToAnotherStateFollowsThatState() {
        let button = { (patch: HostPatch) in patch.subtree.first { $0.type == .button } }
        let branch = { (enabled: State<Bool>) in VStack { LockedRow().id("row") }.isEnabled(enabled.projectedValue).node }

        let (a, off) = (State(wrappedValue: true), State(wrappedValue: false))
        let renders = Renders()
        renders.render(branch(a))
        XCTAssertEqual(
            button(renders.render(branch(off)))?.properties["background"], gray, "the state bound now says off")

        let (b, c) = (State(wrappedValue: true), State(wrappedValue: true))
        let again = Renders()
        again.render(branch(b))
        again.render(branch(c))
        Renderer.shared.clearInvalidation()
        c.wrappedValue = false
        XCTAssertEqual(button(again.revisit(changed: Renderer.shared.pendingChanges))?.properties["background"], gray,
                       "a write to the state bound now")
    }

    /// THE HAND TAKING A VIEW BY ITS DRAG PUTS IT IN DRAGGING, after the press it began with and before its
    /// pressed look; let go, it is back in Normal - one word for each, and no word for the hand's moves.
    func testAViewTheHandTakesIsDraggingAfterItsPress() throws {
        var heard: [String] = []
        let renders = Renders()
        let card = try XCTUnwrap(render(renders, Rectangle()
            .interaction(.drag(.all, begins: .longPress))
            .controlState(.dragging) { $0.scale(1.18) }
            .controlState(.pressed) { $0.opacity(0.9) }
            .onControlStateChanged { heard.append($0.name) }
            .id("c").node))
        XCTAssertEqual(card.eventNames, ["heldChanged", "pressed", "released"])

        XCTAssertEqual(fire(renders, card, "pressed")?.properties["opacity"], .number(0.9))
        Renderer.shared.clearInvalidation()
        XCTAssertTrue(renders.fire(card.events?["released"] ?? -1))
        XCTAssertTrue(renders.fire(card.events?["heldChanged"] ?? -1, with: [.bool(true)]))
        let taken = renders.revisit(changed: Renderer.shared.pendingChanges).child("c")
        XCTAssertEqual(taken?.properties["scale"], .number(1.18), "held by the hand")
        XCTAssertEqual(taken?.cleared, ["opacity"], "no longer pressed")
        XCTAssertEqual(fire(renders, card, "heldChanged", [.bool(false)])?.cleared, ["scale"], "let go")

        XCTAssertEqual(heard, ["Pressed", "Dragging", "Normal"])
    }

    /// DISABLED COMES BEFORE DRAGGING: a view held by the hand as it is disabled shows Disabled's value where both
    /// set one.
    func testDisabledComesBeforeDragging() throws {
        let enabled = State(wrappedValue: true)
        let renders = Renders()
        let card = try XCTUnwrap(render(renders, Rectangle()
            .isEnabled(enabled.projectedValue)
            .interaction(.drag(.all))
            .controlState(.dragging) { $0.scale(1.18) }
            .controlState(.disabled) { $0.scale(1) }
            .id("c").node))

        XCTAssertEqual(fire(renders, card, "heldChanged", [.bool(true)])?.properties["scale"], .number(1.18))
        Renderer.shared.clearInvalidation()
        enabled.wrappedValue = false
        let disabled = renders.revisit(changed: Renderer.shared.pendingChanges).child("c")
        XCTAssertEqual(disabled?.properties["scale"], .number(1), "Disabled's value wins")
    }

    /// A BUTTON MOUNTED DISABLED ARRIVES IN ITS DISABLED LOOK AND IS HEARD ENTERING NOTHING: the state it arrives
    /// in is no change.
    func testAButtonMountedDisabledIsHeardEnteringNothing() throws {
        var heard: [String] = []
        let button = try XCTUnwrap(render(Renders(), Button("Save")
            .isEnabled(false)
            .controlState(.disabled) { $0.opacity(0.5) }
            .onControlStateChanged { heard.append($0.name) }
            .id("c").node))

        XCTAssertEqual(button.properties["opacity"], .number(0.5))
        XCTAssertEqual(heard, [])
    }

    /// A SWITCH'S ON, CHANGED UNDER DISABLED, MOVES ITS LOOK WITH NO WORD: Disabled stays the state it is in, and
    /// On's value goes as the switch is turned off.
    func testASwitchTurnedOffUnderDisabledLosesOnsLookUnheard() throws {
        let isOn = State(wrappedValue: true)
        var heard: [String] = []
        let renders = Renders()
        let toggle = try XCTUnwrap(render(renders, Toggle("Wi-Fi", isOn: isOn.projectedValue).kind(.switch)
            .isEnabled(false)
            .controlState(.disabled) { $0.opacity(0.5) }
            .controlState(.on) { $0.background(.green) }
            .onControlStateChanged { heard.append($0.name) }
            .id("c").node))
        XCTAssertEqual(toggle.properties["opacity"], .number(0.5))
        XCTAssertEqual(toggle.properties["background"], green, "On's value where Disabled sets none")

        Renderer.shared.clearInvalidation()
        isOn.wrappedValue = false
        let off = renders.revisit(changed: Renderer.shared.pendingChanges).child("c")
        XCTAssertEqual(off?.cleared, ["background"], "On's look gone")
        XCTAssertEqual(heard, [], "Disabled stood throughout: no word")
    }

    /// A STATE ONLY A LISTENER NAMES IS HEARD, NEVER SHOWN: whatever the user does, a control with the listener shows
    /// what it shows without it - Normal's values while no state with values holds, Hovered's under a Pressed only
    /// heard - and a state written with no values changes nothing either.
    func testAStateOnlyAListenerNamesIsHeardNeverShown() throws {
        let doing: [EventKey] = [.pointerEntered, .pressed, .released, .pointerExited, .pressed, .released]

        /// What `control` shows before the user does anything and after each step, its handlers as first rendered.
        func looks(_ control: Node) throws -> [[PropertyKey: MemberValue]] {
            let renders = Renders()
            let first = try XCTUnwrap(render(renders, control))
            var shown = first.properties
            var seen = [shown]
            for event in doing {
                if let id = first.events?[event] {
                    Renderer.shared.clearInvalidation()
                    XCTAssertTrue(renders.fire(id))
                    let next = renders.revisit(changed: Renderer.shared.pendingChanges).child("c")
                    for name in next?.cleared ?? [] { shown[name] = nil }
                    shown.merge(next?.properties ?? [:]) { _, new in new }
                }
                seen.append(shown)
            }
            return seen
        }

        var heard: [String] = []
        let plain = Button("Save").controlState(.normal) { $0.opacity(0.9) }.controlState(.hovered) { $0.opacity(0.8) }
        XCTAssertEqual(
            try looks(plain.onControlStateChanged([.pressed]) { heard.append($0.name) }.id("c").node),
            try looks(plain.id("c").node))
        XCTAssertEqual(heard, ["Pressed", "Pressed"], "Pressed heard")

        let quiet = Button("Save").controlState(.normal) { $0.opacity(0.9) }.controlState(.pressed) { $0 }
        let bare = try looks(quiet.id("c").node)
        XCTAssertEqual(try looks(quiet.onControlStateChanged([.pressed]) { _ in }.id("c").node), bare)
        XCTAssertEqual(bare[2]["opacity"], .number(0.9), "a Pressed with no values leaves Normal's")
    }

    /// A STATE WRITTEN WITH NO VALUES OVER A STYLE'S WITH VALUES shows the style's: a control declaring `.hovered` to
    /// hear it keeps what its style paints there.
    func testAnEmptyStateOverAStylesShowsTheStyles() throws {
        let sheet = StyleSheet { Style<Button>().controlState(.hovered) { $0.background(.green) } }
        let renders = Renders()
        let button = try XCTUnwrap(renders.render(
            stack([Button("Save").controlState(.normal) { $0.opacity(0.9) }.controlState(.hovered).id("c").node],
                  id: "root"),
            styles: sheet).child("c"))

        let hovered = fire(renders, button, .pointerEntered)
        XCTAssertEqual(hovered?.properties["background"], green)
        XCTAssertEqual(hovered?.cleared, ["opacity"], "Hovered's look, Normal's gone")
    }

    /// LET GO UNDER THE POINTER, A PRESSED BUTTON IS BACK IN HOVERED, and is heard so.
    func testAPressLetGoUnderThePointerIsHoveredAgain() throws {
        var heard: [String] = []
        let renders = Renders()
        let button = try XCTUnwrap(render(renders, Button("Save")
            .controlState(.hovered) { $0.opacity(0.8) }
            .controlState(.pressed) { $0.opacity(0.6) }
            .onControlStateChanged { heard.append($0.name) }
            .id("c").node))

        XCTAssertEqual(fire(renders, button, "pointerEntered")?.properties["opacity"], .number(0.8))
        XCTAssertEqual(fire(renders, button, "pressed")?.properties["opacity"], .number(0.6))
        XCTAssertEqual(
            fire(renders, button, "released")?.properties["opacity"], .number(0.8), "the pointer's look again")
        XCTAssertEqual(heard, ["Hovered", "Pressed", "Hovered"])
    }

    // MARK: - What a state's change builds

    /// A PRESS BUILDS NO BODY: the view that returned the button reads nothing the press moves, so a press and its
    /// release describe the button alone - not its body, not the page around it, not the content a stack in it runs.
    func testAPressBuildsNoBodyAroundTheButton() throws {
        Builds.reset()
        let renders = Renders()
        let page = renders.render(stack([Badge().node, BareBadge().node, Sibling().node], id: "root"))
        XCTAssertEqual(Builds.counts, Builds.Counts(badge: 2, content: 1, sibling: 1))

        let buttons = page.subtree.filter { $0.type == .button }
        XCTAssertEqual(buttons.count, 2)
        for button in buttons {
            Renderer.shared.clearInvalidation()
            XCTAssertTrue(renders.fire(button.events?["pressed"] ?? -1))
            let pressed = renders.revisit(changed: Renderer.shared.pendingChanges)
            XCTAssertEqual(pressed.subtree.first { $0.properties["opacity"] != nil }?.id, button.id, "the press shows")
            Renderer.shared.clearInvalidation()
            XCTAssertTrue(renders.fire(button.events?["released"] ?? -1))
            _ = renders.revisit(changed: Renderer.shared.pendingChanges)
        }

        XCTAssertEqual(Builds.counts, Builds.Counts(badge: 2, content: 1, sibling: 1), "a body was built for a press")
    }

    /// A PRESS ON A BUTTON WHOSE STYLE ALONE GIVES IT A PRESSED LOOK BUILDS NO BODY either: the states a style
    /// gives are known only as the style is applied, and the button is described again from itself all the same.
    func testAPressOnAStylesStateBuildsNoBody() throws {
        Builds.reset()
        let sheet = StyleSheet { Style<Button>().controlState(.pressed) { $0.opacity(0.5) } }
        let renders = Renders()
        let page = renders.render(stack([PlainBadge().node, Sibling().node], id: "root"), styles: sheet)
        let button = try XCTUnwrap(page.first(.button))

        Renderer.shared.clearInvalidation()
        XCTAssertTrue(renders.fire(button.events?["pressed"] ?? -1))
        let pressed = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(pressed.first(.button)?.properties["opacity"], .number(0.5), "the style's press shows")

        XCTAssertEqual(Builds.counts, Builds.Counts(badge: 1, content: 0, sibling: 1), "a body was built for a press")
    }

    /// A CONTAINER WITH A STATE, WHOSE CONTENT READS A STATE, RUNS ITS CONTENT AGAIN FOR A WRITE and builds no body:
    /// the view that returned it is not built, and the new words show.
    func testAContainersContentReadsAStateWithNoBodyBuilt() throws {
        Builds.reset()
        let label = State(wrappedValue: "one")
        let renders = Renders()
        _ = renders.render(stack([Holder(label: label).node, Sibling().node], id: "root"))
        XCTAssertEqual(Builds.counts, Builds.Counts(badge: 1, content: 1, sibling: 1))

        Renderer.shared.clearInvalidation()
        label.wrappedValue = "two"
        let written = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(written.first(.text)?.properties["text"], .string("two"), "the content ran again")
        XCTAssertEqual(Builds.counts, Builds.Counts(badge: 1, content: 2, sibling: 1), "a body was built for a write")
    }

    /// A BOUND ENABLEMENT'S WRITE BUILDS NO BODY that only handed the binding on: the button is described again
    /// in its disabled look, and the view that returned it is not built.
    func testABoundEnablementsWriteBuildsNoBodyThatHandedItOn() throws {
        Builds.reset()
        let enabled = State(wrappedValue: true)
        let renders = Renders()
        _ = renders.render(stack([Gate(enabled: enabled.projectedValue).node, Sibling().node], id: "root"))
        XCTAssertEqual(Builds.counts, Builds.Counts(badge: 1, content: 0, sibling: 1))

        Renderer.shared.clearInvalidation()
        enabled.wrappedValue = false
        let off = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(off.first(.button)?.properties["opacity"], .number(0.5), "the disabled look shows")
        enabled.wrappedValue = true
        _ = renders.revisit(changed: Renderer.shared.pendingChanges)

        XCTAssertEqual(Builds.counts, Builds.Counts(badge: 1, content: 0, sibling: 1), "a body was built for a write")
    }

    /// A control with no state that follows its enablement reads nothing of a bound one: a write to it is the
    /// host's alone, and nothing is described again.
    func testABoundEnablementNoStateFollowsIsReadByNobody() {
        let enabled = State(wrappedValue: true)
        _ = render(Renders(), Button("Save").isEnabled(enabled.projectedValue)
            .controlState(.pressed) { $0.background(.gray) }.id("c").node)

        Renderer.shared.clearInvalidation()
        enabled.wrappedValue = false
        XCTAssertFalse(Renderer.shared.needsRender, "nobody reads it")
    }
}

/// A branch whose enablement a state decides, holding a view of its own whose inputs never change.
private struct Branch: View {
    let enabled: State<Bool>

    var body: some View {
        VStack { LockedRow().id("row") }.isEnabled(enabled.wrappedValue)
    }
}

/// A button with a look of its own while disabled, and no inputs: carried whole while nothing it reads moves.
private struct LockedRow: View {
    var body: some View {
        Button("Save").controlState(.disabled) { $0.background(.gray) }.id("c")
    }
}

/// How many times each view of the build trials was built.
@MainActor
private enum Builds {
    struct Counts: Equatable {
        var badge = 0
        var content = 0
        var sibling = 0
    }

    static var counts = Counts()

    static func reset() { counts = Counts() }
}

/// A view that returns a stack holding a button with a pressed look, and reads nothing.
private struct Badge: View {
    var body: some View {
        let _ = Builds.counts.badge += 1
        VStack {
            let _ = Builds.counts.content += 1
            Button("Save").controlState(.pressed) { $0.opacity(0.5) }.id("c")
        }
    }
}

/// A view that returns a button with a pressed look as its own root, and reads nothing.
private struct BareBadge: View {
    var body: some View {
        let _ = Builds.counts.badge += 1
        Button("Open").controlState(.pressed) { $0.opacity(0.5) }.id("bare")
    }
}

/// A view that returns a button saying nothing of its states - its style says them - and reads nothing.
private struct PlainBadge: View {
    var body: some View {
        let _ = Builds.counts.badge += 1
        Button("Plain").id("plain")
    }
}

/// A view that returns a tappable stack with a pressed look, whose content reads `label`; the view reads nothing.
private struct Holder: View {
    let label: State<String>

    var body: some View {
        let _ = Builds.counts.badge += 1
        ZStack {
            let _ = Builds.counts.content += 1
            Text(label.wrappedValue)
        }
        .onTapped {}
        .controlState(.pressed) { $0.opacity(0.5) }
    }
}

/// A view that hands its button a binding of its enablement, and reads nothing.
private struct Gate: View {
    let enabled: Binding<Bool>

    var body: some View {
        let _ = Builds.counts.badge += 1
        Button("Save").isEnabled(enabled).controlState(.disabled) { $0.opacity(0.5) }.id("c")
    }
}

/// A view beside them.
private struct Sibling: View {
    var body: some View {
        let _ = Builds.counts.sibling += 1
        Text("beside")
    }
}
