// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// Every initializer taking content stands it, and the control says all it says without it.
/// Design: docs/design/views/controls.md#a-controls-own-content
@MainActor
final class ControlContentFormsTests: XCTestCase {
    @ViewBuilder private static func row() -> some View {
        HStack {
            Text("Row")
            Spacer()
        }
    }

    /// What `control` says first, alone on a page.
    private func shown(_ control: some View, _ type: NodeType) throws -> HostPatch {
        let page = Renders().settled(VStack { control }.node)
        return try XCTUnwrap(page.subtree.first { $0.type == type })
    }

    /// `holding` stands content, and says every value, state and event `plain` says.
    private func check(_ form: String, _ type: NodeType, _ plain: some View, _ holding: some View) throws {
        let (bare, held) = (try shown(plain, type), try shown(holding, type))
        XCTAssertFalse(bare.subtree.contains { $0.type == .controlContent }, form)
        XCTAssertTrue(held.subtree.contains { $0.type == .controlContent }, "\(form): its content stands")

        for (key, value) in bare.properties {
            XCTAssertEqual(held.properties[key], value, "\(form): \(key.name) as without content")
        }
        for (key, attachment) in bare.driven?.attachments ?? [:] {
            XCTAssertEqual(held.driven?.attachments[key]?.state, attachment.state, "\(form): \(key.name) from its state")
        }
        guard case .replace(let heard)? = bare.events else { return }

        for event in heard.keys {
            XCTAssertNotNil(held.events?[event], "\(form): \(event.name) is heard")
        }
    }

    /// A CONTENT ADDS ITS SLOT AND TAKES NOTHING AWAY, in every form of a button, a link and a toggle: the action,
    /// the words written or carried from a state, the address and the value stay the control's own.
    func testAContentAddsItsSlotAndTakesNothingAwayInEveryForm() throws {
        let (words, address, on) = (State(wrappedValue: "Row"), State(wrappedValue: "https://stateui.dev"), State(wrappedValue: true))
        let (title, place, value, gate) = (words.projectedValue, address.projectedValue, on.projectedValue, Gate(.ignoreWhileRunning))

        try check("a button", .button, Button("Row", action: {}), Button("Row", action: {}) { Text("Row") })
        try check("a button with a policy", .button, Button("Row", policy: .ignoreWhileRunning) {},
                  Button("Row", policy: .ignoreWhileRunning) {} content: { Text("Row") })
        try check("a button through a gate", .button, Button("Row", policy: .through(gate)) {}, Button("Row", policy: .through(gate)) {} content: { Text("Row") })
        try check("a button of a state's words", .button, Button(title, action: {}), Button(title, action: {}) { Text(title) })
        try check("a button of a state's words with a policy", .button, Button(title, policy: .ignoreWhileRunning) {},
                  Button(title, policy: .ignoreWhileRunning) {} content: { Text(title) })
        try check("a button of a state's words through a gate", .button, Button(title, policy: .through(gate)) {},
                  Button(title, policy: .through(gate)) {} content: { Text(title) })

        try check("a link", .button, Link("Row", address: "https://stateui.dev"), Link("Row", address: "https://stateui.dev") { Text("Row") })
        try check("a link of a state's address", .button, Link("Row", address: place), Link("Row", address: place) { Text("Row") })
        try check("a link of a state's words", .button, Link(title, address: "https://stateui.dev"),
                  Link(title, address: "https://stateui.dev") { Text(title) })
        try check("a link of a state's words and address", .button, Link(title, address: place), Link(title, address: place) { Text(title) })

        try check("a toggle", .toggle, Toggle("Row", isOn: true), Toggle("Row", isOn: true) { Text("Row") })
        try check("a toggle of a state's value", .toggle, Toggle("Row", isOn: value), Toggle("Row", isOn: value) { Text("Row") })
        try check("a toggle of a state's words", .toggle, Toggle(title, isOn: true), Toggle(title, isOn: true) { Text(title) })
        try check("a toggle of a state's words and value", .toggle, Toggle(title, isOn: value), Toggle(title, isOn: value) { Text(title) })
    }

    /// A CONTENT WRITTEN ONCE IS TAKEN BY NAME, in every form.
    func testAContentIsTakenByName() throws {
        let (gate, on) = (Gate(.ignoreWhileRunning), State(wrappedValue: false))
        try check("a button", .button, Button("Row", action: {}), Button("Row", action: {}, content: Self.row))
        try check("a button with a policy", .button, Button("Row", policy: .ignoreWhileRunning) {},
                  Button("Row", policy: .ignoreWhileRunning, action: {}, content: Self.row))
        try check("a button through a gate", .button, Button("Row", policy: .through(gate)) {}, Button("Row", policy: .through(gate), action: {}, content: Self.row))
        try check("a link", .button, Link("Row", address: "https://stateui.dev"), Link("Row", address: "https://stateui.dev", content: Self.row))
        try check("a toggle", .toggle, Toggle("Row", isOn: on.projectedValue), Toggle("Row", isOn: on.projectedValue, content: Self.row))
    }
}
