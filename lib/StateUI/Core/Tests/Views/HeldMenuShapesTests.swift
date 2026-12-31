// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A bar's button whose action is its click and whose menu a held press opens hands the hosts the patch recorded
/// below - alone, in a group, behind the overflow and at the foot - whichever way its menu is written.
@MainActor
final class HeldMenuShapesTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// What a patch holds: each element's kind, who it is, its properties and the events it raises.
    private func shape(_ patch: HostPatch) -> String {
        "\(patch.type.name) \(patch.id) \(patch.properties.sorted { $0.key.name < $1.key.name }.map { "\($0.key.name)=\($0.value)" }) "
            + "\((patch.events?.keys.map(\.name) ?? []).sorted()) [\(patch.children.map(shape).joined(separator: ", "))]"
    }

    /// The bar a page holding `items` at `edge` is handed.
    private func bar(_ edge: ToolbarEdge = .top, _ items: @escaping () -> ToolbarContent) -> String {
        shape(Renders().render(VStack { Text("Page").toolbar(edge, items) }.node))
    }

    /// The bars every spelling stands in, by name.
    private var spellings: [(String, String)] {
        [
            ("alone", bar { ToolbarBuilder.buildExpression(
                Button("Save") {}.contextMenu { Button("Save as") {} }) }),
            ("in a group", bar { ToolbarBuilder.buildExpression(ToolbarGroup {
                Button("Save") {}.contextMenu { Button("Save as") {} } }) }),
            ("behind the overflow", bar { ToolbarBuilder.buildExpression(
                Button("Save") {}.contextMenu { Button("Save as") {} }.placement(at: .overflow)) }),
            ("at the foot", bar(.bottom) { ToolbarBuilder.buildExpression(
                Button("Save") {}.contextMenu { Button("Save as") {} }) }),
        ]
    }

    /// The shapes each spelling handed the hosts, recorded while a held menu was written `.contextMenu`.
    private let recorded: [String: String] = [
        "alone":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarButton 4 ["ButtonMenuElement.menuOpening=enumeration(2)", "TextElement.text=string(\"Save\")"] ["ClickElement.clicked"] [ButtonMenu 5 [] [] [MenuItem 6 ["TextElement.text=string(\"Save as\")"] ["ClickElement.clicked"] []]]]]]"#,
        "in a group":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 [] [] [ToolbarButton 4 ["ButtonMenuElement.menuOpening=enumeration(2)", "TextElement.text=string(\"Save\")"] ["ClickElement.clicked"] [ButtonMenu 5 [] [] [MenuItem 6 ["TextElement.text=string(\"Save as\")"] ["ClickElement.clicked"] []]]]]]"#,
        "behind the overflow":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.position=enumeration(2)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarButton 4 ["ButtonMenuElement.menuOpening=enumeration(2)", "TextElement.text=string(\"Save\")"] ["ClickElement.clicked"] [ButtonMenu 5 [] [] [MenuItem 6 ["TextElement.text=string(\"Save as\")"] ["ClickElement.clicked"] []]]]]]"#,
        "at the foot":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.barEdge=enumeration(1)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarButton 4 ["ButtonMenuElement.menuOpening=enumeration(2)", "TextElement.text=string(\"Save\")"] ["ClickElement.clicked"] [ButtonMenu 5 [] [] [MenuItem 6 ["TextElement.text=string(\"Save as\")"] ["ClickElement.clicked"] []]]]]]"#,
    ]

    func testEveryHeldMenuSpellingHandsTheHostsWhatItDid() {
        XCTAssertEqual(Set(recorded.keys), Set(spellings.map(\.0)), "every spelling recorded")
        for (name, made) in spellings {
            XCTAssertEqual(made, recorded[name], name)
        }
    }
}
