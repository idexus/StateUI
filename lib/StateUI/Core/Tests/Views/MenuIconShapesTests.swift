// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A menu given its picture by `.icon(_:)` hands the hosts the patch recorded below in every place it stands - among
/// views, on a bar and behind its overflow, in another menu and on the menu bar - before its place or after it.
@MainActor
final class MenuIconShapesTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// What a patch holds: each element's kind, who it is, its properties and the events it raises.
    private func shape(_ patch: HostPatch) -> String {
        "\(patch.type.name) \(patch.id) \(patch.properties.sorted { $0.key.name < $1.key.name }.map { "\($0.key.name)=\($0.value)" }) "
            + "\((patch.events?.keys.map(\.name) ?? []).sorted()) [\(patch.children.map(shape).joined(separator: ", "))]"
    }

    private func render(_ view: some View) -> String { shape(Renders().render(view.node)) }

    /// The shapes each place handed the hosts, recorded on HEAD while `Menu(…, icon:)` stood.
    private let recorded: [String: String] = [
        "content":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Button 2 ["ButtonMenuElement.menuOpening=enumeration(3)", "IconElement.icon=string(\"move.png\")", "TextElement.text=string(\"Move\")"] [] [ButtonMenu 3 [] [] [MenuItem 4 ["TextElement.text=string(\"Up\")"] ["ClickElement.clicked"] []]]]"#,
        "bar":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarButton 4 ["ButtonMenuElement.menuOpening=enumeration(3)", "IconElement.icon=string(\"move.png\")", "TextElement.text=string(\"Sort\")"] [] [ButtonMenu 5 [] [] [MenuItem 6 ["TextElement.text=string(\"Up\")"] ["ClickElement.clicked"] []]]]]]"#,
        "bar, its picture alone at the end":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.position=enumeration(0)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarButton 4 ["ButtonMenuElement.menuOpening=enumeration(3)", "IconElement.icon=string(\"move.png\")", "TextAndIconElement.shows=enumeration(3)", "TextElement.text=string(\"Sort\")"] [] [ButtonMenu 5 [] [] [MenuItem 6 ["TextElement.text=string(\"Up\")"] ["ClickElement.clicked"] []]]]]]"#,
        "overflow":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.position=enumeration(2)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarButton 4 ["ButtonMenuElement.menuOpening=enumeration(3)", "IconElement.icon=string(\"move.png\")", "TextElement.text=string(\"Sort\")"] [] [ButtonMenu 5 [] [] [MenuItem 6 ["TextElement.text=string(\"Up\")"] ["ClickElement.clicked"] []]]]]]"#,
        "submenu":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Row\")"] [] [ContextMenu 3 [] [] [Menu 4 ["IconElement.icon=string(\"move.png\")", "TextElement.text=string(\"Move\")"] [] [MenuItem 5 ["TextElement.text=string(\"Up\")"] ["ClickElement.clicked"] []]]]]"#,
        "menu bar":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [], MenuBar 3 ["MenuBar.order=number(0.0)"] [] [Menu 4 ["TextElement.text=string(\"File\")"] [] [MenuItem 5 ["TextElement.text=string(\"Up\")"] ["ClickElement.clicked"] []]]]"#,
        "from a state":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Button 2 ["ButtonMenuElement.menuOpening=enumeration(3)", "IconElement.icon=string(\"move.png\")"] [] [ButtonMenu 3 [] [] [MenuItem 4 ["TextElement.text=string(\"Up\")"] ["ClickElement.clicked"] []]]]"#,
    ]

    /// Each place, its menu written as `menu` makes it from its words.
    private func places(_ menu: @escaping (String) -> Menu, words: Binding<String>) -> [(String, String)] {
        [
            ("content", render(VStack { menu("Move") })),
            ("bar", render(VStack { Text("Page").toolbar { menu("Sort") } })),
            ("bar, its picture alone at the end", render(VStack {
                Text("Page").toolbar { menu("Sort").shows(.iconOnly).placement(at: .end) }
            })),
            ("overflow", render(VStack { Text("Page").toolbar { menu("Sort").placement(at: .overflow) } })),
            ("submenu", render(VStack { Text("Row").contextMenu { menu("Move") } })),
            ("menu bar", render(VStack { Text("Page") }.menuBar { menu("File") })),
        ]
    }

    /// Its picture written as a modifier hands the hosts what it did in the menu's initializer, in every place, before
    /// its place or after it.
    func testAMenuGivenItsPictureByItsModifierHandsTheHostsWhatItDid() {
        let words = State(wrappedValue: "Move")
        let made = places({ Menu($0) { Button("Up") {} }.icon("move.png") }, words: words.projectedValue) + [
            ("from a state", render(VStack { Menu(words.projectedValue) { Button("Up") {} }.icon("move.png") })),
            ("bar, its picture alone at the end", render(VStack {
                Text("Page").toolbar { Menu("Sort") { Button("Up") {} }.shows(.iconOnly).placement(at: .end).icon("move.png") }
            })),
        ]
        for (place, shape) in made {
            XCTAssertEqual(shape, recorded[place], "\(place)\n\(shape)")
        }
    }
}
