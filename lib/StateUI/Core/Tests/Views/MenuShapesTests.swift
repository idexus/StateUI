// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// Every spelling of a `Menu` in use - on a menu bar, as a submenu, in a context menu and in a button's menu, joined by
/// its identity, from a list, out of reach - hands the hosts the patch it handed them before a menu became a view:
/// the shapes below were recorded from that tree, so a change to how a `Menu` is made that changes what a host is
/// handed turns red here.
@MainActor
final class MenuShapesTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// What a patch holds: each element's kind, who it is, its properties and the events it raises.
    private func shape(_ patch: HostPatch) -> String {
        "\(patch.type.name) \(patch.id) \(patch.properties.sorted { $0.key.name < $1.key.name }.map { "\($0.key.name)=\($0.value)" }) "
            + "\((patch.events?.keys.map(\.name) ?? []).sorted()) [\(patch.children.map(shape).joined(separator: ", "))]"
    }

    /// The trees every spelling stands in, by name.
    private var spellings: [(String, Node)] {
        let place = State(wrappedValue: [Int]())
        return [
            ("a menu bar's menus", NavigationStack(place.projectedValue) {
                Text("Page").menuBar {
                    Menu("File") {
                        Button("New").onClicked {}
                        Separator()
                        Menu("Recent") { Button("a.txt").onClicked {} }
                    }
                    Menu("Edit") { Button("Undo").isEnabled(false) }.isEnabled(false)
                }
            } destination: { _ in Text("Pushed") }.node),
            ("menus joined by their identity", NavigationStack(place.projectedValue) {
                Text("Doc").menuBar {
                    Menu("File") { Button("Save").id("save") }
                        .id("file")
                }
            } destination: { _ in Text("Pushed") }.menuBar {
                Menu("File") { Button("Open").onClicked {} }.id("file")
            }.node),
            ("a submenu in a context menu", Text("Row").contextMenu {
                Button("Copy").onClicked {}
                Menu("Share") { Button("Mail").onClicked {}; Button("Print").onClicked {} }.id("share")
            }.node),
            ("submenus from a list", Text("Row").contextMenu {
                ["Work", "Home"].map { name in Menu(name) { Button("Open").onClicked {} }.id(name) }
            }.node),
            ("a submenu in a button's menu", Button("Export").onClicked {}.menu(.split) {
                Button("As text").onClicked {}
                Menu("More") { Button("As PDF").onClicked {} }
            }.node),
        ]
    }

    /// The shapes each spelling handed the hosts, recorded from the tree before a menu became a view.
    private let recorded: [String: String] = [
        "a menu bar's menus":
            #"NavigationStack 1 [] ["NavigationStack.popped"] [Page "root" [] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [MenuBar 3 ["MenuBar.order=number(0.0)"] [] [Menu 4 ["TextElement.text=string(\"File\")"] [] [MenuItem 5 ["TextElement.text=string(\"New\")"] ["ClickElement.clicked"] [], MenuSeparator 6 [] [] [], Menu 7 ["TextElement.text=string(\"Recent\")"] [] [MenuItem 8 ["TextElement.text=string(\"a.txt\")"] ["ClickElement.clicked"] []]], Menu 9 ["EnabledElement.isEnabled=bool(false)", "TextElement.text=string(\"Edit\")"] [] [MenuItem 10 ["EnabledElement.isEnabled=bool(false)", "TextElement.text=string(\"Undo\")"] [] []]]]]]"#,
        "menus joined by their identity":
            #"NavigationStack 1 [] ["NavigationStack.popped"] [Page "root" [] [] [Text 2 ["TextElement.text=string(\"Doc\")"] [] [MenuBar 3 ["MenuBar.order=number(0.0)"] [] [Menu "file" ["TextElement.text=string(\"File\")"] [] [MenuItem "save" ["TextElement.text=string(\"Save\")"] [] []]]]], MenuBar 4 ["MenuBar.order=number(0.0)"] [] [Menu "file" ["TextElement.text=string(\"File\")"] [] [MenuItem 5 ["TextElement.text=string(\"Open\")"] ["ClickElement.clicked"] []]]]"#,
        "a submenu in a context menu":
            #"Text 1 ["TextElement.text=string(\"Row\")"] [] [ContextMenu 2 [] [] [MenuItem 3 ["TextElement.text=string(\"Copy\")"] ["ClickElement.clicked"] [], Menu "share" ["TextElement.text=string(\"Share\")"] [] [MenuItem 4 ["TextElement.text=string(\"Mail\")"] ["ClickElement.clicked"] [], MenuItem 5 ["TextElement.text=string(\"Print\")"] ["ClickElement.clicked"] []]]]"#,
        "submenus from a list":
            #"Text 1 ["TextElement.text=string(\"Row\")"] [] [ContextMenu 2 [] [] [Menu "Work" ["TextElement.text=string(\"Work\")"] [] [MenuItem 3 ["TextElement.text=string(\"Open\")"] ["ClickElement.clicked"] []], Menu "Home" ["TextElement.text=string(\"Home\")"] [] [MenuItem 4 ["TextElement.text=string(\"Open\")"] ["ClickElement.clicked"] []]]]"#,
        "a submenu in a button's menu":
            #"Button 1 ["ButtonMenuElement.menuOpening=enumeration(1)", "TextElement.text=string(\"Export\")"] ["ClickElement.clicked"] [ButtonMenu 2 [] [] [MenuItem 3 ["TextElement.text=string(\"As text\")"] ["ClickElement.clicked"] [], Menu 4 ["TextElement.text=string(\"More\")"] [] [MenuItem 5 ["TextElement.text=string(\"As PDF\")"] ["ClickElement.clicked"] []]]]"#,
    ]

    func testEveryMenuSpellingHandsTheHostsWhatItDid() {
        XCTAssertEqual(Set(recorded.keys), Set(spellings.map(\.0)), "every spelling recorded")
        for (name, tree) in spellings {
            XCTAssertEqual(shape(Renders().render(tree)), recorded[name], name)
        }
    }
}
