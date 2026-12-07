// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A `Label` on a bar hands the hosts the patch words given their picture did, recorded below, whatever else is written
/// on it - its look, who it is, its place, what keeps it off the bar.
@MainActor
final class LabelShapesTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// What a patch holds: each element's kind, who it is, its properties and the events it raises.
    private func shape(_ patch: HostPatch) -> String {
        "\(patch.type.name) \(patch.id) \(patch.properties.sorted { $0.key.name < $1.key.name }.map { "\($0.key.name)=\($0.value)" }) "
            + "\((patch.events?.keys.map(\.name) ?? []).sorted()) [\(patch.children.map(shape).joined(separator: ", "))]"
    }

    /// The page's patch with `bar` on its bar, rendered under `styles`.
    private func page(styles: StyleSheet = StyleSheet {}, @ToolbarBuilder _ bar: @escaping () -> ToolbarContent) -> String {
        shape(Renders().render(VStack { Text("Page").toolbar(.top, bar) }.node, styles: styles))
    }

    /// The shapes each spelling handed the hosts, recorded on HEAD while `Text(…).icon(…)` stood - the same members
    /// written on the text, its look before its picture, the border after its place.
    private let recorded: [String: String] = [
        "alone":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarLabel 4 ["IconElement.icon=string(\"saved.png\")", "TextElement.text=string(\"Saved\")"] [] []]]]"#,
        "id before":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarLabel "saved" ["IconElement.icon=string(\"saved.png\")", "TextElement.text=string(\"Saved\")"] [] []]]]"#,
        "id after":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarLabel "saved" ["IconElement.icon=string(\"saved.png\")", "TextElement.text=string(\"Saved\")"] [] []]]]"#,
        "placed after":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.order=number(2.0)", "ToolbarGroup.position=enumeration(1)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarLabel 4 ["IconElement.icon=string(\"saved.png\")", "TextElement.text=string(\"Saved\")"] [] []]]]"#,
        "placed before":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.order=number(2.0)", "ToolbarGroup.position=enumeration(1)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarLabel 4 ["IconElement.icon=string(\"saved.png\")", "TextElement.text=string(\"Saved\")"] [] []]]]"#,
        "hides with sidebar":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.hidesWithSidebar=bool(true)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarLabel 4 ["IconElement.icon=string(\"saved.png\")", "TextElement.text=string(\"Saved\")"] [] []]]]"#,
        "in a group":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 [] [] [ToolbarButton 4 ["TextElement.text=string(\"Save\")"] ["ClickElement.clicked"] [], ToolbarLabel 5 ["IconElement.icon=string(\"saved.png\")", "TextElement.text=string(\"Saved\")"] [] []]]]"#,
        "from a state":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarLabel 4 ["IconElement.icon=string(\"saved.png\")", "TextElement.text=string(\"Draft\")"] [] []]]]"#,
        "look":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarLabel 4 ["BackgroundElement.background=color(red: 255, green: 255, blue: 0, alpha: 255)", "FontElement.fontAttributes=enumeration(2)", "FontElement.fontFamily=name(\"Menlo\")", "FontElement.fontSize=number(13.0)", "FontElement.fontWeight=enumeration(3)", "FontElement.isFontAutoScalingEnabled=bool(false)", "FontElement.textRole=enumeration(1)", "IconElement.icon=string(\"saved.png\")", "PaddingElement.padding=numbers([4.0, 4.0, 4.0, 4.0])", "TextColorElement.textColor=color(red: 255, green: 0, blue: 0, alpha: 255)", "TextElement.text=string(\"Saved\")"] [] []]]]"#,
        "look placed":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.position=enumeration(1)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarLabel 4 ["BackgroundElement.background=color(red: 255, green: 255, blue: 0, alpha: 255)", "BorderElement.lineWidth=number(1.0)", "BorderElement.shape=values([StateUI.MemberValue.enumeration(3)])", "BorderElement.stroke=values([StateUI.MemberValue.enumeration(1), StateUI.MemberValue.color(red: 128, green: 128, blue: 128, alpha: 255)])", "FontElement.fontWeight=enumeration(3)", "IconElement.icon=string(\"saved.png\")", "PaddingElement.padding=numbers([4.0, 4.0, 4.0, 4.0])", "TextColorElement.textColor=color(red: 255, green: 0, blue: 0, alpha: 255)", "TextElement.text=string(\"Saved\")"] [] []]]]"#,
        "styled":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarLabel 4 ["FontElement.fontWeight=enumeration(3)", "IconElement.icon=string(\"saved.png\")", "TextColorElement.textColor=color(red: 0, green: 0, blue: 255, alpha: 255)", "TextElement.text=string(\"Saved\")"] [] []]]]"#,
        "left out":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarLabel 4 ["IconElement.icon=string(\"saved.png\")", "TextElement.text=string(\"Saved\")"] [] []]]]"#,
        "not shown":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] []]"#,
        "shown":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarLabel 4 ["IconElement.icon=string(\"saved.png\")", "TextElement.text=string(\"Saved\")"] [] []]]]"#,
        "disabled":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarLabel 4 ["IconElement.icon=string(\"saved.png\")", "TextElement.text=string(\"Saved\")"] [] []]]]"#,
        "tapped":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] []]"#,
        "context menu":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarLabel 4 ["IconElement.icon=string(\"saved.png\")", "TextElement.text=string(\"Saved\")"] [] []]]]"#,
    ]

    /// Each spelling written as a `Label`, by the name of the spelling it hands the hosts the patch of.
    private func labels(caption: Binding<String>) -> [(String, String)] {
        let saved = { Label("Saved", icon: "saved.png") }
        return [
            ("alone", page { saved() }),
            ("id after", page { saved().id("saved") }),
            ("id before", page { saved().placement().id("saved") }),
            ("placed after", page { saved().placement(at: .start, order: 2) }),
            ("hides with sidebar", page { saved().hidesWithSidebar(true) }),
            ("in a group", page { ToolbarGroup { Button("Save") {}; saved() } }),
            ("from a state", page { Label(caption, icon: "saved.png") }),
            ("look", page {
                saved().textColor(.red).fontWeight(.bold).fontSize(13).fontFamily("Menlo")
                    .fontAttributes(.italic).textRole(.title).isFontAutoScalingEnabled(false)
                    .background(Color.yellow).padding(4)
            }),
            ("look placed", page {
                saved().placement(at: .start)
                    .textColor(.red).fontWeight(.bold).background(Color.yellow).padding(4)
                    .shape(.capsule).stroke(Color.gray).lineWidth(1)
            }),
            ("look placed", page {
                saved().textColor(.red).fontWeight(.bold).background(Color.yellow).padding(4)
                    .shape(.capsule).stroke(Color.gray).lineWidth(1).placement(at: .start)
            }),
            ("styled", page(styles: StyleSheet { Style<ToolbarLabel>().fontWeight(.bold).textColor(.red) }) {
                saved().textColor(.blue)
            }),
            ("left out", page { saved().margin(Insets(horizontal: 4, vertical: 0)).width(120) }),
            ("not shown", page { saved().isVisible(false) }),
            ("shown", page { saved().isVisible(true) }),
            ("disabled", page { saved().isEnabled(false) }),
            ("tapped", page { saved().onTapped {} }),
            ("context menu", page { saved().contextMenu { Button("Copy") {} } }),
        ]
    }

    /// A label on a bar hands the hosts what words given their picture did, written either side of its place.
    func testALabelHandsTheHostsWhatWordsWithTheirPictureDid() {
        let caption = State(wrappedValue: "Draft")
        for (name, made) in labels(caption: caption.projectedValue) {
            XCTAssertEqual(made, recorded[name], "\(name)\n\(made)")
        }
    }

    /// What a bar leaves out of a label, and what keeps it off the bar, is said of a `Label`.
    func testWhatABarLeavesOutOfALabelIsSaidOfALabel() {
        let saved = Label("Saved", icon: "saved.png")
        _ = page { saved.margin(Insets(horizontal: 4, vertical: 0)).width(120) }
        XCTAssertTrue(hasComplained(Text.leftOutOfABar(["margin", "width"], of: "Label")))
        _ = page { saved.isEnabled(false) }
        XCTAssertTrue(hasComplained(Text.leftOutOfABar(["isEnabled"], of: "Label")))
        _ = page { saved.onTapped {} }
        XCTAssertTrue(hasComplained(Text.refusedOnABar(["tapped"], of: "Label")))
        XCTAssertTrue(hasComplained("A Label on a bar is words nobody acts on: written with tapped, it stands on no bar"))
    }
}
