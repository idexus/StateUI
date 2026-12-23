// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// What a button's words and picture show hands the hosts the patch recorded below - in content, on a bar, behind
/// its overflow and in a menu - whichever way it is written.
@MainActor
final class ShowsShapesTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// What a patch holds: each element's kind, who it is, its properties and the events it raises.
    private func shape(_ patch: HostPatch) -> String {
        "\(patch.type.name) \(patch.id) \(patch.properties.sorted { $0.key.name < $1.key.name }.map { "\($0.key.name)=\($0.value)" }) "
            + "\((patch.events?.keys.map(\.name) ?? []).sorted()) [\(patch.children.map(shape).joined(separator: ", "))]"
    }

    /// Each place a button stands, made of the button as `written` makes it.
    private func places(_ written: @escaping (Button) -> Button) -> [(String, String)] {
        let save = { written(Button {} label: { Label("Save", icon: "save.png") }) }
        return [
            ("content", shape(Renders().render(VStack { save() }.node))),
            ("bar", shape(Renders().render(VStack { Text("Page").toolbar { save() } }.node))),
            ("overflow", shape(Renders().render(VStack {
                Text("Page").toolbar { save().placement(at: .overflow) }
            }.node))),
            ("menu", shape(Renders().render(VStack { Text("Row").contextMenu { save() } }.node))),
        ]
    }

    /// The shapes each spelling handed the hosts, recorded on HEAD while `showsText` stood - unsaid, true and false in
    /// each place - its member renamed `shows`, true `.textAndIcon` and false `.iconOnly`.
    private let recorded: [String: [String: String]] = [
        "absent": [
            "content":
                #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Button 2 ["IconElement.icon=string(\"save.png\")", "TextElement.text=string(\"Save\")"] ["ClickElement.clicked"] []]"#,
            "bar":
                #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarButton 4 ["IconElement.icon=string(\"save.png\")", "TextElement.text=string(\"Save\")"] ["ClickElement.clicked"] []]]]"#,
            "overflow":
                #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.position=enumeration(2)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarButton 4 ["IconElement.icon=string(\"save.png\")", "TextElement.text=string(\"Save\")"] ["ClickElement.clicked"] []]]]"#,
            "menu":
                #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Row\")"] [] [ContextMenu 3 [] [] [MenuItem 4 ["IconElement.icon=string(\"save.png\")", "TextElement.text=string(\"Save\")"] ["ClickElement.clicked"] []]]]"#,
        ],
        "true": [
            "content":
                #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Button 2 ["IconElement.icon=string(\"save.png\")", "TextAndIconElement.shows=enumeration(1)", "TextElement.text=string(\"Save\")"] ["ClickElement.clicked"] []]"#,
            "bar":
                #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarButton 4 ["IconElement.icon=string(\"save.png\")", "TextAndIconElement.shows=enumeration(1)", "TextElement.text=string(\"Save\")"] ["ClickElement.clicked"] []]]]"#,
            "overflow":
                #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.position=enumeration(2)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarButton 4 ["IconElement.icon=string(\"save.png\")", "TextAndIconElement.shows=enumeration(1)", "TextElement.text=string(\"Save\")"] ["ClickElement.clicked"] []]]]"#,
            "menu":
                #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Row\")"] [] [ContextMenu 3 [] [] [MenuItem 4 ["IconElement.icon=string(\"save.png\")", "TextElement.text=string(\"Save\")"] ["ClickElement.clicked"] []]]]"#,
        ],
        "false": [
            "content":
                #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Button 2 ["IconElement.icon=string(\"save.png\")", "TextAndIconElement.shows=enumeration(3)", "TextElement.text=string(\"Save\")"] ["ClickElement.clicked"] []]"#,
            "bar":
                #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarButton 4 ["IconElement.icon=string(\"save.png\")", "TextAndIconElement.shows=enumeration(3)", "TextElement.text=string(\"Save\")"] ["ClickElement.clicked"] []]]]"#,
            "overflow":
                #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.position=enumeration(2)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarButton 4 ["IconElement.icon=string(\"save.png\")", "TextAndIconElement.shows=enumeration(3)", "TextElement.text=string(\"Save\")"] ["ClickElement.clicked"] []]]]"#,
            "menu":
                #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Row\")"] [] [ContextMenu 3 [] [] [MenuItem 4 ["IconElement.icon=string(\"save.png\")", "TextElement.text=string(\"Save\")"] ["ClickElement.clicked"] []]]]"#,
        ],
    ]

    func testEveryShowingHandsTheHostsWhatItDid() {
        let spellings: [(String, (Button) -> Button)] = [
            ("absent", { $0 }), ("absent", { $0.shows(.automatic) }), ("true", { $0.shows(.textAndIcon) }),
            ("false", { $0.shows(.iconOnly) }),
        ]
        for (name, written) in spellings {
            for (place, made) in places(written) {
                XCTAssertEqual(made, recorded[name]?[place], "\(name) \(place)")
            }
        }
    }

    /// Its words alone are written as its words beside its picture are, as their own value; a menu leaves both out.
    func testItsWordsAloneAreWrittenAsTheOtherShowings() {
        for (place, made) in places({ $0.shows(.textOnly) }) {
            let besides = recorded["true"]?[place]
            XCTAssertEqual(made, besides?.replacingOccurrences(of: "shows=enumeration(1)", with: "shows=enumeration(2)"),
                           place)
        }
    }
}
