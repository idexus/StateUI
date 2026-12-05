// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// Every spelling of a `Button` with an action - plain, under a policy, through a gate, its words from a state, with a
/// menu opened each way, in a menu and on a bar - hands the hosts the patch recorded below, so a change to how a
/// button's action is written that changes what a host is handed turns red here.
@MainActor
final class ButtonShapesTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// What a patch holds: each element's kind, who it is, its properties, the states it is handed and the events it
    /// raises.
    private func shape(_ patch: HostPatch) -> String {
        "\(patch.type.name) \(patch.id) \(patch.properties.sorted { $0.key.name < $1.key.name }.map { "\($0.key.name)=\($0.value)" }) "
            + "\((patch.driven?.attachments.keys.map(\.name) ?? []).sorted()) "
            + "\((patch.events?.keys.map(\.name) ?? []).sorted()) [\(patch.children.map(shape).joined(separator: ", "))]"
    }

    /// The trees every spelling stands in, by name.
    private var spellings: [(String, Node)] {
        let title = State(wrappedValue: "Save")
        let gate = Gate(.ignoreWhileRunning)
        return [
            ("an action", VStack { Button("Save") {} }.node),
            ("an action under a policy", VStack { Button("Save", policy: .ignoreWhileRunning) {} }.node),
            ("an action through a gate", VStack { Button("Save", gate: gate) {} }.node),
            ("words from a state", VStack { Button(title.projectedValue) {} }.node),
            ("modifiers on both sides", VStack {
                Button("Turn") {}.isEnabled(false).id("turn").accessibilityLabel("Turn the page")
            }.node),
            ("a menu opened as it says", VStack {
                Button("Export") {}.menu { Button("As text") {} }
            }.node),
            ("a split menu", VStack { Button("Export") {}.menu(.split) { Button("As text") {} } }.node),
            ("a menu on a long press", VStack {
                Button("Export") {}.menu(.longPress) { Button("As text") {} }
            }.node),
            ("in a context menu", Text("Row").contextMenu {
                Button("Copy") {}
                Button("Paste", policy: .ignoreWhileRunning) {}
            }.node),
            ("on a bar", VStack { Text("Page").toolbar(.top) { Button("Add") {} } }.node),
        ]
    }

    /// The shapes each spelling handed the hosts, recorded from the tree while an action was written `.onClicked`.
    private let recorded: [String: String] = [
        "an action":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [] [Button 2 ["TextElement.text=string(\"Save\")"] [] ["ClickElement.clicked"] []]"#,
        "an action under a policy":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [] [Button 2 ["TextElement.text=string(\"Save\")"] [] ["ClickElement.clicked"] []]"#,
        "an action through a gate":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [] [Button 2 ["TextElement.text=string(\"Save\")"] [] ["ClickElement.clicked"] []]"#,
        "words from a state":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [] [Button 2 [] ["TextElement.text"] ["ClickElement.clicked"] []]"#,
        "modifiers on both sides":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [] [Button "turn" ["EnabledElement.isEnabled=bool(false)", "TextElement.text=string(\"Turn\")", "VisualElement.accessibilityLabel=string(\"Turn the page\")"] [] ["ClickElement.clicked"] []]"#,
        "a menu opened as it says":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [] [Button 2 ["TextElement.text=string(\"Export\")"] [] ["ClickElement.clicked"] [ButtonMenu 3 [] [] [] [MenuItem 4 ["TextElement.text=string(\"As text\")"] [] ["ClickElement.clicked"] []]]]"#,
        "a split menu":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [] [Button 2 ["ButtonMenuElement.menuOpening=enumeration(1)", "TextElement.text=string(\"Export\")"] [] ["ClickElement.clicked"] [ButtonMenu 3 [] [] [] [MenuItem 4 ["TextElement.text=string(\"As text\")"] [] ["ClickElement.clicked"] []]]]"#,
        "a menu on a long press":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [] [Button 2 ["ButtonMenuElement.menuOpening=enumeration(2)", "TextElement.text=string(\"Export\")"] [] ["ClickElement.clicked"] [ButtonMenu 3 [] [] [] [MenuItem 4 ["TextElement.text=string(\"As text\")"] [] ["ClickElement.clicked"] []]]]"#,
        "in a context menu":
            #"Text 1 ["TextElement.text=string(\"Row\")"] [] [] [ContextMenu 2 [] [] [] [MenuItem 3 ["TextElement.text=string(\"Copy\")"] [] ["ClickElement.clicked"] [], MenuItem 4 ["TextElement.text=string(\"Paste\")"] [] ["ClickElement.clicked"] []]]"#,
        "on a bar":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [] [ToolbarGroup 3 ["ToolbarGroup.standsAlone=bool(true)"] [] [] [ToolbarButton 4 ["TextElement.text=string(\"Add\")"] [] ["ClickElement.clicked"] []]]]"#,
    ]

    func testEveryButtonSpellingHandsTheHostsWhatItDid() {
        XCTAssertEqual(Set(recorded.keys), Set(spellings.map(\.0)), "every spelling recorded")
        for (name, tree) in spellings {
            let made = shape(Renders().render(tree))
            XCTAssertEqual(made, recorded[name], name)
        }
    }
}
