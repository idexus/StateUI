// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A toggle's form is the control it is made as: another form makes it anew, keeping what it holds; the same form,
/// or none said, keeps the control the host made.
@MainActor
final class ToggleTests: XCTestCase {
    private func toggle(_ kind: ToggleKind?, on: State<Bool>) -> Node {
        let made = Toggle("Wi-Fi", isOn: on.projectedValue).id("toggle")
        return VStack { if let kind { made.kind(kind) } else { made } }.node
    }

    func testAnotherFormMakesTheToggleAnewKeepingWhatItHolds() {
        let on = State(true)
        let renders = Renders()
        renders.render(toggle(.switch, on: on))

        let same = renders.render(toggle(.switch, on: on))
        XCTAssertNotEqual(same.subtree.first { $0.id == .named("toggle") }?.replace, true, "the same form, the same control")

        let other = renders.render(toggle(.checkbox, on: on))
        let remade = other.subtree.first { $0.id == .named("toggle") }
        XCTAssertEqual(remade?.replace, true, "a check box is another control than a switch")
        XCTAssertNotNil(remade?.driven?.attachments[ToggleElementContract.isOn.token]?.state, "the state it holds")
        XCTAssertEqual(remade?.properties[TextElementContract.text.token], .string("Wi-Fi"), "and its words")
        XCTAssertEqual(remade?.properties[ToggleContract.kind.token], ToggleKind.checkbox.memberValue)
    }

    /// A toggle says which way it is to its style, in either form: turned on, it enters On.
    func testAToggleSaysWhichWayItIsInEitherForm() {
        for form in [ToggleKind.switch, .checkbox] {
            let on = State(false)
            let renders = Renders()
            let toggle = Toggle(on.projectedValue).kind(form)
                .controlState(.on) { $0.background(.green) }
                .controlState(.off) { $0.background(.gray) }
                .id("toggle")
            let off = renders.render(VStack { toggle }.node).subtree.first { $0.id == .named("toggle") }
            let background = BackgroundElementContract.background.token
            XCTAssertEqual(off?.properties[background], Material.color(.gray).memberValue)

            Renderer.shared.clearInvalidation()
            on.wrappedValue = true
            let turned = renders.revisit(changed: Renderer.shared.pendingChanges).subtree
                .first { $0.id == .named("toggle") }
            XCTAssertEqual(turned?.properties[background], Material.color(.green).memberValue, "\(form) turned on")
        }
    }

    /// One style reaches every form of a toggle - a sheet's `Style<Toggle>()` answers a switch and a check box alike -
    /// and a look for one form is a named style the toggle wears.
    func testAStyleReachesEveryFormAndANamedOneTheToggleWearingIt() {
        let agreement = StyleKey<Toggle>("Agreement")
        let sheet = StyleSheet {
            Style<Toggle>().tint(.green)
            Style(agreement).tint(.red)
        }
        let tint = TintElementContract.tint.token

        for form in [ToggleKind.switch, .checkbox, .automatic] {
            XCTAssertEqual(sheet.style(for: Toggle(true).kind(form).node)?.properties[tint], Color.green.memberValue)
        }
        XCTAssertEqual(
            sheet.style(for: Toggle(true).kind(.checkbox).style(agreement).node)?.properties[tint], Color.red.memberValue,
            "the one form's look, worn by name")
    }

    /// The last of two forms said is the form.
    func testTheLastFormSaidIsTheForm() {
        let node = Toggle(true).kind(.switch).kind(.checkbox).node
        XCTAssertEqual(node.properties[ToggleContract.kind.token], ToggleKind.checkbox.memberValue)
    }

    func testNoFormSaidWritesNone() {
        let unsaid = Renders().render(toggle(nil, on: State(false))).subtree.first { $0.id == .named("toggle") }
        XCTAssertNil(unsaid?.properties[ToggleContract.kind.token], "the host's own form, nothing written")
    }
}
